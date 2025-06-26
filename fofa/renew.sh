#!/bin/bash
set -eo pipefail

# === 全局配置 ===
DEBUG=0  # 设为1开启调试模式
MAX_CONCURRENT_TESTS=10      # 最大并发测试数
MAX_CONCURRENT_SPEED_TESTS=5 # 最大并发测速数
MAX_RETRIES=3                # 最大重试次数
RETRY_DELAY=2                # 重试延迟(秒)

# FOFA Cookie (需要定期更新)
FOFA_COOKIE="_ga=GA1.1.240673.1747447102; __fcd=HXOVQHJG6KERUJLF790BA272BE1E39D5; _ga_CX7MDY134G=GS2.1.s1747447102$o1$g1$t1747447616$j0$l0$h0; Hm_lvt_4275507ba9b9ea6b942c7a3f7c66da90=1747617563; isRedirectLang=1; befor_router=; is_mobile=pc"

# 城市选择 (0=全部, 或多个数字)
# city_choice=(0) # 执行全部
city_choice=(2 7 32) # 指定多个城市

# 城市数据定义
declare -A cities=(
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

# === 文件和目录定义 ===
IP_DIR="./ip"
mkdir -p "$IP_DIR"

FOFA_SEARCH_RESULT_HTML="fofa_search_result.html"
IP_FILE_SUFFIX="_ip.txt"
VALID_IP_FILE_SUFFIX="_validIP.txt"
SPEED_TEST_LOG_SUFFIX="_speedtest.log"
RESULT_IP_FILE_SUFFIX="_result.txt"
DOMESTIC_CACHES_FILE="domestic_caches.txt"
MSG_FILE="msg.txt"

# === 全局状态变量 ===
declare -a updated_cities=()
declare -a failed_cities=()

# === 辅助函数 ===

# 日志函数
log() {
    local level=$1
    local message=$2
    local timestamp=$(date "+%Y-%m-%d %H:%M:%S")
    
    case $level in
        ERROR) echo -e "\033[1;31m[$timestamp] [$level] $message\033[0m" >&2 ;;
        WARNING) echo -e "\033[1;33m[$timestamp] [$level] $message\033[0m" ;;
        SUCCESS) echo -e "\033[1;32m[$timestamp] [$level] $message\033[0m" ;;
        INFO) echo -e "\033[1;37m[$timestamp] [$level] $message\033[0m" ;;
        DEBUG) [ "$DEBUG" = "1" ] && echo -e "\033[1;36m[$timestamp] [$level] $message\033[0m" ;;
        *) echo "[$timestamp] [$level] $message" ;;
    esac
}

