#!/bin/bash

# 定义要处理的域名数组
domains=("cache.ott.ystenlive.itv.cmvideo.cn" "cache.ott.bestlive.itv.cmvideo.cn" "cache.ott.wasulive.itv.cmvideo.cn" "cache.ott.fifalive.itv.cmvideo.cn" "cache.ott.hnbblive.itv.cmvideo.cn")

# 初始化hosts文件内容
hosts_file_content=""

# 遍历每个域名
for domain in "${domains[@]}"; do
    # 请求网页内容
    response=$(curl -s "https://site.ip138.com/${domain}/")

    # 提取IP地址并过滤
    ips=$(echo "$response" | grep -oP '(?<=<a href="/)[^/]*(?=/" target="_blank">)' | grep -v "^1\.1\.")

    # 将每个IP地址与当前域名组合并添加到hosts文件内容中
    for ip in $ips; do
        hosts_file_content+="$ip $domain\n"
    done
done

# 输出hosts文件内容
echo -e "$hosts_file_content" > hosts

echo "Hosts file generated successfully:"
cat hosts
