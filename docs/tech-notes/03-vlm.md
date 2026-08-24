# VLM 调研 —— 拍照学单词 App（识别 + 多语言命名 + 主体定位/抠图）

- **调研日期**：2026-08-24
- **调研对象**：2025–2026 年可用、可自部署或免费/低成本的视觉语言模型（VLM），用于"拍一张日常物体照片 → 识别主体 → 给出目标语言单词 + 例句 → 尽可能定位主体（框/点/掩码）"。
- **口径说明**：许可证与免费额度数字尽量回溯到模型卡 / 官方定价页；无法确认的均标注"**需进一步核实**"。

---

## 结论摘要（TL;DR）

1. **日常物体识别 + 多语言命名**，最稳妥的三档选择：
   - **云端免费/低价**：Google **Gemini 2.5 Flash / Flash-Lite**（AI Studio 免费层，按日限额）、智谱 **GLM-4V-Flash / GLM-4.5V-Flash**（完全免费）、OpenAI **gpt-4o-mini**（无免费但极便宜，~0.02 美分/张）。
   - **自部署（本地/端侧）**：**Qwen3-VL-8B / Qwen2.5-VL-7B**（Apache-2.0，带 grounding，多语言）是精度/成本甜点；轻量端侧用 **Qwen3-VL-4B/2B**、**MiniCPM-V 4.5**（Apache-2.0，INT4 可手机跑）、**Florence-2**（0.23B/0.77B，MIT，框+标签但描述仅英文）。
2. **主体定位**：Qwen 系（Qwen2.5-VL / Qwen3-VL）与 Moondream2、Florence-2 都能直接输出**检测框/点**，够用。
3. **"一个 VLM 连抠图一起做掉"不推荐**：能直接出掩码的模型（Sa2VA、LISA、PixelLM）要么重、要么是研究性代码。**主流最短链路仍是"VLM 出框/点 → SAM/EfficientSAM/MobileSAM 出掩码"**，或干脆用显著性抠图（BiRefNet/rembg）独立完成（本调研不展开，见姊妹调研）。
4. **个人自用（100~1000 张/月）**：免费额度基本够用，付费兜底成本约 **¥0～几元/月**（详见 B.6 成本表）。

---

## A. 开源权重 VLM（可自部署/本地运行）

> 统一对比表见 A.8。

### A.1 Qwen2.5-VL / Qwen3-VL（阿里，Apache-2.0）