# URL编码
urlencode() {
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

# 带重试的curl请求
curl_with_retry() {
    local url=$1
    local output=$2
    local attempt=0
    local success=0

    while [ $attempt -lt $MAX_RETRIES ]; do
        if curl -s -L -o "$output" "$url" -H "Cookie: ${FOFA_COOKIE}"; then
            success=1
            break
        fi
        attempt=$((attempt+1))
        log WARNING "请求失败 (尝试 $attempt/$MAX_RETRIES), 等待 $RETRY_DELAY 秒后重试..."
        sleep $RETRY_DELAY
    done

    if [ $success -eq 0 ]; then
        log ERROR "无法获取数据，URL: $url"
        return 1
    fi
    return 0
}

# 从FOFA获取IP
get_fofa_ips() {
    local city=$1
    local query=$2
    local ipfile="$IP_DIR/${city}${IP_FILE_SUFFIX}"
    local fofa_html="$IP_DIR/$FOFA_SEARCH_RESULT_HTML"

    log INFO "正在获取 ${city} 的IP列表..."
    
    local encoded_query=$(echo "$query" | tr -d "'" | base64 -w 0)
    local url_fofa="https://en.fofa.info/result?qbase64=$encoded_query"

    if ! curl_with_retry "$url_fofa" "$fofa_html"; then
        return 1
    fi

    # 检查错误页面
    if grep -q "errorPage" "$fofa_html"; then
        local error_message=$(grep -oP '<p class="error-text"[^>]*>.*?</p>' "$fofa_html" | sed -n 's/<[^>]*>//gp')
        log ERROR "FOFA返回错误: ${error_message:-未知错误}"
        return 1
    fi

    # 提取IP
    grep -oE '[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+:[0-9]+' "$fofa_html" | sort -u > "$ipfile"
    
    if [ ! -s "$ipfile" ]; then
        log WARNING "未提取到有效IP地址"
        return 1
    fi

    log SUCCESS "获取到 $(wc -l < "$ipfile") 个IP地址"
    return 0
}

# 并发测试IP连通性
test_ip_connectivity_concurrent() {
    local ip_input_file=$1
    local valid_ip_output_file=$2
    local tmp_fifo="/tmp/$$.fifo"

    log INFO "开始并发测试IP连通性 (最大并发数: $MAX_CONCURRENT_TESTS)"
    
    rm -f "$valid_ip_output_file"
    mkfifo "$tmp_fifo"
    exec 3<>"$tmp_fifo"
    rm -f "$tmp_fifo"

    for ((i=0; i<MAX_CONCURRENT_TESTS; i++)); do
        echo >&3
    done

    while IFS= read -r ip; do
        read -u 3
        {
            local tmp_ip="${ip//:/ }"
            if nc -w 1 -v -z $tmp_ip 2>&1 | grep -q "succeeded"; then
                echo "$ip" >> "$valid_ip_output_file"
                log DEBUG "测试通过: $ip"
            else
                log DEBUG "测试失败: $ip"
            fi
            echo >&3
        } &
    done < "$ip_input_file"
    
    wait
    exec 3>&-

    if [ ! -s "$valid_ip_output_file" ]; then
        log WARNING "没有可用的有效IP"
        return 1
    fi

    log SUCCESS "找到 $(wc -l < "$valid_ip_output_file") 个有效IP"
    return 0
}

# 测速函数
test_single_ip_speed() {
    local ip=$1
    local stream_path=$2
    local url="http://$ip/$stream_path"
    
    local speed_bytes=$(curl -s -o /dev/null --connect-timeout 3 --max-time 10 -w "%{speed_download}" "$url" || echo 0)
    local speed_display=""
    
    if (( $(echo "$speed_bytes >= 1048576" | bc -l) )); then
        speed_display=$(printf "%.2fMiB/s" $(echo "$speed_bytes / 1048576" | bc -l))
    elif (( $(echo "$speed_bytes >= 1024" | bc -l) )); then
        speed_display=$(printf "%.2fKiB/s" $(echo "$speed_bytes / 1024" | bc -l))
    else
        speed_display="${speed_bytes}B/s"
    fi
    
    echo "$ip $speed_display"
}

# 并发测速
test_ip_speed_concurrent() {
    local valid_ip_input_file=$1
    local stream_path=$2
    local city=$3
    local speed_log_file=$4
    local tmp_fifo="/tmp/$$.fifo"

    log INFO "开始并发测速 (最大并发数: $MAX_CONCURRENT_SPEED_TESTS)"
    
    rm -f "$speed_log_file"
    mkfifo "$tmp_fifo"
    exec 3<>"$tmp_fifo"
    rm -f "$tmp_fifo"

    for ((i=0; i<MAX_CONCURRENT_SPEED_TESTS; i++)); do
        echo >&3
    done

    local total_ips=$(wc -l < "$valid_ip_input_file")
    local processed=0

    while IFS= read -r ip; do
        read -u 3
        {
            processed=$((processed + 1))
            log INFO "测速进度: $processed/$total_ips - $ip"
            
            local best_speed=0
            local total_speed=0
            local valid_tests=0
            
            # 测试3次取最佳值
            for ((i=1; i<=3; i++)); do
                local result=$(test_single_ip_speed "$ip" "$stream_path")
                local current_speed=$(echo "$result" | awk '{print $2}' | grep -oE '[0-9.]+')
                local unit=$(echo "$result" | awk '{print $2}' | grep -oE '[A-Za-z]+/s')
                
                if [ -n "$current_speed" ] && [ "$current_speed" != "0" ]; then
                    # 统一转换为KB/s比较
                    case $unit in
                        MiB/s) current_speed_kb=$(echo "$current_speed * 1024" | bc) ;;
                        KiB/s) current_speed_kb="$current_speed" ;;
                        B/s) current_speed_kb=$(echo "$current_speed / 1024" | bc -l) ;;
                        *) current_speed_kb=0 ;;
                    esac
                    
                    total_speed=$(echo "$total_speed + $current_speed_kb" | bc -l)
                    valid_tests=$((valid_tests + 1))
                    
                    if (( $(echo "$current_speed_kb > $best_speed" | bc -l) )); then
                        best_speed=$current_speed_kb
                    fi
                fi
                sleep 1
            done
            
            if [ $valid_tests -gt 0 ]; then
                local avg_speed_kb=$(echo "$total_speed / $valid_tests" | bc -l)
                # 转换回合适的单位显示
                if (( $(echo "$avg_speed_kb >= 1024" | bc -l) )); then
                    avg_speed_display=$(printf "%.2fMiB/s" $(echo "$avg_speed_kb / 1024" | bc -l))
                else
                    avg_speed_display=$(printf "%.2fKiB/s" "$avg_speed_kb")
                fi
                
                echo "$ip $avg_speed_display" >> "$speed_log_file"
                log DEBUG "测速结果: $ip 平均: $avg_speed_display"
            else
                log DEBUG "测速失败: $ip"
            fi
            
            echo >&3
        } &
    done < "$valid_ip_input_file"
    
    wait
    exec 3>&-

    if [ ! -s "$speed_log_file" ]; then
        log WARNING "没有生成测速结果"
        return 1
    fi

    log SUCCESS "测速完成"
    return 0
}

