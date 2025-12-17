#!/bin/bash
# set -e # 遇到错误时立即退出
# set -x # 调试模式，打印执行的命令

# --- 全局配置 ---
# city_choice=(0) # 执行全部
city_choice=(2 32) # 指定多个选项时使用

# 定义城市选项
declare -A cities
cities=(
    [1]="AnHui_telecom_191 rtp/238.1.78.166:7200 安徽电信 'udpxy && country=\"CN\" && region=\"Anhui\" && org=\"Chinanet\" && protocol=\"http\"'"
    [2]="BeiJing_unicom_145 rtp/239.3.1.129:8008 北京联通 'udpxy && country=\"CN\" && region=\"Beijing\" && org=\"China Unicom Beijing Province Network\" && protocol=\"http\"'"
    [3]="ChongQing_telecom_161 rtp/235.254.196.249:1268 重庆电信 'udpxy && country=\"CN\" && region=\"Chongqing\" && org=\"Chinanet\" && protocol=\"http\"'"
    [4]="ChongQing_unicom_77 udp/225.0.4.188:7980 重庆联通 'udpxy && country=\"CN\" && region=\"Chongqing\" && org=\"CHINA UNICOM China169 Backbone\" && protocol=\"http\"'"
    [5]="FuJian_telecom_114 rtp/239.61.3.4:9542 福建电信 'udpxy && country=\"CN\" && region=\"Fujian\" && org=\"Chinanet\" && protocol=\"http\"'"
    [6]="GanSu_telecom_105 udp/239.255.30.250:8231 甘肃电信 'udpxy && country=\"CN\" && region=\"Gansu\" && org=\"Chinanet\" && protocol=\"http\"'"
    [7]="GuangDong_mobile_332 udp/239.77.1.19:5146 广东移动 'udpxy && country=\"CN\" && region=\"Guangdong\" && org=\"Chinanet\" && protocol=\"http\"'"
    [8]="GuangDong_telecom_332 udp/239.77.1.19:5146 广东电信 'udpxy && country=\"CN\" && region=\"Guangdong\" && org=\"Chinanet\" && protocol=\"http\"'"
    [9]="GuangDong_unicom_91 hls/80/index.m3u8 广东联通 'udpxy && country=\"CN\" && region=\"Guangdong\" && org=\"CHINA UNICOM China169 Backbone\" && protocol=\"http\"'"
    [10]="GuangXi_telecom_163 udp/239.81.0.107:4056 广西电信 'udpxy && country=\"CN\" && region=\"Guangxi\" && org=\"Chinanet\" && protocol=\"http\"'"
    [11]="HaiNan_telecom_217 rtp/239.253.64.14:5140 海南电信 'udpxy && country=\"CN\" && region=\"Hainan\" && org=\"Chinanet\" && protocol=\"http\"'"
    [12]="HeBei_telecom_310 rtp/239.254.200.45:8008 河北电信 'udpxy && country=\"CN\" && region=\"Hebei\" && org=\"Chinanet\" && protocol=\"http\"'"
    [13]="HeBei_unicom_313 rtp/239.253.92.154:6011 河北联通 'udpxy && country=\"CN\" && region=\"Hebei\" && org=\"CHINA UNICOM China169 Backbone\" && protocol=\"http\"'"
    [14]="HeiLongJiang_178 udp/229.58.190.14:5000 黑龙江电信 'udpxy && country=\"CN\" && region=\"HeiLongJiang\" && org=\"Chinanet\" && protocol=\"http\"'"
    [15]="HeNan_mobile_172 rtp/225.1.4.98:1127 河南移动 'udpxy && country=\"CN\" && region=\"Henan\" && org=\"Chinanet\" && protocol=\"http\"'"
    [16]="HeNan_mobile_327 rtp/239.16.20.21:10210 河南移动 'udpxy && country=\"CN\" && region=\"Henan\" && org=\"Chinanet\" && protocol=\"http\"'"
    [17]="HeNan_telecom_327 rtp/239.16.20.21:10210 河南电信 'udpxy && country=\"CN\" && region=\"Henan\" && org=\"Chinanet\" && protocol=\"http\"'"
    [18]="HeNan_unicom_172 rtp/225.1.4.98:1127 河南联通 'udpxy && country=\"CN\" && region=\"Henan\" && org=\"CHINA UNICOM China169 Backbone\" && protocol=\"http\"'"
    [19]="HuBei_telecom_90 rtp/239.69.1.40:9880 湖北电信 'udpxy && country=\"CN\" && region=\"Hubei\" && org=\"Chinanet\" && protocol=\"http\"'"
    [20]="HuNan_telecom_282 udp/239.76.245.115:1234 湖南电信 'udpxy && country=\"CN\" && region=\"Hunan\" && org=\"Chinanet\" && protocol=\"http\"'"
    [21]="JiangSu_telecom_276 rtp/239.49.8.107:8000 江苏电信 'udpxy && country=\"CN\" && region=\"Jiangsu\" && org=\"Chinanet\" && protocol=\"http\"'"
    [22]="JiangXi_telecom_105 udp/239.252.220.63:5140 江西电信 'udpxy && country=\"CN\" && region=\"Jiangxi\" && org=\"Chinanet\" && protocol=\"http\"'"
    [23]="JiLin_50 hls/1/index.m3u8 吉林电信 'udpxy && country=\"CN\" && region=\"Jilin\" && org=\"Chinanet\" && protocol=\"http\"'"
    [24]="LiaoNing_unicom_133 rtp/232.0.0.126:1234 辽宁联通 'udpxy && country=\"CN\" && region=\"Liaoning\" && org=\"CHINA UNICOM China169 Backbone\" && protocol=\"http\"'"
    [25]="NeiMengGu_telecom_219 udp/239.29.0.2:5000 内蒙古电信 'udpxy && country=\"CN\" && region=\"NeiMengGu\" && org=\"Chinanet\" && protocol=\"http\"'"
    [26]="QingHai_unicom_221 udp/239.120.1.64:8332 青海联通 'udpxy && country=\"CN\" && region=\"Qinghai\" && org=\"CHINA UNICOM China169 Backbone\" && protocol=\"http\"'"
    [27]="ShanDong_unicom_98 udp/239.253.254.77:8000 山东联通 'udpxy && country=\"CN\" && region=\"Shandong\" && org=\"CHINA UNICOM China169 Backbone\" && protocol=\"http\"'"
    [28]="ShangHai_telecom_103 udp/239.45.3.209:5140 上海电信 'udpxy && country=\"CN\" && region=\"Shanghai\" && org=\"Chinanet\" && protocol=\"http\"'"
    [29]="ShaanXi_telecom_123 rtp/239.112.205.59:5140 陕西电信 'udpxy && country=\"CN\" && region=\"Shaanxi\" && org=\"Chinanet\" && protocol=\"http\"'"
    [30]="ShanXi_telecom_117 udp/239.1.1.7:8007 山西电信 'udpxy && country=\"CN\" && region=\"Shanxi\" && org=\"Chinanet\" && protocol=\"http\"'"
    [31]="ShanXi_unicom_184 rtp/226.0.2.235:9792 山西联通 'udpxy && country=\"CN\" && region=\"Shanxi\" && org=\"CHINA UNICOM China169 Backbone\" && protocol=\"http\"'"
    [32]="SiChuan_telecom_333 udp/239.93.0.169:5140 四川电信 'udpxy && country=\"CN\" && region=\"Sichuan\" && org=\"Chinanet\" && protocol=\"http\"'"
    [33]="SiChuan_unicom_334 udp/239.93.0.169:5140 四川联通 'udpxy && country=\"CN\" && region=\"Sichuan\" && org=\"CHINA UNICOM China169 Backbone\" && protocol=\"http\"'"
    [34]="TianJin_unicom_160 udp/225.1.1.111:5002 天津联通 'udpxy && country=\"CN\" && region=\"Tianjin\" && org=\"CHINA UNICOM China169 Backbone\" && protocol=\"http\"'"
    [35]="XinJiang_telecom_195 udp/238.125.3.12:5140 新疆电信 'udpxy && country=\"CN\" && region=\"Xinjiang\" && org=\"Chinanet\" && protocol=\"http\"'"
    [36]="YunNan_telecom_175 udp/239.200.200.178:8884 云南电信 'udpxy && country=\"CN\" && region=\"Yunnan\" && org=\"Chinanet\" && protocol=\"http\"'"
    [37]="ZheJiang_telecom_320 udp/233.50.201.100:5140 浙江电信 'udpxy && country=\"CN\" && region=\"Zhejiang\" && org=\"Chinanet\" && protocol=\"http\"'"
)