- **许可证**：**Apache-2.0**（模型卡 `license: apache-2.0`，已确认）。[ModelScope Qwen2.5-VL-7B-Instruct README](https://www.modelscope.cn/models/Qwen/Qwen2.5-VL-7B-Instruct/resolve/master/README.md)、[Qwen2.5-VL 官方博客](https://qwenlm.github.io/blog/qwen2.5-vl/)
- **Qwen2.5-VL（2025-01）尺寸**：**3B / 7B / 32B / 72B**（Instruct）。[Qwen2.5-VL-7B-Instruct HF](https://huggingface.co/Qwen/Qwen2.5-VL-7B-Instruct)
- **Qwen3-VL（2025-09）尺寸**：**2B / 4B / 8B / 30B-A3B(MoE) / 235B-A22B(MoE)**，另有 Thinking 变体。[Qwen3-VL 官方博客](https://qwenlm.github.io/blog/qwen3-vl/)、[Qwen3-VL 概览（qwen-ai.com）](https://qwen-ai.com/qwen-vision/)
- **grounding 能力**：✅ 直接输出 **bounding box**（1000 归一化坐标，`<|box_start|>`…`<|box_end|>`），支持开放词汇检测 / 指代定位（referring expression），是"识别 + 给框"一体的最强开源选择之一。
- **多语言**：✅ 29+ 语言；**OCR**：✅ 强（文档/截图/手写）；文档理解、视频理解均支持。
- **准确度**：Qwen2.5-VL-7B/32B 在文档理解、OCR、grounding 上对标并部分超过 GPT-4o；Qwen3-VL 进一步提升（尤其 grounding / 工具调用 / agent 场景）。
- **端侧可行性**：7B/8B 可 INT4/GGUF 量化后在高配手机/平板跑（ollama/llama.cpp）；4B/2B 更轻；72B/235B 仅云端。
- **API**：阿里百炼/Model Studio 托管（`qwen2.5-vl-72b/7b/3b-instruct`、`qwen3-vl-*`），按 token 计费，新用户有免费额度（见 B.3）。第三方（SiliconFlow、Groq、OpenRouter、Together 等）也大量托管，常更便宜。

### A.2 MiniCPM-V 2.6 / MiniCPM-V 4.x（面壁智能 OpenBMB）

- **MiniCPM-V 2.6（2024-08）**：8B 参数。许可证为**自定义 "MiniCPM Model License"（非 Apache，商用需走协议/申请）**——这是选型时的注意点。[MiniCPM-V GitHub](https://github.com/OpenBMB/MiniCPM-V)
- **MiniCPM-V 4.0（2025-05）/ 4.5（2025-07）**：**8.1B**（SigLIP2 视觉 + Qwen2.5-7B 语言）。许可证**升级为 Apache-2.0**（模型卡 `license: apache-2.0`，已确认）。[openbmb/MiniCPM-V-4_5 HF](https://huggingface.co/openbmb/MiniCPM-V-4_5)、[license 讨论](https://huggingface.co/openbmb/MiniCPM-V-4_5/discussions/9)
- **端侧运行案例**：✅ 官方提供 INT4 量化（~4–5GB）、llama.cpp / ollama / MNN / llmware 支持，有手机端部署示例，是"手机上跑 8B 级多模态"的代表。[ollama minicpm-v](https://registry.ollama.ai/library/minicpm-v)
- **能力**：强 OCR、多语言、图像理解；grounding 弱于 Qwen 系（非核心卖点）。

### A.3 SmolVLM2（Hugging Face，Apache-2.0）

- **尺寸**：**256M / 500M / 2.2B**（含 Video-Instruct 变体）。**Apache-2.0**。[SmolVLM2-2.2B-Instruct HF](https://huggingface.co/HuggingFaceTB/SmolVLM2-2.2B-Instruct)、[SmolVLM2 官方博客](https://huggingface.co/blog/smolvlm2)
- **端侧**：✅ 极小，可 WebGPU（transformers.js）/ iOS（Core ML）/ Android / llama.cpp 运行，真·端侧。
- **能力**：图像+视频理解、caption、可选**目标检测**（输出框，精度一般）。**多语言命名/grounding 精度弱**，更适合"轻量描述 + 后端翻译"的兜底，不适合作为高精度识物的主模型。

### A.4 Moondream2（Apache-2.0）

- **尺寸**：**1.86B**（约 1.9B）。**Apache-2.0**（模型卡 `license: apache-2.0`，已确认）。[vikhyat/moondream2 HF](https://huggingface.co/vikhyat/moondream2)、[GitHub vikhyat/moondream](https://github.com/vikhyat/moondream)
- **能力**：✅ 一体式小模型，原生支持 **caption（描述）**、**detect（输出框 + 类别）**、**point（指代/grounding 出点）**、query、gaze。非常适合"检测主体物体 + 给框/点"。
- **端侧**：✅ 极轻，CPU 可跑；官方仓库含 **Android 示例**（[moondream android 目录](https://github.com/vikhyat/moondream/tree/main/android)）。
- **局限**：caption **以英文为主**，多语言命名需另接翻译/词典；无 OCR。

### A.5 Florence-2（微软，MIT）

- **尺寸**：**0.23B（base）/ 0.77B（large）**。**MIT**。[microsoft/Florence-2-large HF](https://huggingface.co/microsoft/Florence-2-large)、[GitHub microsoft/Florence-2](https://github.com/microsoft/Florence-2)
- **一体式视觉基础模型**（统一 prompt）：`<CAPTION>` / `<DETAILED_CAPTION>` / `<MORE_DETAILED_CAPTION>`（详细描述）、`<REGION_PROPOSAL>`（**开放词汇检测，输出框**）、`<CAPTION_TO_PHRASE_GROUNDING>`（指代定位）、`<REGION_CAPTION>`、`<OCR>`、`<OCR_WITH_REGION>`、`<OD>`（COCO 类目）。
- **端侧**：✅ 0.23B 极轻（ONNX/TFLite 可跑手机），是"本地出框 + 标签"的极低成本方案。
- **多语言**：❌ caption/描述为**英文**；"物体英文名 → 目标语言"需再走翻译层（词典或 LLM）。这是与 Qwen 系的关键差距。

### A.6 InternVL3 / DeepSeek-VL2 / Llama 3.2 & 4 / Molmo / PaliGemma 2 & Gemma 3 / GLM-4V-9B

| 模型 | 尺寸 | 许可证 | 备注（对本 App 的意义） |
| --- | --- | --- | --- |
| **InternVL3**（上海 AI Lab） | 1B/2B/8B/14B/38B/78B | **MIT** | 开源多模态强者，8B+ 精度好；可作 Qwen 系替代。[OpenGVLab/InternVL3-8B](https://huggingface.co/OpenGVLab/InternVL3-8B) |
| **DeepSeek-VL2**（DeepSeek） | 1B/2.8B(MoE)/4.5B(MoE) | **MIT** | 开源权重可自部署；⚠️ **DeepSeek 官方 API 不支持图片输入**（chat 仅文本），只能自己部署。[GitHub](https://github.com/deepseek-ai/DeepSeek-VL2) |
| **Llama 3.2 Vision**（Meta） | 11B/90B | Llama 3.2 Community License（商用允许，MAU<700M） | 图像理解强，但**无 grounding/框**；11B 可量化端侧。[Meta 博客](https://ai.meta.com/blog/llama-3-2/) |
| **Llama 4**（Scout/Maverick） | 17B×16E / 17B×128E（MoE） | Llama 4 Community License | 原生多模态，但**巨大、非端侧**，个人自用不划算。[Meta 博客](https://ai.meta.com/blog/llama-4-multimodal-intelligence/) |
| **Molmo**（AI2） | 1B/7B(7B-D/7B-O)/72B；MolmoE-1B（7B 总参 1B 激活） | **Apache-2.0** | 开源数据 PixMo，7B-D 性价比高，有 **pointing（输出点）** 能力；英文为主。[allenai/Molmo-7B-D-0924](https://huggingface.co/allenai/Molmo-7B-D-0924) |
| **PaliGemma 2**（Google） | 3B/10B/28B | **Gemma 条款** | 预训练迁移任务：caption/**检测/分割**/OCR；3B 多语言（34+ 语）；**Gemma 许可非 OSI 开源**（权重免费、商用有条款限制）。[google/paligemma2-3b-pt-224](https://huggingface.co/google/paligemma2-3b-pt-224) |
| **Gemma 3**（Google） | 4B/12B/27B（多模态） | **Gemma 条款** | 4B 可端侧，多语言；同样非严格开源。[google/gemma-3-4b-it](https://huggingface.co/google/gemma-3-4b-it) |
| **GLM-4V-9B**（智谱，2024-12） | ~13B 总参（9B 激活类） | **自定义协议，商用需免费申请授权** | 早期开源 VLM；商用有条件，选型注意。[THUDM/glm-4v-9b](https://huggingface.co/THUDM/glm-4v-9b) |

> 补充：智谱后续 **GLM-4.5V**（106B，2025-07 起）与 **GLM-4.6V / GLM-4.6V-Flash（9B）** 已按更宽松许可开源（GLM-4.6V 为 **MIT**，需进一步核实确切字段），且 GLM-4.6V-Flash 免费。[zai-org/GLM-4.6V](https://huggingface.co/zai-org/GLM-4.6V)、[GLM-4.6V 报道](https://venturebeat.com/ai/z-ai-debuts-open-source-glm-4-6v-a-native-tool-calling-vision-model-for)

**"是否算真正开源"的判定**：Apache-2.0 / MIT / Llama 社区许可属于**可自由商用**的开源/开放权重；**Gemma 条款**（Google）权重免费且允许商用，但附禁止条款、非 OSI 开源；**GLM-4V-9B 旧协议**商用需申请授权。个人自用 + 若未来商用，优先选 Apache-2.0 / MIT 系（Qwen、MiniCPM-V 4.x、Florence-2、Moondream2、InternVL3、Molmo）。

### A.7 能直接输出分割掩码的 VLM（"一个模型连抠图也做掉"）

| 模型 | 出处 | 尺寸 | 许可证 | 端侧 | 结论 |
| --- | --- | --- | --- | --- | --- |
| **Sa2VA**（SAM2 + LLaVA/InternVL） | ByteDance | 4B / 8B / 26B / 72B | 基于 Apache-2.0（SAM2 + LLaVA-OneVision） | 8B INT4 强设备可跑，4B 勉强 | **唯一较成熟的"掩码 + 文本"一体化开源方案**；但 4B/8B 对手机仍偏重，且部署复杂度高于"框 + SAM"。[GitHub ByteDance/Sa2VA](https://github.com/ByteDance/Sa2VA)、[Sa2VA-8B HF](https://huggingface.co/ByteDance/Sa2VA-8B) |
| **LISA**（LLaVA + SAM，2023） | dvlab-research | ~7B(LLaVA)+SAM | 研究性（代码开源，许可需核实） | ❌ 研究原型 | 早期"LLM 出 embedding → SAM 出掩码"，非生产级。[GitHub dvlab-research/LISA](https://github.com/dvlab-research/LISA) |
| **PixelLM**（LLM + 像素解码器 + SAM，2023） | 学术 | ~7B | 研究性 | ❌ | 研究原型，多掩码输出，非生产级。[GitHub MaureenZOU/PixelLM](https://github.com/MaureenZOU/PixelLM) |

**为什么主流仍是"VLM 输出框/点 + SAM 系出掩码"**：
1. **SAM 系又快又小又准**：EfficientSAM / MobileSAM / EdgeSAM 可在手机端毫秒级出高质量掩码，且与框/点输入天然解耦。
2. **VLM 的 grounding（框/点）语言对齐最好**，专责"定位哪个物体"；掩码生成是纯视觉几何任务，交给 SAM 更稳。
3. **一体化掩码 VLM 又重又少**：Sa2VA 8B 起步，生态和量化支持远不如"轻 VLM + 轻 SAM"这条被广泛验证的链路；维护成本高。
4. **灵活性**：抠图可完全离线/本地化（rembg/BiRefNet 显著性抠图甚至不需要 VLM），识别与抠图解耦便于独立优化。

---

## B. 免费/低成本云端 VLM API（个人自用成本）

### B.1 Google Gemini（AI Studio 免费层）

- **免费层（AI Studio，绑 Google 账号即可）**：按**每日请求数（RPD）+ 每分钟请求数（RPM）**限额，无 token 总量到期概念。当前（需进一步核实最新值）：
  - **Gemini 2.5 Flash**：约 **500 RPD / 15 RPM**（历史值 1000 RPD，后下调）。
  - **Gemini 2.5 Flash-Lite**：约 **1000 RPD**（免费，性价比最高的视觉档）。
  - **Gemini 2.5 Pro**：约 50 RPD（免费但量少）。
  - 来源：[Gemini API 定价页](https://ai.google.dev/gemini-api/docs/pricing)、[免费层讨论](https://discuss.ai.google.dev/t/limits-of-free-tier-api-vs-ai-studio/94918)
- **付费单价（需核实）**：Gemini 2.5 Flash 约 **$0.30/M 输入、$2.50/M 输出**；Flash-Lite 约 **$0.10/M 输入、$0.40/M 输出**。[Gemini 2.5 Flash-Lite 定价](https://crazyrouter.com/en/blog/gemini-2-5-flash-lite-pricing)
- **对本 App**：✅ 免费层对个人（每天几百张）基本够用；多语言命名质量高；Flash-Lite 是免费档首选。

### B.2 智谱 GLM-4V-Flash / GLM-4.5V

- **GLM-4V-Flash / GLM-4.5V-Flash**：**完全免费**（bigmodel.cn 开放平台），有速率限制（约每分钟若干次，需核实确切值）。精度口碑：免费档里较高（Flash 9B 评测接近 Qwen2-VL 级别）。[智谱开放平台定价](https://open.bigmodel.cn/pricing)、[GLM-4.6V-Flash 评测](https://binaryverseai.com/glm-4-6v-review-benchmarks-pricing-local-install/)
- **GLM-4.5V（106B，付费）**：输入约 **¥4/M、输出约 ¥12/M**（需核实）；也有免费 Flash 版。[智谱 GLM-4.5V 报道](https://tech.ifeng.com/c/8ljwZ7Y4SVk)
- **对本 App**：✅ 免费 + 中文语境友好 + 多语言；国内直连方便，是免费云端的首选之一。

### B.3 阿里百炼 Qwen3-VL / Qwen-VL-Max

- **新用户免费额度**：每个模型**约 100 万 tokens** 免费（限时，需核实有效期与是否覆盖 VL 系列）。
- **托管单价（约，国际站 Model Studio，需核实）**：
  - `qwen2.5-vl-72b-instruct`：约 **$0.70/M 输入、$2.80/M 输出**
  - `qwen2.5-vl-7b-instruct`：约 **$0.08/M 输入、$0.32/M 输出**
  - `qwen2.5-vl-3b-instruct`：约 **$0.025/M 输入、$0.10/M 输出**
  - `qwen-vl-max`（旗舰）：更高，见定价页。
  - 来源：[阿里百炼模型定价](https://help.aliyun.com/zh/model-studio/model-pricing)
- **对本 App**：✅ 与 A.1 开源同源，云端托管省心，7B 档极便宜。

### B.4 OpenAI gpt-4o-mini / gpt-4.1-mini（无免费，但单价极低）

- **单价**：gpt-4o-mini **$0.15/M 输入、$0.60/M 输出**；gpt-4.1-mini **$0.10/M 输入、$0.40/M 输出**（图像按 token 计，与文本同价）。[OpenAI 定价](https://openai.com/api/pricing/)、[gpt-4o-mini 模型页](https://developers.openai.com/api/docs/models/gpt-4o-mini)
- **单张照片 token 估算**（high detail）：图片缩放至 ≤2048×2048 后按 512×512 切 tile，每 tile 170 tokens + 85 基础 tokens。若把照片压到 **1024×1024（4 tile）≈ 765 tokens**，输出（单词+例句）约 100–150 tokens。
  - gpt-4o-mini：`765×$0.15/M + 120×$0.60/M ≈ $0.00019`（**≈0.02 美分/张**）
  - gpt-4.1-mini：`765×$0.10/M + 120×$0.40/M ≈ $0.00012`（**≈0.012 美分/张**）
- **月成本**：1000 张/月 ≈ **$0.12–0.19（约 ¥0.9–1.4）**。几乎可忽略。

### B.5 其他免费/低价渠道

| 渠道 | 免费层/配额 | 支持的视觉模型 | 备注 |
| --- | --- | --- | --- |
| **Groq** | 免费层（有 RPM/TPM 限制，需核实） | Llama-3.2-11B/90B-Vision、Qwen2.5-VL / Qwen3-VL | 推理极快；免费档可用视觉。[Groq models](https://console.groq.com/docs/models) |
| **Cloudflare Workers AI** | 免费 **10,000 neurons/天** | Llama 3.2 11B Vision、Qwen2-VL-7B 等 | 适合轻量全球部署。[Workers AI](https://developers.cloudflare.com/workers-ai/) |
| **OpenRouter** | `:free` 模型（免费，约 50 req/day，需核实） | Qwen2.5-VL-72B-Instruct:free、meta-llama/llama-4-scout:free 等 | 免费入口，模型轮换频繁。[OpenRouter Qwen2.5-VL-72B:free](https://openrouter.ai/qwen/qwen-2.5-vl-72b-instruct:free) |
| **Cerebras** | 免费层（高速推理） | Llama 3.3 70B 等；视觉支持有限（需核实） | 文本为主，视觉暂非强项。[Cerebras](https://cerebras.ai/) |
| **SiliconFlow** | 新用户送额度；Qwen-VL 系列低价托管 | Qwen2.5-VL / Qwen3-VL 全系 | 国内低价首选，常低于百炼。[SiliconFlow](https://siliconflow.cn/pricing) |

### B.6 汇总表：模型 × 免费额度/单价 × 个人月成本（100~1000 张/月）

> 单张按：图片 ~765 tokens（1024×1024）+ 输出 ~120 tokens 估算；免费额度优先，超出才计费。

| 模型 | 免费额度 | 付费单价（约） | 100 张/月 | 1000 张/月 |
| --- | --- | --- | --- | --- |
| Gemini 2.5 Flash | ~500 RPD 免费 | $0.30/M in / $2.50/M out | 免费 | 免费（若超限 ~$0.6–2/月） |
| Gemini 2.5 Flash-Lite | ~1000 RPD 免费 | $0.10/M in / $0.40/M out | 免费 | 免费（若超限 ~$0.2–0.5/月） |
| 智谱 GLM-4V-Flash / 4.5V-Flash | **完全免费** | — | ¥0 | ¥0 |
| 智谱 GLM-4.5V | 无/少量 | ¥4/M in / ¥12/M out | ¥0.7 | ¥7 |
| Qwen2.5-VL-7B（百炼/硅流） | 新用户~100 万 tokens | $0.08/M in / $0.32/M out | ~$0.01 | ~$0.1 |
| gpt-4o-mini | 无 | $0.15/M in / $0.60/M out | ~$0.019 | ~$0.19 |
| gpt-4.1-mini | 无 | $0.10/M in / $0.40/M out | ~$0.012 | ~$0.12 |
| 本地部署（Qwen3-VL-8B / MiniCPM-V 4.5 / Florence-2） | —（一次性硬件成本） | —（电费忽略） | ¥0 | ¥0 |

**结论**：个人自用场景，**免费额度已足够**（Gemini Flash-Lite / 智谱 Flash / 百炼新用户额度三者任选其一即可覆盖每天几十~几百张）；付费兜底月成本**普遍 < ¥10**。

---

## C. 准确度与主体提取评估

### C.1 日常物体识别 + 多语言命名口碑

- **Qwen2.5-VL vs GPT-4o / Gemini**：Qwen2.5-VL-7B/32B 在 **OCR、文档理解、grounding** 上对标/部分超过 GPT-4o，日常物体识别与通用 VQA 接近 GPT-4o/Gemini Flash 水平，且**多语言（含日/韩/西）更强**；Qwen3-VL 进一步领先 grounding 与 agent 场景。[Qwen2.5-VL 官方博客（基准）](https://qwenlm.github.io/blog/qwen2.5-vl/)、[Qwen3-VL 报告解读](https://qwen-ai.com/qwen-vision/)
- **GLM-4V-Flash / GLM-4.6V-Flash**：免费档里精度口碑好，9B Flash 评测接近甚至部分超过 Qwen2-VL 同级；多语言（中英日韩）表现好。[GLM-4.6V 评测](https://binaryverseai.com/glm-4-6v-review-benchmarks-pricing-local-install/)、[GLM-4V-9B vs Flash 实测](https://blog.csdn.net/weixin_32480007/article/details/157951718)
- **通用结论**：对"拍一张日常物体 → 给出目标语言准确单词 + 例句"这一任务，**≥7B 的现代 VLM（Qwen2.5/3-VL、MiniCPM-V 4.5、InternVL3-8B、Gemini Flash、gpt-4o-mini、GLM-4.5V）都可靠**；**小模型（Moondream2、Florence-2、SmolVLM2）英文命名可靠，但多语言命名需另接翻译/词典层**。要"例句"则必须用 LLM 类 VLM（Florence-2/Moondream2 不能生成例句，只能给 caption/框）。

### C.2 单 VLM 出掩码的现状与最短链路

- **现状**：能"识别 + 出掩码"一体化且开源的，实际可用的只有 **Sa2VA**（ByteDance，4B/8B 起步）；LISA/PixelLM 为研究原型。Sa2VA 8B 对手机仍偏重，部署与量化生态弱于"轻 VLM + SAM"组合。
- **最短链路（推荐）**：
  1. **VLM 出框/点**：Qwen2.5-VL / Qwen3-VL / Moondream2 / Florence-2 输出主体框或中心点。
  2. **SAM 系出掩码**：框/点喂给 **SAM / EfficientSAM / MobileSAM / EdgeSAM**（端侧毫秒级）得到精确掩码。
  3. **或显著性抠图独立完成**：**BiRefNet / rembg（U2-Net / IS-Net）** 直接显著性抠图，无需 VLM 定位（对"单主体居中"的照片最省事）。
- **结论**：**不必追求"单 VLM 连抠图一起做掉"**；"VLM 框/点 + SAM 系掩码"是工程上最稳、最省、最易端侧化的组合。此部分细节由分割模型专项调研覆盖。

---

## 附：需进一步核实的数字清单

1. Gemini 免费层**当前**确切 RPD/RPM（500/1000 RPD 等，Google 2025 年多次调整）。
2. Gemini 2.5 Flash / Flash-Lite 付费单价当前值。
3. 智谱 GLM-4V-Flash 速率限制确切值、GLM-4.5V 单价。
4. 阿里百炼**新用户免费额度是否覆盖 Qwen-VL 系列**及有效期、qwen2.5-vl / qwen3-vl 当前单价。
5. Groq / OpenRouter / Cerebras 免费层当前视觉模型与速率限制。
6. MiniCPM-V 4.5 模型卡 `license` 字段是否为 Apache-2.0（多方来源显示是，建议部署前再点一次模型卡确认）。
7. GLM-4.6V / GLM-4.6V-Flash 确切开源许可字段（MIT 待确认）。
8. Sa2VA 各尺寸许可证字段（SAM2/LLaVA-OneVision 均为 Apache-2.0，合并产物以仓库/模型卡为准）。

---

## 免费/低成本推荐组合（最终）

| 场景 | 推荐 | 理由 |
| --- | --- | --- |
| **纯免费云端（首选）** | **Gemini 2.5 Flash-Lite** 或 **智谱 GLM-4V-Flash** | 免费额度够个人用，多语言 + 例句质量高，零成本 |
| **极低成本云端兜底** | **gpt-4o-mini / gpt-4.1-mini** | ~0.02 美分/张，识别+翻译最稳 |
| **本地/端侧自部署** | **Qwen3-VL-8B（或 Qwen2.5-VL-7B）** 主识别；轻量用 **Qwen3-VL-4B/2B** 或 **MiniCPM-V 4.5（INT4）**；纯检测给框用 **Florence-2 / Moondream2** | Apache-2.0，Qwen 系自带 grounding + 多语言 + OCR |
| **抠图** | 不追求单模型；**VLM 框/点 → SAM/MobileSAM 掩码**，或 **rembg/BiRefNet 显著性抠图** | 最稳、最省、可端侧 |
