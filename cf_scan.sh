#!/bin/bash
set -euo pipefail

OUTPUT="/root/cf_as58807_results.txt"
TARGET_ASN="AS58807"

PREFIXES="
103.21.244.0
103.22.200.0
103.31.4.0
104.16.0.0
104.24.0.0
108.162.192.0
131.0.72.0
141.101.64.0
162.158.0.0
172.64.0.0
173.245.48.0
188.114.96.0
190.93.240.0
197.234.240.0
"

echo "初始化结果文件..."
echo "IP,Latency(ms)" > "$OUTPUT"

total=3556
count=0

echo "🚀 开始检测 $total 个 IP，寻找包含 $TARGET_ASN 的路由..."

# 使用 while read 遍历前缀（避免数组兼容性问题）
echo "$PREFIXES" | while IFS= read -r prefix; do
  [ -z "$prefix" ] && continue
  base="${prefix%.*}"
  i=1
  while [ $i -le 254 ]; do
    ip="$base.$i"
    count=$((count + 1))

    if [ $((count % 100)) -eq 0 ]; then
      echo "[$count/$total] 当前: $ip"
    fi

    output=$(timeout 8 nexttrace -q --tcp -g "$ip" 2>/dev/null) || {
      i=$((i + 1))
      continue
    }

    # 检查是否包含目标 ASN（使用 case）
    case "$output" in
      *"$TARGET_ASN"*)
        # 提取延迟：查找 "数字.数字 ms" 模式
        # 使用 sed 提取最后一跳延迟（假设格式为 "... 28.45 ms")
        latency=$(echo "$output" | sed -n 's/.*\([0-9][0-9]*\.[0-9][0-9]*\) ms.*/\1/p' | tail -1)
        if [ -n "$latency" ]; then
          echo "$ip,$latency" >> "$OUTPUT"
          echo "✅ $ip ($latency ms)"
        fi
        ;;
    esac

    sleep 0.1
    i=$((i + 1))
  done
done

echo ""
echo "🎉 检测完成！"
echo "结果保存至: $OUTPUT"
valid_count=$(($(wc -l < "$OUTPUT") - 1))
echo "有效 IP 数: $valid_count"
head -n 6 "$OUTPUT"
