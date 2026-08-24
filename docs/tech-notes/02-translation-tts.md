# 拍照学单词：翻译 / 多语言命名资源 / 发音 TTS 开源方案调研

- **调研日期**：2026-08-24
- **调研目的**：为"拍照识别物体 → 显示英语名词（如 `cat`、`banana`）→ 可切换日/韩/西等多语言 → 可发音"的 App，梳理**开源/免费**的（1）词典/命名资源、（2）端侧神经机器翻译、（3）云端翻译免费额度、（4）发音 TTS、（5）端到端参考项目。逐项给出仓库/官网链接、许可证、模型大小、端侧可行性、免费额度与商用注意点。
- **方法**：以 GitHub 仓库 LICENSE/README（经 `raw.githubusercontent.com` 与 GitHub REST API 直读）、Hugging Face 模型卡、官方定价页为一手来源；web 检索辅助核对。Hugging Face 站点在调研当日网络不可达，其模型卡许可证以检索到的模型卡原文/镜像与官方仓库 issue 交叉验证。
- **配套文档**：本报告与 [01-detection-segmentation.md](./01-detection-segmentation.md)（检测+抠图）、[03-vlm.md](./03-vlm.md)（多模态大模型）、[capwords-app-research.md](../capwords-app-research.md)（CapWords 产品调研）互为补充。CapWords 本体的"识物→多语言"实为调用 ChatGPT-4 一次完成；本报告聚焦**可自持、可离线、许可证可控**的开源替代。

---

## 结论摘要（TL;DR）

- **"英文类别名 → 多语言名词"这一需求，本质上不需要神经机器翻译（NMT）**。识物环节输出的是**名词/短语**（`cat`、`banana`），不是整句，用**多语言词典/知识图谱查表**即可离线、毫秒级、免费完成，且名词更"干净"（无 MT 的用词漂移）。首选 **ConceptNet（多语言 wordform/翻译关系）+ Open Multilingual WordNet / Wiktionary 抽取**。
- **许可证最大风险点（务必注意）**：
  - **NLLB-200 / NLLB-200-distilled-600M 权重 = CC-BY-NC-4.0（禁止商用）**，是"单模型 200 语种"里最容易踩的雷。
  - **Wiktionary 文本 / ConceptNet 数据 = CC BY-SA**（相同方式共享），用它衍生出的词典库**也必须以 CC BY-SA 发布**——作为私有 App 内置数据通常没问题，但不能"闭源再分发改编数据库"。
  - **Argos Translate 代码是 MIT，但其预训练语言模型包的许可证并未逐模型列明**（官方 issue #76 直陈此问题），存在合规不确定性。
  - **LibreTranslate（AGPL-3.0）/ Free Dictionary API（GPL-3.0）** 属 copyleft：自建/改造服务需开源对应代码。
  - **edge-tts（LGPLv3）** 实际调用微软 Edge 在线 TTS 服务，**无官方授权 API，商用存在 ToS 风险**。
- **端侧 NMT 推荐**：真需要整句翻译时，用 **Helsinki-NLP Opus-MT（模型卡 CC-BY-4.0，可商用，需署名）+ CTranslate2（MIT，int8 量化 ~4× 缩小）**，单语言对约 300 MB、int8 后约 80 MB；**M2M100（MIT）单模型多语种但体积大（418M ≈ 1.7 GB）** 作次选。**NLLB 因 NC 禁商用，仅可评估/学术用**。
- **云端翻译免费额度（月）**：Azure Translator F0 **200 万字符** > DeepL API Free **50 万字符** ≈ Google Cloud Translation **50 万字符** > MyMemory（匿名 ~5000 字符/天，记忆库质量一般）。百度/有道有免费档但额度不透明、需实名。
- **发音 TTS 推荐**：端侧 **Piper（MIT）/ Sherpa-ONNX（Apache-2.0）** 为主（多语言含日/韩/西，模型几十 MB、实时），云 **Azure Speech F0 免费 50 万 neural 字符/月** 为备。
- **MVP 取舍总判**：**名词显示用"词典优先"（离线、免费、快、干净）**；**整句/长文本翻译再叠加"端侧 Opus-MT"或"云端免费层"**；**发音用端侧 Piper/Sherpa**。详见第 6 节。

---