# --- 文件和目录定义 ---
IP_DIR="./ip"
FOFA_SEARCH_RESULT_HTML="fofa_search_result.html"
IP_FILE_SUFFIX="_ip.txt"
VALID_IP_FILE_SUFFIX="_validIP.txt"
SPEED_TEST_LOG_SUFFIX="_speedtest.log"
RESULT_IP_FILE_SUFFIX="_result.txt"
DOMESTIC_CACHES_FILE="domestic_caches.txt"
MSG_FILE="msg.txt"
FAILURE_LOG_FILE="failure_details.txt"

FOFA_COOKIE="__fcd=6Z3BELQRUADDJAY29931B39C2B657E87; _ga=GA1.1.7159716.1760750130; befor_router=; isRedirectLang=1; is_mobile=pc; Hm_lvt_4a3f4dd5efb420651f5c2d19cd4b1e6b=1760750130,1760924474; HMACCOUNT=5FC111873192356C; baseShowChange=false; viewOneHundredData=false; fofa_token=eyJhbGciOiJIUzUxMiIsImtpZCI6Ik5XWTVZakF4TVRkalltSTJNRFZsWXpRM05EWXdaakF3TURVMlkyWTNZemd3TUdRd1pUTmpZUT09IiwidHlwIjoiSldUIn0.eyJpZCI6NDUxNTA2LCJtaWQiOjEwMDI1OTg2OSwidXNlcm5hbWUiOiJ6ZXBoeXJ1czB4MDAiLCJwYXJlbnRfaWQiOjAsImV4cCI6MTc2MTUyOTQ0OH0.f5xUeDaflzdXcxNgGxC10EFnIIpQTM27YIduoorrqTi60nhU99tNINo87leNR576-O36Ye1wMpVfb_W8EajG-A; user=%7B%22id%22%3A451506%2C%22mid%22%3A100259869%2C%22is_admin%22%3Afalse%2C%22username%22%3A%22zephyrus0x00%22%2C%22nickname%22%3A%22zephyrus0x00%22%2C%22email%22%3A%22wang_zi_mo%40163.com%22%2C%22avatar_medium%22%3A%22https%3A%2F%2Fnosec.org%2Fmissing.jpg%22%2C%22avatar_thumb%22%3A%22https%3A%2F%2Fnosec.org%2Fmissing.jpg%22%2C%22key%22%3A%221dc3b06b502f8413af23b595d8b03595%22%2C%22category%22%3A%22user%22%2C%22rank_avatar%22%3A%22%22%2C%22rank_level%22%3A0%2C%22rank_name%22%3A%22Registered%20User%22%2C%22company_name%22%3A%22zephyrus0x00%22%2C%22coins%22%3A0%2C%22can_pay_coins%22%3A0%2C%22fofa_point%22%3A0%2C%22credits%22%3A1%2C%22expiration%22%3A%22-%22%2C%22login_at%22%3A0%2C%22data_limit%22%3A%7B%22web_query%22%3A300%2C%22web_data%22%3A3000%2C%22api_query%22%3A0%2C%22api_data%22%3A0%2C%22data%22%3A-1%2C%22query%22%3A-1%7D%2C%22expiration_notice%22%3Afalse%2C%22remain_giveaway%22%3A1000%2C%22fpoint_upgrade%22%3Afalse%2C%22account_status%22%3A%22%22%2C%22parents_id%22%3A0%2C%22parents_email%22%3A%22%22%2C%22parents_fpoint%22%3A0%2C%22created_at%22%3A%222024-03-11%2000%3A00%3A00%22%7D; is_flag_login=1; Hm_lpvt_4a3f4dd5efb420651f5c2d19cd4b1e6b=1760924664; _ga_CX7MDY134G=GS2.1.s1760924474$o2$g1$t1760924663$j19$l0$h0"

