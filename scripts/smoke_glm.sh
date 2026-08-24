#!/usr/bin/env bash
# GLM API 真实联调 + 多物体识别准确率 POC
# 用法: bash scripts/smoke_glm.sh [model]
set -euo pipefail

if [ -z "${ZHIPU_API_KEY:-}" ] && [ -f "$HOME/.zshrc" ]; then
  eval "$(grep '^export ZHIPU_API_KEY=' "$HOME/.zshrc" 2>/dev/null | head -1)"
fi
[ -n "${ZHIPU_API_KEY:-}" ] || { echo "ERROR: ZHIPU_API_KEY 不可用"; exit 1; }
echo "key 已加载：${#ZHIPU_API_KEY} 字符，前缀 ${ZHIPU_API_KEY:0:3}***"

MODEL="${1:-glm-4v-flash}"
echo "模型: $MODEL"

PROMPT='你是儿童语言学习 App 的识物引擎。用户拍了一张照片，照片里通常有一个主体物体。
任务：
1. 识别照片里的主体物体，给出最准确的英文单词（名词，用日常说法，如 "coffee mug" 而不是 "cup"）。
2. 输出音标（美式 IPA）。
3. 翻译成目标语言：中文、日语、韩语、西班牙语。
4. 给一句英文例句（8 词以内、适合儿童）及其中文翻译。
5. 如果无法确定物体，confidence 给 0，english 留空。
只输出 JSON，不要输出其他内容。格式示例：
{"english":"coffee mug","phonetic":"/ˈkɔːfi mʌɡ/","translations":{"zh":"咖啡杯","ja":"マグカップ","ko":"머그컵","es":"taza de café"},"example":{"en":"I drink milk from my mug.","zh":"我用我的杯子喝牛奶。"},"confidence":0.97}'

# 测试用例：名称 + Unsplash 图 URL
CASES=(
"banana|https://images.unsplash.com/photo-1571771894821-ce9b6c11b08e?w=512&fm=jpg&q=80"
"apple|https://images.unsplash.com/photo-1560806887-1e4cd0b6cbd6?w=512&fm=jpg&q=80"
"cat|https://images.unsplash.com/photo-1514888286974-6c03e2ca1dba?w=512&fm=jpg&q=80"
)

for c in "${CASES[@]}"; do
  NAME="${c%%|*}"; URL="${c#*|}"
  echo ""
  echo "================ $NAME ================"
  curl -sL --max-time 60 -o /tmp/smoke_img_$NAME.jpg "$URL"
  if ! file /tmp/smoke_img_$NAME.jpg | grep -qiE 'jpeg|png|image'; then
    echo "下载的不是图片，跳过（$(file -b /tmp/smoke_img_$NAME.jpg | head -c 60)）"; continue
  fi
  echo "图片 $(stat -f%z /tmp/smoke_img_$NAME.jpg) bytes, $(file -b /tmp/smoke_img_$NAME.jpg | cut -d, -f1)"

  python3 - "$NAME" "$PROMPT" > /tmp/smoke_req_$NAME.json <<'EOF'
import base64, json, sys
img = open(f'/tmp/smoke_img_{sys.argv[1]}.jpg','rb').read()
b64 = base64.b64encode(img).decode()
req = {
  "model": "glm-4v-flash",
  "temperature": 0.2,
  "messages": [{"role": "user", "content": [
      {"type": "image_url", "image_url": {"url": "data:image/jpeg;base64," + b64}},
      {"type": "text", "text": sys.argv[2]}
  ]}]
}
json.dump(req, open(f'/tmp/smoke_req_{sys.argv[1]}.json','w'), ensure_ascii=False)
EOF

  curl -sS --max-time 120 -X POST "https://open.bigmodel.cn/api/paas/v4/chat/completions" \
    -H "Authorization: Bearer $ZHIPU_API_KEY" -H "Content-Type: application/json" \
    --data-binary @/tmp/smoke_req_$NAME.json -o /tmp/smoke_resp_$NAME.json -w "HTTP %{http_code}，耗时 %{time_total}s\n"

  python3 - "$NAME" <<'EOF'
import json, re, sys
name = sys.argv[1]
d = json.load(open(f'/tmp/smoke_resp_{name}.json'))
if 'choices' not in d:
    print("API 错误:", json.dumps(d.get('error', d), ensure_ascii=False)[:400])
    sys.exit(0)
content = d['choices'][0]['message']['content']
usage = d.get('usage', {})
print("usage:", usage)
m = re.search(r'\{.*\}', content.strip(), re.S)
if m:
    try:
        p = json.loads(m.group(0))
        print("english =", p.get('english'), "| confidence =", p.get('confidence'))
        print("zh =", p.get('translations', {}).get('zh'), "| ja =", p.get('translations', {}).get('ja'),
              "| ko =", p.get('translations', {}).get('ko'), "| es =", p.get('translations', {}).get('es'))
        print("phonetic =", p.get('phonetic'))
        print("example =", p.get('example'))
    except Exception as e:
        print("JSON 解析失败:", e)
        print("原始输出:", content[:300])
else:
    print("未找到 JSON 对象，原始输出:", content[:300])
EOF
done