## 1. 词典 / 命名资源（首选，速度快、名词干净）

### 1.1 对比总表

| 资源 | 仓库 / 官网 | 许可证 | 规模 | 离线可用 | 免费额度 | 能否直接"英→多语言名词" | 商用注意点 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **WordNet**（Princeton，nltk 内置） | [nltk/nltk](https://github.com/nltk/nltk)、[Princeton 许可页](https://wordnet.princeton.edu/license-and-commercial-use) | **WordNet 3.0 License**（BSD 式，免版税、可用作任何目的）；nltk 本体 **Apache-2.0** | 名词 synset 约 11.7 万 | 是（nltk 语料 ~10 MB 压缩包） | 完全免费 | **否**——只给英文同义词/释义，不直接给日/韩/西名词 | 需保留版权与免责声明；**Princeton 名字不得用于广告** |
| **ECDICT**（开源英汉词典） | [skywind3000/ECDICT](https://github.com/skywind3000/ECDICT) | **MIT** | 约 77 万词条（CSV/SQLite） | 是（单文件 ~几十 MB） | 完全免费 | **仅英→中**，不覆盖日/韩/西 | 友好（MIT）；但只解决"显示中文" |
| **Free Dictionary API** | [meetDeveloper/freeDictionaryAPI](https://github.com/meetDeveloper/freeDictionaryAPI)、[dictionaryapi.dev](https://dictionaryapi.dev) | **GPL-3.0**（代码）；数据源自 Wiktionary（CC BY-SA） | 英文词典（定义+音标+部分发音） | 可自建（GPL） | 托管 API 免费，无 SLA/无正式额度（社区反馈约 450 次请求/5 分钟/IP） | **否**——英文定义为主，非多语言翻译 | 托管服务稳定性无保障；数据 CC BY-SA；代码 GPL 传染 |
| **Wiktionary** | [wiktionary.org](https://www.wiktionary.org)、机器可读抽取 [kaikki.org](https://kaikki.org) | 文本 **CC BY-SA 4.0**（2023 起）+ GFDL | 全语种、含 Translation 段落 | 是（dump 需预处理） | 免费 | **是**——Translation 段落可抽取"cat → 猫 / 猫 / gato…" | **CC BY-SA**：改编衍生库须同许可；原始 dump 体积大、需清洗 |
| **ConceptNet** | [commonsense/conceptnet5](https://github.com/commonsense/conceptnet5)、[API wiki](https://github.com/commonsense/conceptnet5/wiki/API) | **代码 Apache-2.0**；**数据 CC BY-SA 4.0** | 多语言常识图谱，含 wordform/翻译关系 | 是（SQLite dump / conceptnet-lite） | 免费 API（无需 key，有速率限制） | **是**——多语言 wordform 与 Translation 关系最直接命中需求 | **数据 CC BY-SA**：抽取产物需注意 share-alike |

### 1.2 关键结论与细节

- **WordNet 本体不能直接做多语言**。它给的是"英文名词 → 英文同义词/上位词/释义"（`cat → feline, domestic cat…`），**没有日/韩/西译文**；多语言要靠 **Open Multilingual WordNet（OMW）** 的 Inter-Lingual Index（ILI）把各语种 wordnet 对齐。许可证方面，Princeton 的 **WordNet 3.0 License** 明确"可用作任何目的、免版税"，是商用友好型（BSD 式），唯一约束是保留声明、且不能用 "Princeton" 名字做宣传。[WordNet 许可页](https://wordnet.princeton.edu/license-and-commercial-use)
- **ECDICT 是"英→中"单语向**，MIT 许可证非常干净（LICENSE 已直读确认），适合"先出英文、顺手给中文释义"，但对日/韩/西无能为力。若产品目标是"英文为主 + 中文备注"，ECDICT 是最省事的离线词库。[ECDICT](https://github.com/skywind3000/ECDICT)
- **ConceptNet 是最贴合"英→多语言名词"的免费离线数据源**：其多语言 wordform 与 `/r/TranslationOf`、`/r/RelatedTo` 关系可直接给出 `cat` 在各语种的名词形式。数据 CC BY-SA 4.0（LICENSE.txt 直读确认），代码 Apache-2.0（setup.py 直读确认）。**注意 share-alike**：若你抽取并"再分发"一个词典数据库，该数据库须同样以 CC BY-SA 授权；仅"作为 App 内置只读数据"风险较低。[conceptnet5 LICENSE](https://github.com/commonsense/conceptnet5/blob/master/LICENSE.txt)
- **Wiktionary** 是最全但最"重"的免费多语言词典：Translation 段落可覆盖 cat→日语「猫」、韩语「고양이」、西语「gato」等，但原始 dump 以 XML 呈现、需自己解析，或直接用 [kaikki.org](https://kaikki.org) 的机器可读抽取（同为 CC BY-SA）。
- **评估结论**：**"英文类别名 → 多语言名词"可完全离线用这些资源完成**——推荐组合 **ConceptNet（查多语言名词）+ ECDICT（中文释义/音标）+ 可选 OMW/Wiktionary 兜底**。速度毫秒级、名词干净、零云成本；唯一持续义务是 CC BY-SA 的署名/相同方式共享。

---

## 2. 端侧神经机器翻译（NMT）

### 2.1 对比总表

| 方案 | 仓库 / 模型卡 | 代码许可证 | 权重许可证 | 模型大小（约） | 端侧（Android/iOS）可行性 | 商用注意点 |
| --- | --- | --- | --- | --- | --- | --- |
| **Argos Translate** | [argosopentech/argos-translate](https://github.com/argosopentech/argos-translate) | **MIT**（或 CC0 双许可） | **模型包未逐模型列明许可证**（[issue #76](https://github.com/argosopentech/argos-translate/issues/76)） | 单语言对 ~100–300 MB | 中——Python 优先，移动端需经 CTranslate2 C++/自行封装 | 代码友好；**模型许可不透明是主要风险** |
| **Helsinki-NLP Opus-MT** | [Helsinki-NLP/Opus-MT](https://github.com/Helsinki-NLP/Opus-MT)、模型卡如 [opus-mt-en-ja](https://huggingface.co/Helsinki-NLP/opus-mt-en-ja) | 训练/转换工具 MIT | **CC-BY-4.0**（模型卡 `license: cc-by-4.0`） | 单语言对 ~74M 参数、~300 MB | 是——经 Marian / CTranslate2 / ONNX 均可用 | **可商用，需署名**；非 NC |
| **NLLB-200 / NLLB-200-distilled-600M** | [facebookresearch/fairseq](https://github.com/facebookresearch/fairseq)、[nllb-200-distilled-600M](https://huggingface.co/facebook/nllb-200-distilled-600M) | 代码 MIT | **CC-BY-NC-4.0（禁止商用）**（[fairseq issue #5647](https://github.com/facebookresearch/fairseq/issues/5647)） | 600M ≈ 2.4 GB fp32（int8 ≈ 600 MB）；1.3B/3.3B/54B 更大 | 是（经 CTranslate2/ONNX），但偏重 | **❌ 权重禁商用**——重大限制，仅评估/学术/政府免费服务需个案确认 |
| **M2M100** | [facebook/m2m100_418M](https://huggingface.co/facebook/m2m100_418M)（fairseq） | 代码 MIT | **MIT** | 418M ≈ 1.7 GB fp32 | 是，但体积大、内存高 | 友好（MIT，可商用） |
| **MarianMT**（框架） | [marian-nmt/marian-dev](https://github.com/marian-nmt/marian-dev) | **MIT** | 权重随模型（Helsinki-NLP 模型 = CC-BY-4.0） | 随模型 | 是（C++ 引擎，社区有移动端移植） | 框架友好；注意所选权重的许可 |
| **CTranslate2**（推理引擎） | [OpenNMT/CTranslate2](https://github.com/OpenNMT/CTranslate2) | **MIT** | —（引擎） | int8 量化 ~4× 缩小 | 是（C++，CPU 优化好；移动端需自行编译/封装） | 友好（MIT） |

### 2.2 关键结论与细节

- **许可证核实结论（重点回答"Opus-MT 是不是 CC-BY-NC"）**：Helsinki-NLP 发布的 **Opus-MT 模型卡标注 `license: cc-by-4.0`（可商用、需署名），并非 CC-BY-NC**。但要注意**训练语料来自 OPUS 各公开平行语料**，个别语料的来源许可更复杂；**作为"成品模型"使用时按模型卡 CC-BY-4.0 处理即可**，若自行再训练/微调需回头审查语料许可。[模型卡示例 opus-mt-en-de 原文](https://huggingface.co/Helsinki-NLP/opus-mt-en-de)
- **NLLB-200 权重是 CC-BY-NC-4.0**，这是 Meta 明确的选择（[fairseq issue #5647](https://github.com/facebookresearch/fairseq/issues/5647) 就"政府免费公共服务是否落入 NC"直接发问，官方未给出可商用豁免）。**结论：商业化 App 不可直接打包 NLLB 权重**，除非取得 Meta 商业授权。
- **M2M100 权重为 MIT**（模型卡与派生镜像一致标注 `license: mit`），是"单模型覆盖 ~100 语种"里**许可证最干净**的选择，但 418M 参数 ≈ 1.7 GB fp32、内存占用高，int8 后仍 ~400 MB，对手机偏重，适合"服务端/桌面"而非移动端首日装机。
- **Argos Translate 的坑**：代码 MIT 很干净，但**预训练 `.argosmodel` 包的许可证没有逐模型列出**——官方 issue #76「List license for language models」正是问"MIT 是否覆盖模型"，未见逐模型许可证清单。**结论：代码可放心用，但直接分发其模型包有合规不确定性**（其训练数据来自 OPUS，预期为 CC 系，但未逐一声明）。
- **端侧可行性小结**：
  - **单语言对最轻量**：Opus-MT（~300 MB / int8 ~80 MB）+ CTranslate2，手机 CPU 可实时；缺点是一对语言一个模型，多语言需打包多份。
  - **多语言单模型**：M2M100（MIT，重）或 NLLB（NC，禁商用）——工程与许可证需二选一权衡。
  - **最实用**：若只做"名词/短语"翻译，**回到第 1 节词典方案即可，无需 NMT**；NMT 仅用于整句翻译的增强场景。

---

## 3. 云端翻译（免费额度 / 自建）

### 3.1 对比总表

| 服务 | 官方定价/文档 | 许可证/条款 | 免费额度（调研日） | 商用注意点 |
| --- | --- | --- | --- | --- |
| **LibreTranslate（自建）** | [LibreTranslate/LibreTranslate](https://github.com/LibreTranslate/LibreTranslate) | **AGPL-3.0**（代码）；底层 Argos 模型（许可不透明） | 自建则**无用量限制**（成本=服务器）；官方托管 [libretranslate.com](https://libretranslate.com) 有免费档+付费 API key | **AGPL**：作为 SaaS 对外提供服务须开源服务端代码；模型许可同 Argos 需注意 |
| **DeepL API Free** | [Usage and limits](https://developers.deepl.com/docs/resources/usage-limits)、[DeepL API 定价](https://www.deepl.com/pro-api) | 商业 SaaS（闭源） | **500,000 字符/月**（已直读确认）；超额需付费 | Free 档可商用，但需标注"由 DeepL 提供翻译"；额度小 |
| **Google Cloud Translation** | [Cloud Translation 定价](https://cloud.google.com/translate/pricing) | 商业 SaaS（闭源） | **500,000 字符/月**免费（NMT） | 需 GCP 账号+计费卡；超量按字符计费 |
| **Azure Translator** | [Translator 定价](https://azure.microsoft.com/en-us/pricing/details/cognitive-services/translator/) | 商业 SaaS（闭源） | **F0 免费层 2,000,000 字符/月** | 免费层额度最大；需 Azure 账号；文档翻译按页计 |
| **百度翻译开放平台** | [api.fanyi.baidu.com](https://api.fanyi.baidu.com/access/0/1) | 商业 API（闭源） | 通用翻译**标准版免费**（低 QPS，约 1 QPS；需实名认证），**高级版付费** | 额度/价格不透明、以控制台为准；个人 vs 企业配额不同 |
| **有道智云** | [文本翻译价格](https://ai.youdao.com/DOCSIRMA/html/trans/price/wyfy/index.html) | 商业 API（闭源） | 有免费基础档（需实名，额度有限） | 额度以控制台为准；商用需签协议 |
| **MyMemory** | [MyMemory 用法限制](https://mymemory.translated.net/doc/usagelimits.php) | 免费翻译记忆 API | 匿名约 **5,000 字符/天**；注册（邮箱）后额度更高 | 基于翻译记忆，**整句质量一般**；需署名 "Powered by MyMemory" |

### 3.2 关键结论与细节

- **自建最"自由"的是 LibreTranslate**，代价是 **AGPL-3.0**：作为服务对外提供（网络服务）会触发 AGPL 的"网络 copyleft"，须开源你的服务端改动；且其底层 Argos 模型许可不透明。适合"内部工具"或"愿意开源服务端"的团队。[LibreTranslate LICENSE](https://github.com/LibreTranslate/LibreTranslate/blob/main/LICENSE)
- **免费额度排序（每月字符数）**：**Azure Translator F0（200 万）> DeepL Free（50 万）= Google Cloud Translation（50 万）> MyMemory（~15 万/月按 5000/天估算，质量一般）**。对"拍照学单词"这种**短文本/单词级**调用，50 万字符 ≈ 数万~数十万次单词翻译，免费层足够 MVP 验证。
- **商用注意**：DeepL Free 档要求保留"Powered by DeepL"署名；Azure/Google 免费层用于商用产品通常允许（需遵循各自服务条款与归属要求）；MyMemory 要求署名；百度/有道免费档存在**实名认证 + 额度不透明**问题，且若产品面向海外需确认合规与地区服务条款。

---

## 4. 发音 TTS

### 4.1 对比总表

| 方案 | 仓库 / 官网 | 许可证 | 模型大小 | 端侧可行 | 免费额度 | 商用注意点 |
| --- | --- | --- | --- | --- | --- | --- |
| **Piper** | [rhasspy/piper](https://github.com/rhasspy/piper) | **MIT**（GitHub API 确认） | 单声音几十 MB（VITS） | 是（C++，经 ONNX Runtime，含 Android/iOS） | 免费、离线无限 | 友好；语音质量好、实时（Pi 上 RTF<1） |
| **Sherpa-ONNX** | [k2-fsa/sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx) | **Apache-2.0**（LICENSE 直读确认） | 随模型（支持 Piper/VITS/Coqui 等） | 是（ONNX Runtime，移动端示例齐全） | 免费、离线无限 | 友好；同时含 STT/ASR，生态全 |
| **espeak-ng** | [espeak-ng/espeak-ng](https://github.com/espeak-ng/espeak-ng) | **GPL-3.0**（COPYING 直读确认） | 极小（~几 MB） | 是（C 库，全平台） | 免费、离线无限 | **GPL**：静态链接/分发需注意传染；音质机械、偏合成音 |
| **edge-tts** | [rany2/edge-tts](https://github.com/rany2/edge-tts) | **LGPLv3**（LICENSE 直读确认：仅 srt_composer.py 为 MIT，其余 LGPLv3） | 无本地模型（调微软 Edge 在线 TTS） | 否（需联网） | 免费但非官方 API | **❌ 调用微软 Edge 在线服务的非官方接口，商用有 ToS 风险** |
| **Azure Speech TTS** | [Speech Services 定价](https://azure.microsoft.com/en-us/pricing/details/cognitive-services/speech-services/) | 商业 SaaS | — | 否（云） | **F0 免费层 500,000 neural 字符/月** | 免费层可商用；超量按字符计费 |
| **Google Cloud TTS** | [Text-to-Speech 定价](https://cloud.google.com/text-to-speech/pricing) | 商业 SaaS | — | 否（云） | **免费：Standard 4,000,000 字符/月；WaveNet/Neural2 1,000,000 字符/月** | 需 GCP 计费卡；超量按字符计费 |

### 4.2 关键结论与细节

- **端侧首选 Piper（MIT）或 Sherpa-ONNX（Apache-2.0）**：两者都基于 ONNX Runtime、模型小（几十 MB）、离线无限次、移动端可用，且覆盖日/韩/西/中等多语言声音。**许可证零风险**，适合"拍照学单词"的单词/例句发音。[piper](https://github.com/rhasspy/piper)、[sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx)
- **espeak-ng** 体积最小但**音质机械**，且 **GPL-3.0** 对闭源 App 分发有传染考量；除非只求"最省资源+可接受合成音"，否则不首选。
- **edge-tts 的商用警示**：库本身 LGPLv3，但它**复用微软 Edge 浏览器的在线 TTS 端点**，非微软公开授权的 API；用于商用产品有被微软按服务条款封禁/追责的风险，**不建议作为正式方案**。[edge-tts LICENSE](https://github.com/rany2/edge-tts/blob/master/LICENSE)
- **云 TTS 免费额度**：**Google 免费额度更慷慨**（Standard 400 万字符/月 > WaveNet 100 万 > Azure 50 万 neural），但都需计费账号；对"发音"这种短文本场景，免费层够 MVP，**但更推荐端侧 Piper/Sherpa 做到完全离线、零成本、零依赖**。

---

## 5. 端到端开源参考项目

### 5.1 检索结论

GitHub 上**没有高 star 的成熟"拍照识物学单词"完整开源项目**；命中的均为低 star 原型/课程作品，技术栈可供拼装参考（截至 2026-08-24，star/许可证经 GitHub API 直读）：

| 项目 | 技术栈 | 许可证 | Star | 说明 | 链接 |
| --- | --- | --- | --- | --- | --- |
| **spockma66/WordSnap** | —（学英语 App） | **Apache-2.0** | 4 | "Learn English in a fun way"（snap 学词） | [GitHub](https://github.com/spockma66/WordSnap) |
| **SkyNotSilent/FeltWords** | AI 拍照词汇 + 故事书 | 无许可证 | 2 | 儿童拍照学词汇 + 毡布故事书 App | [GitHub](https://github.com/SkyNotSilent/FeltWords) |
| **xiaonizhou-crypto/aesthetic-vocab** | Gemini AI | 无许可证 | 1 | 看图学英文，照片转词汇课 | [GitHub](https://github.com/xiaonizhou-crypto/aesthetic-vocab) |
| **Pablo784/lexilens-app** | 相机 + 词典 | 无许可证 | 1 | "Point, shoot, and define" 视觉词典 | [GitHub](https://github.com/Pablo784/lexilens-app) |
| **sophie-boak/Japanese-Diary-Assistant** | 拍照 + OCR 提取 | **MIT** | 1 | 拍日语文字提取词汇 | [GitHub](https://github.com/sophie-boak/Japanese-Diary-Assistant) |
| **porridgebrother/open-dex** | 相机 + Claude | 无许可证 | 0 | 儿童语言学习相机（拍照让 Claude 教） | [GitHub](https://github.com/porridgebrother/open-dex) |
| **Chadrick-Liang/Glotto** | Android/Java | 无许可证 | 0 | 识别真实物体学语言 | [GitHub](https://github.com/Chadrick-Liang/Glotto) |
| **valentinho13/catch_lingo** | Flutter | 无许可证 | 0 | 相机把现实物体变成词汇 | [GitHub](https://github.com/valentinho13/catch_lingo) |
| **linhle15-ll/LinguaLens** | Android/Kotlin | 无许可证 | 0 | 相机当词汇老师 | [GitHub](https://github.com/linhle15-ll/LinguaLens) |
| **allencharly04/language-learning-agent** | YOLO 相机 + SRS 闪卡 | 无许可证 | 0 | YOLO 相机识物 + 间隔重复复习 | [GitHub](https://github.com/allencharly04/language-learning-agent) |

> 补充（开放词汇检测底座，用于"识物"而非翻译）：[AILab-CVC/YOLO-World](https://github.com/AILab-CVC/YOLO-World)（GPL-3.0，star 6529）、[om-ai-lab/OmDet](https://github.com/om-ai-lab/OmDet)（Apache-2.0，star 1393）——注意 YOLO-World 为 GPL/AGPL 系，商用需审查，详见 [01-detection-segmentation.md](./01-detection-segmentation.md)。

### 5.2 关键结论

- **参考价值有限**：以上项目多为"拍照 → LLM/云端 API → 显示单词"的薄封装，多数**无许可证**（默认保留所有权利，不能直接复用），真正有工程参考意义的是**技术选型思路**：相机 + 检测/抠图（见 01 号文档）+ **词典/NMT 命名（本报告）+ 本地 TTS（本报告）** 拼装。
- **结论**：没有可直接 fork 的完整开源产品；现实路线仍是**自选开源组件拼装**，本仓库 01/02/03 号文档即是组件清单。

---

## 6. MVP 推荐与取舍

### 6.1 三种路线的取舍对比

| 维度 | ① 词典/命名优先（ConceptNet + ECDICT + OMW/Wiktionary） | ② 端侧 MT（Opus-MT + CTranslate2） | ③ 云端 MT（Azure/DeepL/Google 免费层） |
| --- | --- | --- | --- |
| 适用输入 | **名词/短语**（`cat`、`banana`）——正是识物输出 | 整句 / 短语翻译 | 整句 / 长文本翻译 |
| 离线 | ✅ 完全离线 | ✅ 完全离线 | ❌ 需联网 |
| 延迟 | 毫秒级（查表） | 手机 CPU 几十~几百 ms | 网络 RTT（百 ms 级） |
| 成本 | 0（一次性打包数据） | 0（模型打包进 App） | 免费层内 0；超量付费 |
| 体积 | ~几十 MB（按需裁剪） | 单语言对 int8 ~80 MB，多语言 ×N | 0 |
| 名词质量 | ✅ 最干净（词典标准译名） | 中（MT 有同义词/用词漂移） | 中~高（DeepL/Google 质量高） |
| 许可证风险 | **CC BY-SA（share-alike）** | **Opus-MT CC-BY-4.0（署名即可）**；NLLB 禁商用、M2M100 MIT | 商业条款/署名要求 |
| 推荐场景 | **MVP 首选** | 需离线整句翻译时叠加 | 需高质量整句且可联网时叠加 |

### 6.2 推荐组合（拍照学单词 App）

1. **命名/多语言名词（核心）**：**ConceptNet（多语言名词/翻译关系）+ ECDICT（中文释义/音标）+ 可选 OMW/Wiktionary 兜底**，打包成 App 内置 SQLite，**离线、毫秒级、零成本**。注意数据产物按 CC BY-SA 署名共享（内置只读使用风险低）。
2. **整句翻译（可选增强）**：先用**云端免费层 Azure Translator F0（200 万字符/月）**或 DeepL Free（50 万）验证；若要做**离线**，选 **Opus-MT（CC-BY-4.0）+ CTranslate2 int8**，**避开 NLLB（CC-BY-NC）**。
3. **发音**：**端侧 Piper（MIT）或 Sherpa-ONNX（Apache-2.0）**，覆盖日/韩/西/中/英；完全离线、无额度限制。云 TTS（Azure F0 50 万 / Google 100 万+）仅作兜底。
4. **避免的雷**：**NLLB-200 权重（CC-BY-NC 禁商用）**、**Argos 模型包（许可未逐模型列明）**、**edge-tts（微软 ToS 风险）**、**LibreTranslate/Free Dictionary 的 AGPL/GPL 传染（若改造成 SaaS 分发）**、**Ultralytics YOLO AGPL（见 01 号文档）**。

### 6.3 许可证风险点速查

| 资源 | 许可证 | 能否商用 | 关键义务/风险 |
| --- | --- | --- | --- |
| NLLB-200 / distilled-600M | **CC-BY-NC-4.0** | ❌ 否（需 Meta 授权） | 权重禁商用 |
| Wiktionary / ConceptNet 数据 | **CC BY-SA** | ✅（需共享） | 衍生库须同许可 |
| Opus-MT（Helsinki-NLP） | **CC-BY-4.0** | ✅ | 需署名 |
| M2M100 | **MIT** | ✅ | 无 |
| Argos 模型包 | 未逐模型列明 | ⚠️ 不确定 | 许可不透明 |
| LibreTranslate | AGPL-3.0 | ✅（SaaS 需开源） | 网络 copyleft |
| Free Dictionary API | GPL-3.0 / CC BY-SA | ✅（需开源/共享） | copyleft + 数据共享 |
| edge-tts | LGPLv3 + 微软 ToS | ⚠️ 有风险 | 非官方端点 |
| Piper / Sherpa-ONNX | MIT / Apache-2.0 | ✅ | 无 |
| espeak-ng | GPL-3.0 | ✅（需开源） | 传染 |
| ECDICT / CTranslate2 / Marian | MIT | ✅ | 无 |

---

## 7. 主要引用来源汇总

**词典/命名**
- [WordNet 许可与商用说明（Princeton）](https://wordnet.princeton.edu/license-and-commercial-use)
- [nltk/nltk（Apache-2.0）](https://github.com/nltk/nltk)
- [skywind3000/ECDICT（MIT）](https://github.com/skywind3000/ECDICT)
- [meetDeveloper/freeDictionaryAPI（GPL-3.0）](https://github.com/meetDeveloper/freeDictionaryAPI) · [dictionaryapi.dev](https://dictionaryapi.dev)
- [Wiktionary](https://www.wiktionary.org) · [kaikki.org 抽取](https://kaikki.org)
- [commonsense/conceptnet5（代码 Apache-2.0 / 数据 CC BY-SA 4.0）](https://github.com/commonsense/conceptnet5) · [ConceptNet API wiki](https://github.com/commonsense/conceptnet5/wiki/API)

**端侧 NMT**
- [argosopentech/argos-translate（MIT）](https://github.com/argosopentech/argos-translate) · [模型许可证 issue #76](https://github.com/argosopentech/argos-translate/issues/76)
- [Helsinki-NLP/Opus-MT](https://github.com/Helsinki-NLP/Opus-MT) · [opus-mt-en-ja 模型卡](https://huggingface.co/Helsinki-NLP/opus-mt-en-ja)
- [facebookresearch/fairseq（MIT）](https://github.com/facebookresearch/fairseq) · [NLLB 许可澄清 issue #5647](https://github.com/facebookresearch/fairseq/issues/5647) · [facebook/nllb-200-distilled-600M](https://huggingface.co/facebook/nllb-200-distilled-600M)
- [facebook/m2m100_418M](https://huggingface.co/facebook/m2m100_418M)
- [marian-nmt/marian-dev（MIT）](https://github.com/marian-nmt/marian-dev)
- [OpenNMT/CTranslate2（MIT）](https://github.com/OpenNMT/CTranslate2)

**云端翻译**
- [LibreTranslate/LibreTranslate（AGPL-3.0）](https://github.com/LibreTranslate/LibreTranslate)
- [DeepL API Usage and limits](https://developers.deepl.com/docs/resources/usage-limits) · [DeepL API 定价](https://www.deepl.com/pro-api)
- [Google Cloud Translation 定价](https://cloud.google.com/translate/pricing)
- [Azure Translator 定价](https://azure.microsoft.com/en-us/pricing/details/cognitive-services/translator/)
- [百度翻译开放平台](https://api.fanyi.baidu.com/access/0/1) · [有道智云文本翻译价格](https://ai.youdao.com/DOCSIRMA/html/trans/price/wyfy/index.html)
- [MyMemory 用法限制](https://mymemory.translated.net/doc/usagelimits.php)

**TTS**
- [rhasspy/piper（MIT）](https://github.com/rhasspy/piper)
- [k2-fsa/sherpa-onnx（Apache-2.0）](https://github.com/k2-fsa/sherpa-onnx)
- [espeak-ng/espeak-ng（GPL-3.0）](https://github.com/espeak-ng/espeak-ng)
- [rany2/edge-tts（LGPLv3）](https://github.com/rany2/edge-tts)
- [Azure Speech Services 定价](https://azure.microsoft.com/en-us/pricing/details/cognitive-services/speech-services/)
- [Google Cloud Text-to-Speech 定价](https://cloud.google.com/text-to-speech/pricing)

---

## 附注（不确定项 / 限制）

- **Hugging Face 站点调研日不可达**：模型卡许可证（Opus-MT `cc-by-4.0`、NLLB `cc-by-nc-4.0`、M2M100 `mit`）以检索到的模型卡原文/镜像 + 官方仓库 issue 交叉验证；如需要可后续用 HF API 复核每个具体语言对的 `cardData.license` 字段。
- **百度/有道免费额度**：以控制台实时显示为准，官方公开页对"免费字符数"披露不透明，本报告仅标注"有免费档 + 低 QPS + 需实名"。
- **MyMemory 额度**：匿名 ~5000 字符/天为社区通行值；官方 usagelimits 页在调研日未能完整抓取，注册 key 后额度更高，以官方页为准。
- **Argos 模型许可**：官方未逐模型列明许可证，属"待澄清"状态，商用前建议自行向 Argos 团队书面确认。
- GitHub star 数与许可证为调研日（2026-08-24）经 GitHub REST API 实时读取，会随版本演进变化。