# --- 初始化全局状态变量 ---
failed_cities=()
updated_cities=()
declare -A failure_reasons  # 记录每个城市失败的具体原因

# --- 辅助函数 ---

# 函数：记录失败原因
log_failure() {
    local city=$1
    local reason=$2
    local step=$3
    
    failure_reasons["$city"]="$step: $reason"
    failed_cities+=("$city")
    echo "[失败] $city - $step: $reason" | tee -a "$FAILURE_LOG_FILE"
}

# 函数：URL 编码
urlencode() {
     old_lang=$LANG
    LANG=C
     old_lc_collate=$LC_COLLATE
    LC_COLLATE=C

     length="${#1}"
    for ((i = 0; i < length; i++)); do
         c="${1:i:1}"
        case $c in
        [a-zA-Z0-9.~_-]) printf "$c" ;;
        *) printf '%%%02X' "'$c" ;;
        esac
    done

    LANG=$old_lang
    LC_COLLATE=$old_lc_collate
}

# 函数：获取 Fofa IP 列表
get_fofa_ips() {
     city=$1
     url_fofa=$2
     ipfile="${IP_DIR}/${city}${IP_FILE_SUFFIX}"
     fofa_html="${IP_DIR}/${FOFA_SEARCH_RESULT_HTML}"

    echo "=============== fofa查找 ${city} 当前可用ip ================="
    
    # 检查网络连接
    if ! curl -s --connect-timeout 10 --max-time 30 -I "https://en.fofa.info" >/dev/null 2>&1; then
        log_failure "$city" "网络连接失败，无法访问 Fofa" "获取FofaIP"
        return 1
    fi

    if ! curl -s -L -o "$fofa_html" "$url_fofa" -H "Cookie: ${FOFA_COOKIE}"; then
        log_failure "$city" "curl无法获取fofa数据" "获取FofaIP"
        return 1
    fi

    if [[ ! -s "$fofa_html" ]]; then
        log_failure "$city" "Fofa返回内容为空" "获取FofaIP"
        return 1
    fi
    
    # 检查Cookie是否有效
    if grep -q "login" "$fofa_html" || grep -q "signin" "$fofa_html"; then
        log_failure "$city" "Fofa Cookie已失效，请更新FOFA_COOKIE" "获取FofaIP"
        return 1
    fi

    if grep -q "errorPage" "$fofa_html"; then
         error_message=$(grep -oP '<p class="error-text"[^>]*>.*?</p>' "$fofa_html" | sed -n 's/<[^>]*>//gp' || echo "未知错误")
        log_failure "$city" "Fofa返回错误: ${error_message}" "获取FofaIP"
        return 1
    fi

    # 提取 IP 地址
    grep -oE '[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+:[0-9]+' "$fofa_html" | sort -u >"$ipfile"
    
    if [ ! -s "$ipfile" ]; then
        log_failure "$city" "未从Fofa提取到任何IP地址" "获取FofaIP"
        return 1
    fi

    echo "ip提取完成。$ipfile"
    echo "提取到 $(wc -l <"$ipfile") 个IP地址"
    return 0
}

