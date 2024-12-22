#!/bin/bash

# 定义域名数组
domains=(
    "cache.ott.hnbblive.itv.cmvideo.cn"
    "cache.ott.ystenlive.itv.cmvideo.cn"
    "cache.ott.bestlive.itv.cmvideo.cn"
    "cache.ott.wasulive.itv.cmvideo.cn"
    "cache.ott.fifalive.itv.cmvideo.cn"
)

# 遍历每个域名
for domain in "${domains[@]}"; do
    # 发起 GET 请求并获取响应
    response=$(curl -s "https://site.ip138.com/domain/read.do?domain=$domain")

    # 提取第一个非以 1.1. 开头的 IP 地址
    ip=$(echo "$response" | jq -r '.data[] | select(.ip | startswith("1.1.") | not) | .ip' | head -n 1)

    # 生成 hosts 格式内容并输出
    if [[ -n "$ip" ]]; then
        echo "$ip $domain"
    else
        echo "No valid IP found for $domain"
    fi
done
