#!/bin/bash

domains=(
  "cache.ott.ystenlive.itv.cmvideo.cn"
  "cache.ott.bestlive.itv.cmvideo.cn"
  "cache.ott.wasulive.itv.cmvideo.cn"
  "cache.ott.fifalive.itv.cmvideo.cn"
  "cache.ott.hnbblive.itv.cmvideo.cn"
)

# 定义测速函数
speed_test() {
  local ip=$1
  local result
  result=$(speedtest-cli --server $server_id --json | jq -r '.ping')
  if [ -z "$result" ]; then
    result=1000000  # 设置默认较高的时间
  fi
  echo "$result"
}

# 创建hosts文件
output_file="itvhosts/itvhosts"
echo "#【openwrt】itv DNS Hosts file generated" > ${output_file}

# 查找中国联通的服务器
# server_id=$(speedtest-cli --list | grep -i "China Unicom" | head -n 1 | awk '{print $1}')
# 查找中国联通的服务器 
server_id=$(speedtest -L | grep -i "China Unicom" | head -n 1 | awk '{print $1}')
echo "$(speedtest -L)"

# 如果未找到中国联通服务器，则退出
if [ -z "$server_id" ]; then
    echo "No China Unicom server found!"
    exit 1
fi

for domain in "${domains[@]}"; do
  echo "----------------------"
  echo "⭐⭐⭐⭐ Processing $domain..."
  
  # 获取 IP 地址
  response=$(curl -s "https://site.ip138.com/domain/read.do?domain=${domain}" -H "User-Agent:Mozilla/5.0")
  if [ $? -ne 0 ] || [ -z "$response" ];then
    echo "Failed to fetch IPs for $domain or response is empty"
    continue
  fi

 ips=$(echo "$response" | grep -o '"ip":"[^"]*"' | sed 's/"ip":"\([^"]*\)"/\1/' | grep -v '1.1.')

  if [ -z "$ips" ]; then
    echo "No IPs found for $domain"
    continue
  fi

  # 使用并行处理
  temp_file=$(mktemp)
  echo "------- IP testing -------"
  for ip in $ips; do
    {
      time=$(speed_test "$ip")
      echo "$ip $time" >> "$temp_file"
      printf "%-16s %s ms\n" "$ip" "$time"
    } &
  done
  wait  # 等待所有后台任务完成

  # 找出最快的 IP
  fastest_ip=$(sort -k2 -n $temp_file | head -n 1 | awk '{print $1}')
  fastest_time=$(sort -k2 -n $temp_file | head -n 1 | awk '{print $2}')
  rm -f "$temp_file"

  echo "------- Fastest IP -------"
  if [[ -n $fastest_ip ]]; then
    echo "$fastest_ip $domain" >> ${output_file}
    echo "# ${domain} = ${fastest_ip}" >> ${output_file}
    printf "Fastest IP for %s is %s with time %s ms\n\n" "$domain" "$fastest_ip" "$fastest_time"
  else
    echo "No suitable IP found for $domain"
  fi
done

echo "Hostsitv file generated successfully!"

# 调整格式，以便配置代理软件的hosts使用
temp_file=$(mktemp)

# 分离注释行和非注释行，并合并到临时文件
grep "^#" ${output_file} > $temp_file 2>/dev/null || :
grep -v "^#" ${output_file} >> $temp_file 2>/dev/null || :

# 添加时间戳
echo "# Generated Time: $(date)" > ${output_file}

# 将临时文件内容写回原文件
cat $temp_file >> ${output_file}

# 删除临时文件
rm $temp_file

cat ${output_file}

# Bark 通知
# URL 编码函数
urlencode() {
  # urlencode <string>
  old_lang=$LANG
  LANG=C
  old_lc_collate=$LC_COLLATE
  LC_COLLATE=C

  local length="${#1}"
  for ((i = 0; i < length; i++)); do
    local c="${1:i:1}"
    case $c in
    [a-zA-Z0-9.~_-]) printf "$c" ;;
    *) printf '%%%02X' "'$c" ;;
    esac
  done

  LANG=$old_lang
  LC_COLLATE=$old_lc_collate
}

msg_urlencode=$(urlencode "$(cat ${output_file})")
curl -s "https://api.day.app/X7a24UtJyBYFHt5Fma7jpP/github_actions/${msg_urlencode}?isArchive=1"

# 刷新dns,配置openwrt时使用
# /etc/init.d/dnsmasq restart