# 处理单个城市
process_city() {
    local option=$1
    IFS=' ' read -r city stream channel_key query <<<"${cities[$option]}"
    local url_fofa_query=$(echo "$query" | tr -d "'")
    
    log INFO "开始处理城市: $city"
    
    # 1. 获取IP列表
    if ! get_fofa_ips "$city" "$url_fofa_query"; then
        failed_cities+=("$city")
        return 1
    fi

    # 2. 测试连通性
    local ipfile="$IP_DIR/${city}${IP_FILE_SUFFIX}"
    local validIP="$IP_DIR/${city}${VALID_IP_FILE_SUFFIX}"
    
    if ! test_ip_connectivity_concurrent "$ipfile" "$validIP"; then
        failed_cities+=("$city")
        return 1
    fi

    # 3. 添加当前使用中的IP到测速列表
    local template="../multicastSource/${city}.txt"
    local ipinuse=$(grep -oPm1 'http://\K[\d.]+:\d+' "$template" 2>/dev/null || true)
    
    # [start] 优化日志：明确显示当前使用IP的处理情况
    if [ -n "$ipinuse" ]; then
        if ! grep -qF "$ipinuse" "$validIP"; then
            sed -i "1i${ipinuse}" "$validIP"
            log INFO "添加当前使用IP到测速列表: $ipinuse"
        else
            log INFO "当前使用IP $ipinuse 已在本次扫描列表中，无需重复添加"
        fi
    fi
    # [end] 优化日志

    # 4. 测速
    local speed_log_file="${city}${SPEED_TEST_LOG_SUFFIX}"
    
    if ! test_ip_speed_concurrent "$validIP" "$stream" "$city" "$speed_log_file"; then
        failed_cities+=("$city")
        return 1
    fi

    # 5. 选择最佳IP
    local result_ip_file="$IP_DIR/${city}${RESULT_IP_FILE_SUFFIX}"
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
    }' | uniq | head -n 10 > "$result_ip_file"

    # 6. 更新模板文件
    local best_ip=$(awk 'NR==1{print $1}' "$result_ip_file")
    if [ -z "$best_ip" ]; then
        log WARNING "未找到最佳IP"
        failed_cities+=("$city")
        return 1
    fi

    sed -Ei "s|(https?://)[^/:]*(:[0-9]+)?|\1$best_ip|g" "$template"
    bash ../rtp2m3u.sh "$template"
    
    # 7. 更新结果
    cat "$template" >> "$DOMESTIC_CACHES_FILE"
    updated_cities+=("$city")
    printf " %24s: %s\n" "${city}" "${best_ip}" >> "$MSG_FILE"
    
    log SUCCESS "城市 $city 处理完成，最佳IP: $best_ip"
    return 0
}

