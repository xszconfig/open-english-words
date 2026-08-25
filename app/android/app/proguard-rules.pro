# ONNX Runtime（onnxruntime-android）依赖 JNI 按类名/成员名反射查找，
# release 构建的 R8 混淆必须保留这些类，否则 OrtSession.run 会 native 崩溃。
-keep class ai.onnxruntime.** { *; }
-dontwarn ai.onnxruntime.**
