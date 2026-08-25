package com.openenglish.openenglish_words

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.Handler
import android.os.Looper
import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtSession
import java.io.File
import java.io.FileOutputStream
import java.nio.FloatBuffer
import java.util.concurrent.Executors

/**
 * 端侧显著性抠图：U²-Netp (320×320) ONNX 推理，生成 RGBA 贴纸 PNG。
 * 模型加载自 assets/models/u2netp.onnx（~4.5MB，完全离线）。
 */
class CutoutModule(private val context: Context) {

    private val executor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    @Volatile
    private var env: OrtEnvironment? = null

    @Volatile
    private var session: OrtSession? = null

    private val inputSize = 320

    private fun ensureSession(): OrtSession {
        session?.let { return it }
        synchronized(this) {
            session?.let { return it }
            val e = OrtEnvironment.getEnvironment()
            val bytes = context.assets.open("models/u2netp.onnx").use { it.readBytes() }
            val opts = OrtSession.SessionOptions().apply {
                setIntraOpNumThreads(4)
                setOptimizationLevel(OrtSession.SessionOptions.OptLevel.ALL_OPT)
            }
            val s = e.createSession(bytes, opts)
            env = e
            session = s
            return s
        }
    }

    fun cutoutAsync(photoPath: String, outPath: String, callback: (Boolean, String?) -> Unit) {
        executor.execute {
            try {
                cutout(photoPath, outPath)
                mainHandler.post { callback(true, null) }
            } catch (t: Throwable) {
                mainHandler.post { callback(false, t.message ?: t.javaClass.simpleName) }
            }
        }
    }

    private fun cutout(photoPath: String, outPath: String) {
        // 1. 解码（限制最长边 1024，控制内存）
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(photoPath, bounds)
        var sample = 1
        var longest = maxOf(bounds.outWidth, bounds.outHeight)
        while (longest / sample > 1024) sample *= 2
        val src = BitmapFactory.decodeFile(
            photoPath,
            BitmapFactory.Options().apply { inSampleSize = sample }
        ) ?: throw IllegalStateException("无法解码图片")

        // 2. 缩到 320×320 并归一化
        val input = Bitmap.createScaledBitmap(src, inputSize, inputSize, true)
        val buf = FloatBuffer.allocate(3 * inputSize * inputSize)
        val pixels = IntArray(inputSize * inputSize)
        input.getPixels(pixels, 0, inputSize, 0, 0, inputSize, inputSize)
        val rArr = FloatArray(inputSize * inputSize)
        val gArr = FloatArray(inputSize * inputSize)
        val bArr = FloatArray(inputSize * inputSize)
        for (i in pixels.indices) {
            val p = pixels[i]
            rArr[i] = ((p shr 16) and 0xff) / 255f
            gArr[i] = ((p shr 8) and 0xff) / 255f
            bArr[i] = (p and 0xff) / 255f
        }
        buf.put(rArr); buf.put(gArr); buf.put(bArr); buf.rewind()

        // 3. 推理（ONNX Runtime 1.20 API：Result 为 Iterable，按名称取 OnnxValue）
        val s = ensureSession()
        val inputName = s.inputNames.first()
        val outputName = s.outputNames.first()
        val shape = longArrayOf(1, 3, inputSize.toLong(), inputSize.toLong())
        val tensor = OnnxTensor.createTensor(env, buf, shape)
        val results = s.run(mapOf(inputName to tensor))
        val maskTensor = results.get(outputName).get() as OnnxTensor
        val maskBuffer = maskTensor.floatBuffer
        val out0 = FloatArray(inputSize * inputSize)
        maskBuffer.get(out0)
        maskTensor.close()
        tensor.close()
        results.close()

        // 4. 掩码（320×320 灰度 → 原图尺寸）
        val w = src.width
        val h = src.height
        val maskSmall = Bitmap.createBitmap(inputSize, inputSize, Bitmap.Config.ARGB_8888)
        val mp = IntArray(inputSize * inputSize)
        for (y in 0 until inputSize) {
            for (x in 0 until inputSize) {
                val score = out0[y * inputSize + x]
                val a = if (score > 0.5f) 255 else 0
                mp[y * inputSize + x] = (0xff shl 24) or (a shl 16) or (a shl 8) or a
            }
        }
        maskSmall.setPixels(mp, 0, inputSize, 0, 0, inputSize, inputSize)
        val maskFull = Bitmap.createScaledBitmap(maskSmall, w, h, true)
        val alphaPixels = IntArray(w * h)
        maskFull.getPixels(alphaPixels, 0, w, 0, 0, w, h)

        // 5. 合成 RGBA 贴纸
        val srcPixels = IntArray(w * h)
        src.getPixels(srcPixels, 0, w, 0, 0, w, h)
        val sticker = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val stickerPixels = IntArray(w * h)
        for (i in stickerPixels.indices) {
            val alpha = alphaPixels[i] and 0xff
            stickerPixels[i] = (srcPixels[i] and 0x00ffffff) or (alpha shl 24)
        }
        sticker.setPixels(stickerPixels, 0, w, 0, 0, w, h)

        // 6. 保存 PNG
        val outFile = File(outPath)
        outFile.parentFile?.mkdirs()
        FileOutputStream(outFile).use { fos ->
            sticker.compress(Bitmap.CompressFormat.PNG, 100, fos)
        }

        src.recycle(); input.recycle(); maskSmall.recycle(); maskFull.recycle(); sticker.recycle()
    }
}