# 处理频道列表
process_domestic_list() {
    log INFO "开始处理频道列表..."
    
    # 检查输入文件
    if ! grep -q "http" "$DOMESTIC_CACHES_FILE" || [ ! -s "$DOMESTIC_CACHES_FILE" ]; then
        log WARNING "无有效内容，跳过更新"
        echo "无有效文件，不执行更新！" >> "$MSG_FILE"
        return 1
    fi

    # 1. 准备基础文件
    cp "$DOMESTIC_CACHES_FILE" domestic.txt
    cp ../multicastSource/BeiJing_unicom_145.m3u ../rtp.m3u 2>/dev/null || true

    # 2. 创建临时文件
    local temp_file=$(mktemp)
    
    # 3. 过滤和处理频道
    grep -vP '购|購物|单音轨|画中画|购物|测试|精选|#genre#|https?-' "$DOMESTIC_CACHES_FILE" | \
    sed -e 's/CCTV\([^-]\)/CCTV-\1/g' \
        -e 's/[[:space:]]*\(高清\|HD\|\[高清\]\|\[超清\]\|\[HDR\]\)//g' | \
    awk -F, '{
        name = $1;
        gsub(/[[:space:]]+/, " ", name);
        sub(/^ /, "", name);
        sub(/ $/, "", name);
        
        if (!(name in best) || (length($0) > length(best[name]))) {
            best[name] = $0;
        }
    } END {
        for (name in best) {
            print best[name];
        }
    }' | \
    sort -t, -k1,1 -V | \
    sed -e '/＋/d' \
        -e '/CCTV-4 中文国际 欧洲/d' \
        -e '/CCTV-4 中文国际 美洲/d' \
        -e '/CCTV-4欧洲/d' \
        -e '/CCTV-4美洲/d' \
        -e '/CCTV-16 奥林匹克/d' > "$temp_file"

    # 4. 生成分类频道列表
    echo "中央电视台,#genre#" > domestic.txt
    grep "CCTV" "$temp_file" >> domestic.txt

    echo "卫视频道,#genre#" >> domestic.txt
    grep "卫视" "$temp_file" | sort -t, -k1,1 >> domestic.txt

    echo "香港频道,#genre#" >> domestic.txt
    grep -iE '凤凰|星空|channel-?v' "$temp_file" >> domestic.txt
    echo "香港卫视,http://zhibo.hkstv.tv/livestream/mutfysrq/playlist.m3u8" >> domestic.txt
    echo "星光影视,http://ali.hlspull.yximgs.com/live/zxcvbnm9852.flv" >> domestic.txt

    echo "theTvApp,#genre#" >> domestic.txt
    [ -f '../thetvapp/thetvapplist.txt' ] && cat '../thetvapp/thetvapplist.txt' >> domestic.txt

    echo "moveOnJoy,#genre#" >> domestic.txt
    [ -f '../MoveOnJoy.txt' ] && cat '../MoveOnJoy.txt' >> domestic.txt

    echo "教育频道,#genre#" >> domestic.txt
    grep -iE '[^党员]教育|课堂|空中|学习|学堂|中教|科教' "$temp_file" | sort -V >> domestic.txt

    echo "动画频道,#genre#" >> domestic.txt
    grep -iE '动画|动漫|少儿|儿童|卡通|炫动|baby|disney|nick|boomerang|cartoon|discovery-?family' "$temp_file" | sort -V >> domestic.txt

    echo "其他频道,#genre#" >> domestic.txt
    grep -iEv 'CCTV|卫视|凤凰|星空|channel-?v|动画|动漫|少儿|儿童|卡通|炫动|baby|disney|nick|boomerang|cartoon|discovery-?family|[^党员]教育|课堂|空中|学习|学堂|中教|科教' "$temp_file" >> domestic.txt

    # 5. 生成M3U文件
    echo "#EXTM3U" > domestic.m3u
    [ -f '../4gtv.txt' ] && grep -vE '^#EXTM3U$' '../4gtv.txt' >> domestic.m3u
    grep -vE '^#EXTM3U$' domestic.txt >> domestic.m3u

    rm "$temp_file"
    log SUCCESS "频道列表处理完成"
}