# 函数：并发测试 IP 连通性
test_ip_connectivity_concurrent() {
     ip_input_file=$1
     valid_ip_output_file=$2
     city=$3
     MAX_PROCS=20

    echo "============= 开始并发测试 IP 连通性 (nc) ==============="
    rm -f "$valid_ip_output_file"

    if [ ! -s "$ip_input_file" ]; then
        log_failure "$city" "IP输入文件为空" "连通性测试"
        return 1
    fi

    # 创建并发控制
     fifo="/tmp/$$.fifo"
    mkfifo "$fifo"
    exec 3<>"$fifo"
    rm -f "$fifo"

    for ((i = 0; i < MAX_PROCS; i++)); do
        echo
    done >&3

     total_ips=$(wc -l <"$ip_input_file")
     tested_ips=0
     valid_ips=0

    while IFS= read -r ip; do
        read -u 3
        {
             tmp_ip="${ip//:/ }"
             output=$(nc -w 1 -v -z $tmp_ip 2>&1)
            if [[ "$output" == *"succeeded"* ]]; then
                echo "$ip" >>"$valid_ip_output_file"
                ((valid_ips++))
            fi
            ((tested_ips++))
            echo "进度: $tested_ips/$total_ips - 有效IP: $valid_ips"
            echo >&3
        } &
    done <"$ip_input_file"
    wait
    exec 3>&-

    if [ ! -s "$valid_ip_output_file" ]; then
        log_failure "$city" "所有IP连通性测试失败 ($tested_ips个IP测试)" "连通性测试"
        return 1
    fi
    
    echo "连通性测试完成: $valid_ips/$total_ips 个IP有效"
    return 0
}

