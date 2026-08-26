# 拍照学单词 App —— 主体抠图（背景分离）质量提升方案调研

- **调研日期**：2026-08
- **调研目的**：当前实现为端侧 **U²-Netp**（320×320，约 4.5 MB ONNX，ONNX Runtime 安卓推理，输出二值掩码直接合成 RGBA 贴纸）。痛点有二：① **背景混杂场景下抠不完整、选错主体**；② **边界不干净、发丝/半透明边缘锯齿**。本报告调研"换模型 / 两级 pipeline / 后处理精修"三类质量提升方案，逐项给出链接、许可证、模型大小、端侧可行性与边界质量口碑。
- **方法**：以 GitHub LICENSE 原文、Hugging Face 模型卡、官方 README 等一手来源为主，逐条核实许可证（本报告所引 LICENSE 均直接抓取自对应仓库 `raw.githubusercontent.com/.../LICENSE`，或 GitHub API 返回的 SPDX 标识）。
- **配套文档**：本报告是 [01-detection-segmentation.md](./01-detection-segmentation.md) 的细化续篇，聚焦"抠图质量"而非"识别"。

---

## 结论摘要（TL;DR）

- **许可证最大风险点（务必先看）**：用户前提中"RMBG-2.0 是 BRIA 自定义协议、EdgeSAM 是 Apache-2.0"两处需纠正——
  - **RMBG-1.4 / RMBG-2.0 均为非商用**（CC BY-NC 4.0 / BRIA 非商用协议），商用需向 BRIA 单独购买授权；
  - **EdgeSAM 不是 Apache-2.0，而是「S-Lab License 1.0」（非商用）**，直接打包商用即违约；
  - **RVM（RobustVideoMatting）是 GPL-3.0**（非 MIT），copyleft 传染，商用 App 不可用。
- **可商用的强模型**：**BiRefNet（MIT）**、**U²-Net / IS-Net（Apache-2.0）**、**InSPyReNet（MIT）**、**PP-MattingV2（Apache-2.0，PaddleSeg）**、**SAM2 / SAM2.1 / MobileSAM（Apache-2.0）**、**Grounded-SAM-2（Apache-2.0）**。这些可放心打包。
- **推荐升级路线（详见 §5）**：
  1. **首选——「BiRefNet-T int8 @512 + 引导滤波/闭式 matting 后处理」**（MIT，APK +≈55 MB，单次抠图秒级等待）：边界质量对 U²-Netp 是代际提升，且无许可证风险；
  2. **加选——「SOD → trimap → 闭式 matting」后处理（不换/少换模型）**：几乎零体积增量，专治"边界不干净、发丝半透明"；
  3. **加选——「SAM2.1-Tiny / MobileSAM 点/框提示」用于"选对主体"**：背景混杂、多个候选物体时，用一次点按/框选替代显著性判断，显著更稳；与显著性抠图互补，需保留显著性 fallback。
- **一句话**：**"换 BiRefNet-T 提升抠图 + 闭式 matting 精修软边 + 必要时 SAM2 点选纠偏"**，全程 MIT/Apache-2.0，规避 RMBG/EdgeSAM/RVM 的许可证地雷。

---

## 1. 更强的显著性目标检测（SOD）模型

### 1.1 对比总表