# 发送通知
send_notification() {
    log INFO "准备发送通知..."
    
    # 消息头部
    sed -i "1i\\
=========== 国内直播源 ===========\\
更新时间:$(TZ='Asia/Shanghai' date +%Y/%m/%d/%H:%M:%S)\\
" "$MSG_FILE"

    # 更新成功的城市
    printf "\n%s个省市数据已更新：\n" "${#updated_cities[@]}" >> "$MSG_FILE"
    if [ ${#updated_cities[@]} -gt 0 ]; then
        printf " %s \n" "${updated_cities[@]}" | paste -sd ' | ' - >> "$MSG_FILE"
    else
        echo " 无" >> "$MSG_FILE"
    fi

    # 更新失败的城市
    printf "\n%s个省市数据未更新: \n" "${#failed_cities[@]}" >> "$MSG_FILE"
    if [ ${#failed_cities[@]} -gt 0 ]; then
        printf " %s \n" "${failed_cities[@]}" | paste -sd ' | ' - >> "$MSG_FILE"
    else
        echo " 无" >> "$MSG_FILE"
    fi

    # [start] 优化Bark通知逻辑
    # 发送Bark通知
    if [ -n "$BARK_TOKEN" ]; then
        log INFO "检测到 BARK_TOKEN，尝试发送通知..."
        local msg_urlencode=$(urlencode "$(cat "$MSG_FILE")")
        # 使用 -f 选项，当服务器返回错误时(如4xx, 5xx)，curl会以错误码退出
        # 这样就能准确判断是否发送成功
        if curl -sf "https://api.day.app/$BARK_TOKEN/github_actions/${msg_urlencode}?isArchive=1" > /dev/null; then
            log SUCCESS "Bark 通知已成功发送"
        else
            log ERROR "Bark 通知发送失败。请检查 BARK_TOKEN 是否正确或网络连接是否正常。"
        fi
    else
        log WARNING "BARK_TOKEN 未设置，跳过发送通知"
    fi
    log INFO "通知模块执行完毕"
    # [end] 优化Bark通知逻辑
}

# 清理函数
cleanup() {
    log INFO "正在清理临时文件..."
    rm -f "$IP_DIR/$FOFA_SEARCH_RESULT_HTML" "$DOMESTIC_CACHES_FILE" tmp.list
    for option in "${!cities[@]}"; do
        IFS=' ' read -r city_name _ _ _ <<<"${cities[$option]}"
        rm -f "$IP_DIR/${city_name}${IP_FILE_SUFFIX}" \
              "$IP_DIR/${city_name}${VALID_IP_FILE_SUFFIX}" \
              "${city_name}${SPEED_TEST_LOG_SUFFIX}"
    done
    log SUCCESS "清理完成"
}

# === 主函数 ===
main() {
    # 初始化文件
    > "$DOMESTIC_CACHES_FILE"
    > "$MSG_FILE"

    # 处理城市选择
    if [ ${#city_choice[@]} -eq 1 ] && [ ${city_choice[0]} -eq 0 ]; then
        log INFO "开始处理所有城市..."
        for option in "${!cities[@]}"; do
            process_city "$option" || continue
        done
    else
        log INFO "开始处理指定城市..."
        for option in "${city_choice[@]}"; do
            if [ -n "${cities[$option]}" ]; then
                process_city "$option" || continue
            else
                log WARNING "无效的城市选项: $option"
            fi
        done
    fi

    # 处理频道列表
    process_domestic_list

    # 发送通知
    send_notification

    # 清理
    cleanup
    
    log SUCCESS "脚本执行完毕"
    exit 0
}

# === 执行主函数 ===
main "$@"