# 函数：并发测试 IP 速度
test_ip_speed_concurrent() {
     valid_ip_input_file=$1
     stream_path=$2
     city=$3
     speed_log_file=$4
     MAX_PROCS=10

    echo "============= 检索到有效 IP, 开始并发测速 (curl) ==============="
    rm -f "$speed_log_file"

    if [ ! -s "$valid_ip_input_file" ]; then
        log_failure "$city" "有效IP文件为空" "测速"
        return 1
    fi

    # 创建并发控制
     fifo="/tmp/$$.fifo"
    mkfifo "$fifo"
    exec 3<>"$fifo"
    rm -f "$fifo"

    for ((i = 0; i < MAX_PROCS; i++)); do
        echo
    done >&3

     i=0
     linescount=$(wc -l <"$valid_ip_input_file")
     tested_count=0
     successful_speedtests=0

    while IFS= read -r ip; do
        read -u 3
        {
            i=$((i + 1))
             url="http://$ip/$stream_path"
             speed_bytes=$(curl -s -o /dev/null --connect-timeout 3 --max-time 10 -w "%{speed_download}" "$url" 2>/dev/null || echo "0")
             speed_display=""

            if [[ -z "$speed_bytes" || "$speed_bytes" == "0" ]]; then
                speed_display="0B/s"
            elif (( $(echo "$speed_bytes >= 1048576" | bc -l 2>/dev/null || echo "0") )); then
                speed_display=$(printf "%.2fMiB/s" $(echo "$speed_bytes / 1048576" | bc -l))
            elif (( $(echo "$speed_bytes >= 1024" | bc -l 2>/dev/null || echo "0") )); then
                speed_display=$(printf "%.2fKiB/s" $(echo "$speed_bytes / 1024" | bc -l))
            else
                speed_display="${speed_bytes}B/s"
            fi
            
            # 记录测速结果
            echo "$ip $speed_display" >>"$speed_log_file"
            ((tested_count++))
            
            # 统计成功测速的数量（速度大于0）
            if [[ "$speed_bytes" != "0" ]]; then
                ((successful_speedtests++))
            fi
            
            echo "进度: $i/$linescount - $ip - $speed_display"
            echo >&3
        } &
    done <"$valid_ip_input_file"
    wait
    exec 3>&-

    if [ ! -s "$speed_log_file" ]; then
        log_failure "$city" "所有IP测速失败" "测速"
        return 1
    fi
    
    if [ "$successful_speedtests" -eq 0 ]; then
        log_failure "$city" "所有IP测速速度为0" "测速"
        return 1
    fi
    
    echo "测速完成: $successful_speedtests/$tested_count 个IP测速成功"
    return 0
}