| 模型 | 仓库 / 官方链接 | 许可证 | 模型大小 / 参数量 | 端侧可行 | 边界质量口碑 | 商用注意点 |
| --- | --- | --- | --- | --- | --- | --- |
| **BiRefNet**（general） | [ZhengPeng7/BiRefNet](https://github.com/ZhengPeng7/BiRefNet) | **MIT** | SwinL ≈ **221 M** / pth 885 MB / fp32 onnx 973 MB | 否（太重，仅服务器） | SOTA DIS，边界极清晰；支持 up to 2048×2048 | 无（MIT） |
| **BiRefNet-T**（bb_swin_v1_tiny） | 同上 [releases v1](https://github.com/ZhengPeng7/BiRefNet/releases/tag/v1) | **MIT** | ≈ **44 M** / pth 177.8 MB / fp32 onnx **224 MB**（int8 估 ≈ 55 MB） | 勉强（int8 后秒级，单次抠图可接受） | 明显优于 U²-Netp；DIS-VD S=0.882 | 无（MIT） |
| **BiRefNet_lite** | 同上 | **MIT** | ≈ **22 M** / pth 88.9 MB | 是（int8 后 ≈ 24 MB） | 介于 -T 与 U²-Netp 之间 | 无 |
| **BiRefNet-matting / portrait** | 同上（模型库 general matting/portrait） | **MIT** | SwinL 885 MB（仅服务器） | 否 | **真正 alpha 软边**，发丝/半透明最佳（TE-P3M-500-NP S=0.979, wF=0.988） | 无，但体积过大 |
| **RMBG-2.0**（BRIA） | [Bria-AI/RMBG-2.0](https://github.com/Bria-AI/RMBG-2.0)、[HF 模型卡](https://huggingface.co/briaai/RMBG-2.0) | **CC BY-NC 4.0（非商用）**，商用需购 BRIA 授权 | **221 M**（BiRefNet 架构 + 私有数据） | 否（同 SwinL 量级） | 商业化数据、SOTA，但 DIS 训练、非真透明 | **⚠️ 非商用，商用要买授权** |
| **RMBG-1.4**（BRIA） | [HF 模型卡](https://huggingface.co/briaai/RMBG-1.4) | **CC BY-NC（非商用，附 BRIA 许可 PDF）** | 同 BiRefNet SwinL 量级 | 否 | 优于 U²-Netp，弱于 2.0 | **⚠️ 非商用** |
| **U²-Net（完整版）** | [xuebinqin/U-2-Net](https://github.com/xuebinqin/U-2-Net) | **Apache-2.0** | u2net.pth **176.3 MB** | 否（大且慢） | 比 U²-Netp 明显清晰，但仍是二值、无软边 | 无 |
| **U²-Netp（当前）** | 同上 | **Apache-2.0** | u2netp.pth **4.7 MB** | 是 | 320×320 低分辨率 → 边界粗、锯齿 | 无 |
| **IS-Net（DIS）** | [xuebinqin/DIS](https://github.com/xuebinqin/DIS) | **Apache-2.0** | isnet-general-use ≈ 176 MB | 否 | 高精度二分分割，边界优于 U²-Net | 无 |
| **InSPyReNet** | [plemeri/InSPyReNet](https://github.com/plemeri/InSPyReNet) | **MIT** | SwinB / Res2Net 骨干（重，数十~上百 M） | 否 | rembg 的 `isnet-general-use` 底座，边界口碑好 | 无 |

### 1.2 关键结论与细节

- **BiRefNet 是当前开源的"抠图质量天花板"**，且是唯一"MIT + 官方 ONNX + 官方 matting 权重 + 框引导"四件套齐全的选择。[LICENSE（MIT）](https://github.com/ZhengPeng7/BiRefNet/blob/main/LICENSE) 已核实；官方 [releases v1](https://github.com/ZhengPeng7/BiRefNet/releases/tag/v1) 提供全部权重的 ONNX（fp32，general 973 MB / tiny 224 MB / lite 331 MB）。官方 README 还给出 ONNX 推理耗时参考：SwinT（轻量）约 **93.8 ms @A100 GPU / 1024×1024**、SwinL 约 165 ms —— 这是 GPU 数据，**安卓 CPU 需按数量级放大（秒级）**，故 BiRefNet-T/lite 只适合"单次拍照→转圈等待"，不适合实时预览。
- **RMBG-2.0 = BiRefNet 架构 + BRIA 私有数据**（221 M 参数）。模型卡明确写 **"released under a CC BY-NC 4.0 license for non-commercial use；Commercial use is subject to a commercial agreement with BRIA"**（[HF 模型卡](https://huggingface.co/briaai/RMBG-2.0)）。**它不适合直接商用**，除非向 BRIA 购买授权；若追求同等质量又不想付费，直接用 MIT 的 BiRefNet 原版即可。注意一个细节：RMBG-2.0 输出是"单通道 8-bit 灰度 alpha"，但 BiRefNet 作者在 README 中注明其权重是 **DIS 任务训练、不感知透明度**（仅预测二值掩码），因此**发丝/半透明玻璃这类真·alpha 场景仍会露馅**。
- **BiRefNet 有"general matting"与"portrait matting"权重**（MIT，SwinL）：这才是真正的 alpha matting（软边、半透明），但体积 885 MB 太大，**端侧不可行**；可退而求其次用其生成的数据做后处理（见 §4）。
- **U²-Net 完整版（176.3 MB）/ IS-Net（≈176 MB）**：质量比 U²-Netp 好一档、边界更清晰，但仍是二值掩码（无软边），且体积大、端侧慢，**性价比不如 BiRefNet-T**。InSPyReNet 同理（rembg 的 isnet 底座），骨干重、端侧不佳。

---

## 2. 抠图（Alpha Matting，软边/半透明）模型

### 2.1 对比总表

| 模型 | 仓库 / 官方链接 | 许可证 | 模型大小 / 参数量 | 端侧可行 | 对发丝/半透明的改善 | 商用注意点 |
| --- | --- | --- | --- | --- | --- | --- |
| **PP-MattingV2-512** | [PaddlePaddle/PaddleSeg](https://github.com/PaddlePaddle/PaddleSeg)（Matting 目录） | **Apache-2.0** | **8.95 M** / 7.51 GFLOPs | **是**（官方 Android/FastDeploy 部署） | 轻量 matting SOTA，发丝级精度，比 MODNet 快 44.6%、误差低 17.91% | 无；但**人像专用** |
| **PP-Matting-512** | 同上 | **Apache-2.0** | 24.5 M / 91.28 GFLOPs | 边缘可用 | 高精度人像 matting | 无；人像专用 |
| **ViTMatte** | [hustvl/ViTMatte](https://github.com/hustvl/ViTMatte) | 代码 **MIT**（权重许可需再核） | base/small 两档（ViT 骨干，重） | 否（ViT 骨干偏重） | 边界/前景-背景混合 SOTA 级 | 代码 MIT；**权重许可待核实**（见 §8） |
| **MatteFormer** | [webtoon/matteformer](https://github.com/webtoon/matteformer) | **Apache-2.0**（GitHub API） | Transformer 骨干，偏重 | 否 | 通用 matting，精度好 | 无 |
| **RVM（RobustVideoMatting）** | [PeterL1n/RobustVideoMatting](https://github.com/PeterL1n/RobustVideoMatting) | **GPL-3.0** ⚠️ | mobilenetv3 骨干，较轻 | 是但不可用 | 视频人像 matting | **GPL-3.0 copyleft，商用不可用** |
| **MODNet** | [ZHKKKe/MODNet](https://github.com/ZHKKKe/MODNet) | **Apache-2.0** | MobileNetV2 6.5 M（PaddleSeg 版） | 是 | 人像抠图经典，发丝尚可 | 无；人像专用 |

### 2.2 关键结论与细节

- **最值得关注的端侧 matting 是 PP-MattingV2-512**：8.95 M 参数 / 7.51 GFLOPs，V100 上 98.89 FPS（[PaddleSeg Matting README](https://github.com/PaddlePaddle/PaddleSeg/blob/release/2.10/Matting/README.md)），官方支持 **Android 部署与 FastDeploy/ONNX 导出**，是"轻量 matting SOTA"。**但它是人像（human）专用模型**——对"拍照学单词"要抠的任意物体（杯子、水果、文具、动物…）**不适用**；只能作为"人像贴纸"子场景的增强，不能作为通用主体抠图主力。
- **ViTMatte / MatteFormer**：通用自然图像 matting 的学术 SOTA，边界（尤其前景-背景交叠、细发）显著优于二值分割，但都是 ViT/Transformer 骨干、**端侧偏重**。ViTMatte 代码为 MIT（已核实 [LICENSE](https://github.com/hustvl/ViTMatte/blob/main/LICENSE)），但 **HF 上的权重许可需单独核实**（见 §8 待核实清单）。
- **RVM 是 GPL-3.0**（已核实 [LICENSE](https://github.com/PeterL1n/RobustVideoMatting/blob/master/LICENSE) 首行即 GPL v3），不是常见认知里的 MIT。**任何闭源商用 App 都不可打包**，直接排除。
- **通用结论**：真·matting 模型虽然软边最好，但要么**人像专用**（PP-MattingV2/MODNet/RVM），要么**太重**（ViTMatte/MatteFormer/BiRefNet-matting）。对"任意物体抠图"更务实的做法是 **§4 的「SOD 掩码 → trimap → 闭式 matting」后处理**，用经典算法获得软边，而不必背一个重的 matting 网络。

---

## 3. 「框/提示 → 精细掩码」路线（针对"选对主体"）

### 3.1 对比总表

| 模型 | 仓库 / 官方链接 | 许可证 | 模型大小 / 参数量 | 端侧可行 | 对"背景混杂选对主体"的改善 | 商用注意点 |
| --- | --- | --- | --- | --- | --- | --- |
| **SAM 2.1-Tiny** | [facebookresearch/sam2](https://github.com/facebookresearch/sam2) | **Apache-2.0** | **38.9 M**，ckpt ≈ 151 MB | 是（ONNX 有第三方导出） | 点/框显式指定主体，**不再依赖显著性猜测**，混杂场景显著更稳 | 无 |
| **MobileSAM** | [ChaoningZhang/MobileSAM](https://github.com/ChaoningZhang/MobileSAM) | **Apache-2.0** | TinyViT 编码器，总 ≈ 10 M，ckpt ≈ 38 MB | **是（最轻）** | 同上，速度快、边界略逊于 SAM2-Tiny | 无 |
| **EdgeSAM** | [chongzhou96/EdgeSAM](https://github.com/chongzhou96/EdgeSAM) | **S-Lab License 1.0（非商用）** ⚠️ | ≈ 9 M 量级 | 是但不可用 | 最快，但精度退化 | **⚠️ 非商用，排除** |
| **Grounded-SAM-2**（组合） | [IDEA-Research/Grounded-SAM-2](https://github.com/IDEA-Research/Grounded-SAM-2) | **Apache-2.0** | = Grounding DINO + SAM2（重） | 否（整链路端侧吃力） | 开放词汇"说名字→框→掩码"，最强但最重 | 无（组合件均为 Apache-2.0） |
| **Qwen2.5-VL**（出框） | [QwenLM/Qwen2.5-VL](https://github.com/QwenLM/Qwen2.5-VL) | **Apache-2.0** | **3B / 7B / 72B** | **否**（3B 也远超手机内存/算力） | 生成主体框/坐标，但需云端或强力端侧 | 无（但端侧不现实） |

### 3.2 关键结论与细节

- **核心思路成立且更稳**：显著性 SOD 在"多个候选物体 / 背景杂乱"时会**猜错主体**（saliency 只保证"显眼"，不保证"你要的那个"）。用**一次点按 / 拖框**把主体框定后交给 SAM 系，等于**把"选哪个"从模型猜测变成用户显式输入**，这是最稳的解法。
- **端侧首选 MobileSAM（Apache-2.0，约 38 MB）与 SAM 2.1-Tiny（Apache-2.0，38.9 M / ckpt 151 MB）**：两者均已核实为 [Apache-2.0 LICENSE](https://github.com/facebookresearch/sam2/blob/main/LICENSE) / [MobileSAM LICENSE](https://github.com/ChaoningZhang/MobileSAM/blob/master/LICENSE)。SAM2.1-Tiny 在 A100 上 91.2 FPS（[SAM2 README](https://github.com/facebookresearch/sam2)），安卓 CPU 上粗估 **1–3 s / 次**；MobileSAM 更快（约 0.5–1.5 s）。输出仍是**硬二值掩码**，需接 §4 羽化/闭式 matting 才干净。
- **EdgeSAM 许可证已纠正**：官方 [chongzhou96/EdgeSAM LICENSE](https://github.com/chongzhou96/EdgeSAM/blob/master/LICENSE) 首行为 **「S-Lab License 1.0」**，正文明确 **"use for non-commercial purpose"**。**它不是 Apache-2.0，商用不可用**，请从候选里移除。
- **Grounded-SAM-2**：Grounding DINO（开放词汇检测）+ SAM2 的组合，Apache-2.0，但**整链路端侧吃力**（Grounding DINO 本身较重），更适合"云端/近端"场景；若仅需"点/框→掩码"，SAM2/MobileSAM 单用即可，不必上 Grounding。
- **Qwen2.5-VL 出框**：Apache-2.0（[LICENSE](https://github.com/QwenLM/Qwen2.5-VL/blob/main/LICENSE)），但最小 3B，**端侧推理不现实**（内存/时延都超预算）。务实替代：**用户点按**（零模型成本、最稳）或 **端侧轻量检测器**（如 §1/§01 文档里的 MediaPipe/RT-DETR）出框，再喂 SAM2-Tiny；VLM 出框只适合**云端 API** 场景。

---

## 4. 后处理精修（不换模型也能改善边界）

以下均为**经典图像处理算法**（非神经网络），端侧 CPU（OpenCV / 自实现）即可，**无额外许可证风险**，可作为任何模型输出的"通用精修层"。参考实现可看 [rembg 的 `post_process_mask`（alpha_matting）](https://github.com/danielgatis/rembg)。

| 手段 | 作用 | 端侧 CPU 开销 | 效果 | 备注 |
| --- | --- | --- | --- | --- | --- |
| **alpha 羽化 / 高斯模糊边缘** | 对二值掩码做 1–3 px 高斯模糊或 distance-transform + smoothstep，得到 0–255 软 alpha | ~ms 级 | **立竿见影去锯齿**，贴纸边缘不再发白/发硬 | 必做，零成本，先上这个 |
| **引导滤波（guided filter）** | 以原图为引导，让 alpha 边缘贴合真实颜色边缘 | ~10–50 ms（512–1024，有 O(N) 快速版，[fast guided filter 论文](http://kaiminghe.com/eccv10/)） | 边缘"贴边"更准、抑制 halo | OpenCV `ximgproc.guidedFilter`；安卓可用或自实现快速版 |
| **形态学 erode/dilate（生成 trimap）** | 把掩码腐蚀/膨胀出"确定前景 / 确定背景 / 未知"三区 | ~ms 级 | 为闭式 matting 提供 trimap | 必做（若走 matting 路线） |
| **trimap → 闭式 matting（closed-form）** | 在未知区解软 alpha（Levin 2008） | ~0.5–2 s（512，稀疏求解；可用多尺度加速） | **发丝/半透明显著改善**，真·软边 | 即 rembg `alpha_matting` 的做法（pymatting）；纯算法、无模型 |
| **DenseCRF** | 全连接 CRF 边缘精修 | **秒级**（经典实现 CPU 慢，5 次 mean-field 仍偏慢） | 能修边界，但**性价比低** | 安卓 CPU 上不推荐，优先用引导滤波替代 |

### 4.1 关键结论与细节

- **性价比排序：羽化/引导滤波（必做，零成本）> 闭式 matting（做软边）> DenseCRF（不推荐）**。
- **"SOD → trimap → 闭式 matting" 是两条腿一起走**：SOD（或 SAM）给出"主体在哪"，形态学生成 trimap，闭式 matting 在**未知边界区**解出软 alpha。这样既修"选错主体"（靠 SOD/SAM 换对），又修"边界不干净"（靠 matting 软边），且**几乎不增加模型体积**（闭式 matting 是纯算法）。这正是 [rembg 的 alpha_matting 后处理](https://github.com/danielgatis/rembg) 的成熟做法，可直接对标。
- 注意闭式 matting 的**前提是 trimap 要准**：若 SOD 在混杂背景里已经选错主体，trimap 再准也无济于事——所以 §3 的"点选纠偏"与 §4 的"软边精修"是**正交互补**的两件事。

---

## 5. 工程评估：三套可落地的升级路线

> 体积/延迟标注：**"实测值"**来自官方 README/release；**"估算"**按参数量×1 byte 估 int8 体积、按"移动 CPU ≈ A100 的 100~300 倍"估延迟，正式集成前需真机基准测试（见 §8）。

### 路线 A —— 仅换模型：U²-Netp → BiRefNet-T int8 @512（+引导滤波/羽化）

| 项 | 内容 |
| --- | --- |
| 模型清单 | BiRefNet-general（bb_swin_v1_tiny，44 M）导出 int8 ONNX @512；移除 U²-Netp |
| 许可证 | **MIT**（无风险） |
| APK 体积增量 | **+≈55 MB**（fp32 onnx 224 MB → int8 估 55 MB；可进一步看 BiRefNet_lite ≈ +24 MB） |
| 端侧延迟 | 单次抠图**秒级（粗估 int8 2–5 s，4 线程 CPU）**；适合"拍照→转圈→出贴纸"，非实时预览 |
| 对背景混杂改善 | **中等偏强**：BiRefNet 是 SOTA DIS，边界远优于 U²-Netp；但仍是"显著性"选主体，极端多主体混杂仍可能选错 |
| 单主体清晰照回归风险 | **低**：此类场景 BiRefNet 只会更好；风险仅在体积/时延变大 |
| 一句话 | **质量代际提升、零许可证风险、体积/时延是代价**；最推荐作为"换模型"的首选 |

### 路线 B —— 不换/少换模型：现有 SOD（或 SAM 掩码）→ trimap → 闭式 matting + 引导滤波

| 项 | 内容 |
| --- | --- |
| 模型清单 | 保留 U²-Netp（或路线 A 的 BiRefNet-T）；**无新增模型**，加纯算法后处理（闭式 matting + guided filter + 羽化） |
| 许可证 | **无新增**（经典算法，可 OpenCV/自实现） |
| APK 体积增量 | **+0 MB** |
| 端侧延迟 | +≈0.5–2 s（512 闭式 matting）；羽化/引导滤波可忽略 |
| 对背景混杂改善 | **仅改善边界，不改善"选错主体"**；需搭配 §3 点选/SAM 才解决选主体 |
| 单主体清晰照回归风险 | **低**：软边只会让贴纸更干净 |
| 一句话 | **最省、零风险的"边界精修层"**，建议无条件叠加到任何路线之上 |

### 路线 C —— 点/框提示 + SAM2.1-Tiny（或 MobileSAM）选对主体 + 软边精修

| 项 | 内容 |
| --- | --- |
| 模型清单 | SAM 2.1-Tiny（38.9 M，Apache-2.0）或 MobileSAM（≈10 M，Apache-2.0）+ 引导滤波/闭式 matting；VLM 出框可选（云端 Qwen2.5-VL，或端侧轻量检测器） |
| 许可证 | **Apache-2.0**（无风险；**EdgeSAM 因非商用排除**） |
| APK 体积增量 | **+≈38 MB（MobileSAM ckpt）/ +≈45–151 MB（SAM2-Tiny int8/fp32）** |
| 端侧延迟 | 点/框→掩码 **粗估 0.5–3 s**（MobileSAM 更快）；VLM 出框另计（云端延迟或端侧检测器 <100 ms） |
| 对背景混杂改善 | **最强（针对"选对主体"）**：显式点/框指定主体，不再靠显著性猜测；多候选/杂乱背景最稳 |
| 单主体清晰照回归风险 | **中**：SAM 需提示；无提示时须回退到显著性（BiRefNet/U²-Netp），否则单主体场景反而多一步交互 |
| 一句话 | **"选对主体"的正解，与显著性路线互补**；最佳形态是"默认显著性出结果 + 用户点按二次精修" |

---

## 6. 2025–2026 新发布 / 相关模型（纳入）

- **BRIA 侧未见"RMBG-2.5"正式发布**（截至本报告检索，公开可见的是 RMBG-1.4 / RMBG-2.0 及视频背景移除新模型 **FIBO / Fibo-Edit-RMBG**）。[briaai/Fibo-Edit-RMBG](https://huggingface.co/briaai/Fibo-Edit-RMBG) 同样为 **"fill form for non commercial use"** 的非商用模型。结论：**BRIA 全系在未购买授权前都不可商用**。
- **BiRefNet 仍是 2024–2026 开源 DIS/SOD 的事实标准**，且衍生项目活跃（ONNX 社区、TensorRT、ComfyUI 封装等），生态最成熟。
- **SAM 2.1（2024-09）**：相对 SAM 2 的改进版 checkpoint，Tiny 38.9 M、91.2 FPS（A100），[SAM2 README](https://github.com/facebookresearch/sam2)；Apache-2.0，是"提示→精细掩码"路线当前最佳端侧基底。
- 其他 2025 年的轻量 SOD / matting 学术工作（如 GAPNet、Rapid SOD、SEMat 交互 matting 等）多为论文级、**无成熟端侧 ONNX/无商用验证**，暂不纳入生产候选，列入待观察。

---

## 7. 推荐与理由

1. **主路线 = A + B（强烈推荐）**：`BiRefNet-T int8 @512`（MIT）做主体掩码 → `羽化 + 引导滤波 + 闭式 matting` 做软边精修。理由：**边界质量对 U²-Netp 是代际提升、全链路 MIT/Apache-2.0 无风险、模型清单单一**；代价是 +≈55 MB 与单次秒级等待（"拍照学单词"可接受）。
2. **叠加 C（推荐做"点选精修"）**：在 A+B 之上，当用户对自动抠图不满意时，提供"点一下主体 / 框选"触发 **MobileSAM 或 SAM2.1-Tiny** 重新出掩码（再接同一套软边精修）。理由：**这是解决"背景混杂选错主体"的唯一稳解**，且只需在"用户纠偏"时按需加载，不拖累默认流程。
3. **明确规避**：RMBG-1.4/2.0/FIBO（非商用）、EdgeSAM（S-Lab 非商用）、RVM（GPL-3.0）、Ultralytics YOLO 系（AGPL，见 [01 文档](./01-detection-segmentation.md)）。这些要么买授权、要么换 MIT/Apache-2.0 等价物。

---

## 8. 待核实清单（集成前必须落地确认）

- [ ] **真机基准**：BiRefNet-T int8 @512 在本 App 目标机型（中低端安卓 CPU）上的**单次延迟与内存峰值**；官方仅给 A100 GPU 数据，移动端需实测。
- [ ] **int8 量化版体积/精度**：BiRefNet-T int8 的**确切 ONNX 体积与 DIS 精度回退**（本报告 55 MB 为参数量估算）；可参考 [onnx-community/BiRefNet-ONNX](https://huggingface.co/onnx-community/BiRefNet-ONNX) 的 fp16/quantized 版本实测。
- [ ] **ViTMatte 权重许可证**：代码 MIT 已核实，但 HF 权重（hustvl/vitmatte-base-*）的许可条款需打开模型卡逐条确认（是否含非商用条款）。
- [ ] **闭式 matting 端侧实现与耗时**：rembg 的 alpha_matting 依赖 scipy 稀疏求解，**安卓端需替换为可移植实现**（如 OpenCV 或手写多尺度共轭梯度），并实测 512 下耗时。
- [ ] **SAM2-Tiny 的 ONNX 导出与 int8**：官方为 PyTorch checkpoint（151 MB），端侧需走社区 ONNX 导出（如 [vietanhdev/segment-anything-2.1-onnx-models](https://huggingface.co/vietanhdev/segment-anything-2.1-onnx-models)）并验证 ONNX Runtime 安卓兼容性。
- [ ] **PP-MattingV2 的"非人像"适配**：确认其对"动物/物体"是否完全失效，决定是否仅在"人像贴纸"子场景启用。
- [ ] **法律复核**：MIT / Apache-2.0 的最终商用合规，以及若未来仍想用 BRIA 模型时的**授权报价与条款**。

---

## 参考资料

- BiRefNet：https://github.com/ZhengPeng7/BiRefNet （MIT LICENSE 已核实；releases v1 提供 ONNX）
- RMBG-2.0：https://github.com/Bria-AI/RMBG-2.0 / https://huggingface.co/briaai/RMBG-2.0 （CC BY-NC 4.0，非商用）
- RMBG-1.4：https://huggingface.co/briaai/RMBG-1.4 （CC BY-NC / BRIA 非商用许可 PDF）
- U-2-Net：https://github.com/xuebinqin/U-2-Net （Apache-2.0；u2net 176.3 MB / u2netp 4.7 MB）
- DIS（IS-Net）：https://github.com/xuebinqin/DIS （Apache-2.0）
- InSPyReNet：https://github.com/plemeri/InSPyReNet （MIT）
- PaddleSeg / PP-MattingV2：https://github.com/PaddlePaddle/PaddleSeg （Apache-2.0；PP-MattingV2-512 8.95 M / 7.51 GFLOPs）
- ViTMatte：https://github.com/hustvl/ViTMatte （MIT 代码）
- MatteFormer：https://github.com/webtoon/matteformer （Apache-2.0）
- RVM：https://github.com/PeterL1n/RobustVideoMatting （GPL-3.0）
- MODNet：https://github.com/ZHKKKe/MODNet （Apache-2.0）
- SAM 2 / 2.1：https://github.com/facebookresearch/sam2 （Apache-2.0；Tiny 38.9 M）
- MobileSAM：https://github.com/ChaoningZhang/MobileSAM （Apache-2.0）
- EdgeSAM：https://github.com/chongzhou96/EdgeSAM （S-Lab License 1.0，非商用）
- Grounded-SAM-2：https://github.com/IDEA-Research/Grounded-SAM-2 （Apache-2.0）
- Qwen2.5-VL：https://github.com/QwenLM/Qwen2.5-VL （Apache-2.0）
- rembg（alpha matting 后处理参考）：https://github.com/danielgatis/rembg
- BRIA FIBO / Fibo-Edit-RMBG：https://huggingface.co/briaai/Fibo-Edit-RMBG （非商用）