# 函数：更新Cloudflare DNS记录
update_dns_record() {
    local city=$1
    local best_ip=$2
    
    # Cloudflare配置（硬编码保持原样）
    local ZONE_NAME="wangqifei.eu.org"
    local API_TOKEN="your_api_token_here"  # 需要实际配置
    local ZONE_ID="your_zone_id_here"
    local CLOUDFLARE_EMAIL="your_email@example.com"
    local TARGET_IP=$(echo "$best_ip" | grep -oE '[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}')
    local RECORD_NAME="${city}.${ZONE_NAME}"

    echo "目标记录: $RECORD_NAME"
    echo "欲更新的 IP: $TARGET_IP"

    # 验证IP格式
    if [[ ! "$TARGET_IP" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        log_failure "$city" "无效的IP地址格式: $best_ip" "DNS更新"
        return 1
    fi

    # 1. 尝试获取该记录的 ID 和当前信息
    echo "正在查询记录..."
    local RESPONSE
    RESPONSE=$(curl -s -X GET "https://api.cloudflare.com/client/v4/zones/$ZONE_ID/dns_records?type=A&name=$RECORD_NAME" \
      -H "X-Auth-Key: $API_TOKEN" \
      -H "X-Auth-Email: $CLOUDFLARE_EMAIL" \
      -H "Content-Type: application/json")

    # 检查 API 请求是否成功
    if ! echo "$RESPONSE" | grep -q '"success":true'; then
        log_failure "$city" "Cloudflare API查询失败" "DNS更新"
        return 1
    fi

    # 从响应中提取记录信息
    local RECORD_ID=$(echo "$RESPONSE" | grep -o '"id":"[^"]*' | head -1 | cut -d'"' -f4)
    local CURRENT_IP=$(echo "$RESPONSE" | grep -o '"content":"[^"]*' | cut -d'"' -f4)
    local RESULT_COUNT=$(echo "$RESPONSE" | grep -o '"count":[0-9]*' | cut -d':' -f2)

    # 2. 判断记录是否存在
    if [ "$RESULT_COUNT" -eq 0 ] || [ -z "$RECORD_ID" ]; then
        log_failure "$city" "DNS记录不存在" "DNS更新"
        return 1
    else
        # 记录已存在，检查当前 IP 是否与目标 IP 一致
        if [ "$CURRENT_IP" = "$TARGET_IP" ]; then
            echo "记录当前 IP 已是 $TARGET_IP，无需更新。"
            return 0
        else
            echo "记录当前 IP 为 $CURRENT_IP，正在更新..."
            
            # 3. 更新现有的 A 记录
            local UPDATE_RESPONSE
            UPDATE_RESPONSE=$(curl -s -X PUT "https://api.cloudflare.com/client/v4/zones/$ZONE_ID/dns_records/$RECORD_ID" \
              -H "X-Auth-Key: $API_TOKEN" \
              -H "X-Auth-Email: $CLOUDFLARE_EMAIL" \
              -H "Content-Type: application/json" \
              --data "{
                \"type\": \"A\",
                \"name\": \"$RECORD_NAME\",
                \"content\": \"$TARGET_IP\",
                \"ttl\": 1,
                \"proxied\": false
              }")
            
            # 检查更新是否成功
            if echo "$UPDATE_RESPONSE" | grep -q '"success":true'; then
                echo "✅ 记录更新成功: $RECORD_NAME -> $TARGET_IP"
                return 0
            else
                log_failure "$city" "Cloudflare记录更新失败" "DNS更新"
                return 1
            fi
        fi
    fi
}

# 函数：处理单个城市
process_single_city() {
    local city=$1
    local stream=$2
    local channel_key=$3
    local url_fofa=$4

    echo "======= 开始处理城市: $city ======="
    
    mkdir -p "${IP_DIR}"
    local ipfile="${IP_DIR}/${city}${IP_FILE_SUFFIX}"
    local validIP="${IP_DIR}/${city}${VALID_IP_FILE_SUFFIX}"
    local template="../multicastSource/${city}.txt"
    local speed_log_file="${city}${SPEED_TEST_LOG_SUFFIX}"
    local result_ip_file="${IP_DIR}/${city}${RESULT_IP_FILE_SUFFIX}"

    # 检查模板文件是否存在
    if [ ! -f "$template" ]; then
        log_failure "$city" "模板文件不存在: $template" "文件检查"
        return 1
    fi

    # 步骤1: 获取 Fofa IP 列表
    if ! get_fofa_ips "$city" "$url_fofa"; then
        return 1
    fi

    # 步骤2: 测试 IP 连通性
    if ! test_ip_connectivity_concurrent "$ipfile" "$validIP" "$city"; then
        return 1
    fi

    # 步骤3: 将当前在用 IP 加入测速队列
    local ipinuse="$(grep -oPm 1 'http://\K[\d.]+:\d+' "$template" 2>/dev/null || echo "")"
    if [[ -n "$ipinuse" ]]; then
        if ! grep -q "$ipinuse" "$validIP"; then
            sed -i "1i${ipinuse}" "$validIP"
            echo "现有 IP: ${ipinuse} 已加入测速队列。"
        else
            echo "现有 IP: ${ipinuse} 已在测速队列中。"
        fi
    else
        echo "当前模板文件中未找到现有 IP，直接测试新 IP。"
    fi

    # 步骤4: 对有效 IP 进行测速
    if ! test_ip_speed_concurrent "$validIP" "$stream" "$city" "$speed_log_file"; then
        return 1
    fi

    # 步骤5: 选取最佳 IP
    # 只取前 10 个有效的 IP 进行排序和保存
    awk '{
        ip = $1; speed_str = $2;
        gsub(/MiB\/s/, "", speed_str);
        gsub(/KiB\/s/, "", speed_str);
        gsub(/B\/s/, "", speed_str);

        if ($2 ~ /MiB\/s/) {
            speed_bytes = speed_str * 1048576;
        } else if ($2 ~ /KiB\/s/) {
            speed_bytes = speed_str * 1024;
        } else {
            speed_bytes = speed_str;
        }
        print speed_bytes " " ip;
    }' "$speed_log_file" | sort -nr | awk '{
        ip = $2; speed_bytes = $1;
        if (speed_bytes >= 1048576) {
            speed_display = sprintf("%.2fMiB/s", speed_bytes / 1048576);
        } else if (speed_bytes >= 1024) {
            speed_display = sprintf("%.2fKiB/s", speed_bytes / 1024);
        } else {
            speed_display = sprintf("%dB/s", speed_bytes);
        }
        print ip " " speed_display;
    }' | uniq | head -n 10 >"$result_ip_file"

    echo "测速日志内容:"
    cat "$speed_log_file"
    echo "最佳 IP 结果:"
    cat "$result_ip_file"

    local best_ip=$(awk 'NR==1{print $1}' "$result_ip_file")
    echo "最佳 IP: $best_ip"

    if [[ -z "$best_ip" ]]; then
        log_failure "$city" "未找到有效的IP地址" "IP选择"
        return 1
    fi

    # 步骤6: 更新DNS记录
    if ! update_dns_record "$city" "$best_ip"; then
        return 1
    fi

    local new_best_ip=$(echo "$best_ip" | sed "s/[^:]*:/${city}.wangqifei.eu.org:/")

    # 步骤7: 更新模板文件和生成 M3U
    if ! sed -Ei "s|(https?://)[^/:]*(:[0-9]+)?|\1$new_best_ip|g" "$template"; then
        log_failure "$city" "模板文件更新失败" "文件更新"
        return 1
    fi
    
    echo "$template 已更新！"
    
    # 执行M3U生成脚本
    if ! bash ../rtp2m3u.sh "$template"; then
        log_failure "$city" "M3U文件生成失败" "M3U生成"
        return 1
    fi
    echo "$template m3u 已更新！"

    # 将更新后的模板内容追加到汇总文件
    cat "$template" >>"$DOMESTIC_CACHES_FILE"
    updated_cities+=("$city")
    printf " %24s: %s\n" "${city}" "${best_ip}" >>"$MSG_FILE"
    
    echo "======= 城市 $city 处理完成 ======="
    return 0
}

# 函数：清理临时文件
cleanup_temp_files() {
    rm -f "${IP_DIR}/${FOFA_SEARCH_RESULT_HTML}" "/tmp/$$.fifo" 2>/dev/null
    # 清理所有城市相关的临时文件
    for option in "${!cities[@]}"; do
        IFS=' ' read -r city_name _ _ _ <<<"${cities[$option]}"
        rm -f "${IP_DIR}/${city_name}${IP_FILE_SUFFIX}" \
              "${IP_DIR}/${city_name}${VALID_IP_FILE_SUFFIX}" \
              "${city_name}${SPEED_TEST_LOG_SUFFIX}" 2>/dev/null
    done
}

# 函数：生成最终文件
generate_final_files() {
    echo "============= 开始处理 domestic.txt 频道列表 ============="
    
    if grep -q "http" "$DOMESTIC_CACHES_FILE" && [ -s "$DOMESTIC_CACHES_FILE" ]; then
        # 复制示例M3U文件
        cat ../multicastSource/BeiJing_unicom_145.m3u > ../rtp.m3u 2>/dev/null || echo "警告: 无法复制 M3U 文件"

        # 处理缓存内容生成domestic.txt
        cat "$DOMESTIC_CACHES_FILE" > domestic.txt
        grep -vP '购|購物|单音轨|画中画|购物|测试|精选|#genre#|https?-' domestic.txt | \
        sed 's/CCTV\([^-]\)/CCTV-\1/g' | \
        sed -E 's/[[:space:]]*(高清|HD|\[高清\]|\[超清\]|\[HDR\])//g' | \
        awk -F, '!seen[$1]++' | sort -t, -k1,1 -V >tmp.list

        # 异常处理
        sed -i '/＋/d; /CCTV-4 中文国际 欧洲/d; /CCTV-4 中文国际 美洲/d; /CCTV-4欧洲/d; /CCTV-4美洲/d; /CCTV-16 奥林匹克/d' tmp.list

        # 生成分类列表
        {
            echo '中央电视台,#genre#'
            grep 'CCTV' tmp.list
            echo '卫视频道,#genre#'
            grep '卫视' tmp.list | sort -t, -k1,1
            echo '香港,#genre#'
            grep -iE '凤凰|星空|channel-?v' tmp.list
            echo '香港卫视,http://zhibo.hkstv.tv/livestream/mutfysrq/playlist.m3u8'
            echo '星光影视,http://ali.hlspull.yximgs.com/live/zxcvbnm9852.flv'
            echo 'theTvApp,#genre#'
            cat '../thetvapp/thetvapplist.txt'
            echo 'moveOnJoy,#genre#'
            cat '../MoveOnJoy.txt'
            echo '其他频道,#genre#'
            grep -iEv 'CCTV|卫视|凤凰|星空|channel-?v|动画|动漫|少儿|儿童|卡通|炫动|baby|disney|nick|boomerang|cartoon|discovery-?family|[^党员]教育|课堂|空中|学习|学堂|中教|科教' tmp.list
            echo '教育,#genre#'
            grep -iE '[^党员]教育|课堂|空中|学习|学堂|中教|科教' tmp.list | sort -V
            echo '动画,#genre#'
            grep -iE '动画|动漫|少儿|儿童|卡通|炫动|baby|disney|nick|boomerang|cartoon|discovery-?family' tmp.list | sort -V
        } > output.list

        mv output.list domestic.txt
        
        # 生成domestic.m3u
        echo '#EXTM3U' > domestic.m3u
        grep -vE '^#EXTM3U$' ../4gtv.txt >> domestic.m3u
        grep -vE '^#EXTM3U$' domestic.txt >> domestic.m3u
        
        echo "domestic.txt 和 domestic.m3u 已更新。"
    else
        echo "警告：${DOMESTIC_CACHES_FILE} 无有效内容，不执行更新。"
        echo "无有效文件，不执行更新！" >> "$FAILURE_LOG_FILE"
    fi

    rm -f "$DOMESTIC_CACHES_FILE" tmp.list
}

# 函数：发送详细通知
send_detailed_notification() {
    echo "============= 发送详细通知 ============="
    
    # 构建详细消息
    {
        echo "=========== 国内直播源更新报告 ==========="
        echo "更新时间: $(TZ='Asia/Shanghai' date +%Y/%m/%d/%H:%M:%S)"
        echo ""
        
        # 成功更新部分
        echo "✅ 成功更新 (${#updated_cities[@]}个):"
        if [ ${#updated_cities[@]} -gt 0 ]; then
            for city in "${updated_cities[@]}"; do
                echo "  ✓ $city"
            done
        else
            echo "  无"
        fi
        
        echo ""
        
        # 失败部分
        echo "❌ 更新失败 (${#failed_cities[@]}个):"
        if [ ${#failed_cities[@]} -gt 0 ]; then
            for city in "${failed_cities[@]}"; do
                echo "  ✗ $city - ${failure_reasons[$city]}"
            done
        else
            echo "  无"
        fi
        
        echo ""
        echo "======================================"
        
        # 如果有失败日志，附加失败详情
        if [ -s "$FAILURE_LOG_FILE" ]; then
            echo ""
            echo "详细失败日志:"
            cat "$FAILURE_LOG_FILE"
        fi
        
    } > "$MSG_FILE"

    local msg_urlencode=$(urlencode "$(cat "$MSG_FILE")")
    
    # 发送通知，失败时不退出脚本
    if ! curl -s --connect-timeout 10 "https://api.day.app/X7a24UtJyBYFHt5Fma7jpP/github_actions/${msg_urlencode}?isArchive=1"; then
        echo "警告: Bark 通知发送失败，但脚本继续执行。"
    else
        echo "通知发送成功。"
    fi
}

# --- 主执行流程 ---

main() {
    # 初始化文件
    > "$DOMESTIC_CACHES_FILE"
    > "$MSG_FILE"
    > "$FAILURE_LOG_FILE"

    echo "脚本开始执行: $(date)"
    echo "选择处理的城市数量: ${#city_choice[@]}"
    
    # 检查必需命令
    local required_commands=("curl" "nc" "grep" "sed" "awk" "sort" "uniq")
    for cmd in "${required_commands[@]}"; do
        if ! command -v "$cmd" &> /dev/null; then
            echo "错误: 必需命令 '$cmd' 未安装"
            exit 1
        fi
    done

    # 处理城市选择
    if [ ${#city_choice[@]} -eq 1 ] && [ ${city_choice[0]} -eq 0 ]; then
        echo "模式: 处理全部城市 (共 ${#cities[@]} 个)"
        for option in "${!cities[@]}"; do
            IFS=' ' read -r city stream channel_key query <<<"${cities[$option]}"
            local url_fofa="https://en.fofa.info/result?qbase64=$(echo "$query" | tr -d "'" | base64 -w 0)"
            process_single_city "$city" "$stream" "$channel_key" "$url_fofa"
        done
    else
        echo "模式: 处理指定城市 (${city_choice[*]})"
        for option in "${city_choice[@]}"; do
            if [[ -n "${cities[$option]}" ]]; then
                IFS=' ' read -r city stream channel_key query <<<"${cities[$option]}"
                local url_fofa="https://en.fofa.info/result?qbase64=$(echo "$query" | tr -d "'" | base64 -w 0)"
                process_single_city "$city" "$stream" "$channel_key" "$url_fofa"
            else
                echo "错误: 选择无法匹配 - $option"
                log_failure "unknown_$option" "城市选项不存在" "参数验证"
            fi
        done
    fi

    # 生成最终文件
    generate_final_files

    # 发送详细通知
    send_detailed_notification

    # 清理临时文件
    cleanup_temp_files
    rm -f "$FAILURE_LOG_FILE" 2>/dev/null

    # 最终状态报告
    echo ""
    echo "======= 脚本执行完成 ======="
    echo "成功: ${#updated_cities[@]} 个城市"
    echo "失败: ${#failed_cities[@]} 个城市"
    echo "总耗时: 脚本开始于 $(date)"
}

# 执行主函数
main "$@"
