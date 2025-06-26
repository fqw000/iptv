#!/bin/bash
set -e # 遇到错误时立即退出
# set -x # 调试模式，打印执行的命令

# --- 检查依赖工具 ---
check_dependencies() {
    local dependencies=("curl" "nc" "awk" "sed" "grep" "base64" "bc")
    local missing=()

    for cmd in "${dependencies[@]}"; do
        if ! command -v "$cmd" >/dev/null 2>&1; then
            missing+=("$cmd")
        fi
    done

    if [ ${#missing[@]} -gt 0 ]; then
        echo "错误：缺少必要的命令: ${missing[*]}"
        echo "请安装这些工具后再运行脚本。"
        exit 1
    fi
}
check_dependencies

# --- 设置绝对路径 ---
SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
cd "$SCRIPT_DIR" || exit 1

# --- 全局配置 ---
# city_choice=(0) # 执行全部
city_choice=(2 7 32) # 指定多个选项时使用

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
IP_DIR="${SCRIPT_DIR}/ip"
FOFA_SEARCH_RESULT_HTML="fofa_search_result.html"
IP_FILE_SUFFIX="_ip.txt"
VALID_IP_FILE_SUFFIX="_validIP.txt"
SPEED_TEST_LOG_SUFFIX="_speedtest.log"
RESULT_IP_FILE_SUFFIX="_result.txt"
DOMESTIC_CACHES_FILE="${SCRIPT_DIR}/domestic_caches.txt"
MSG_FILE="${SCRIPT_DIR}/msg.txt"
LOG_FILE="${SCRIPT_DIR}/run.log"

# FOFA_COOKIE
FOFA_COOKIE="_ga=GA1.1.240673.1747447102; __fcd=HXOVQHJG6KERUJLF790BA272BE1E39D5; _ga_CX7MDY134G=GS2.1.s1747447102$o1$g1$t1747447616$j0$l0$h0; Hm_lvt_4275507ba9b9ea6b942c7a3f7c66da90=1747617563; isRedirectLang=1; befor_router=; is_mobile=pc"

# --- 初始化全局状态变量 ---
failed_cities=()
updated_cities=()

# --- 辅助函数 ---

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

    echo "=============== fofa查找 ${city} 当前可用ip =================" | tee -a "$LOG_FILE"
    if ! curl -s -L -o "$fofa_html" "$url_fofa" -H "Cookie: ${FOFA_COOKIE}"; then
        echo "错误：curl 无法获取 ${city} fofa数据。" | tee -a "$LOG_FILE"
        return 1
    fi

    if [[ ! -s "$fofa_html" ]]; then
        echo "错误：Fofa 返回内容为空，无法获取 ${city} fofa数据。" | tee -a "$LOG_FILE"
        return 1
    fi

    if grep -q "errorPage" "$fofa_html"; then
         error_message=$(grep -oP '<p class="error-text"[^>]*>.*?</p>' "$fofa_html" | sed -n 's/<[^>]*>//gp')
        if [[ -z "$error_message" ]]; then
            error_message="未知错误"
        fi
        echo "错误：${city} fofa数据包含错误信息: ${error_message}" | tee -a "$LOG_FILE"
        return 1
    fi

    grep -oE '[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+:[0-9]+' "$fofa_html" | sort -u >"$ipfile"
    
    if [ ! -s "$ipfile" ]; then
        echo "警告：未从 Fofa 页面提取到任何 IP 地址，请检查 Fofa Cookie 或查询条件。" | tee -a "$LOG_FILE"
        return 1
    fi

    echo "ip提取完成。$ipfile" | tee -a "$LOG_FILE"
    echo "-------------------------"
    cat "$ipfile" | tee -a "$LOG_FILE"
    return 0
}

# 函数：并发测试 IP 连通性 (使用 nc)
test_ip_connectivity_concurrent() {
     ip_input_file=$1
     valid_ip_output_file=$2
     MAX_PROCS=20

    echo "============= 开始并发测试 IP 连通性 (nc) ===============" | tee -a "$LOG_FILE"
    rm -f "$valid_ip_output_file"

     fifo="/tmp/$$.fifo"
    mkfifo "$fifo"
    exec 3<>"$fifo"
    rm -f "$fifo"

    for ((i = 0; i < MAX_PROCS; i++)); do
        echo
    done >&3

    while IFS= read -r ip; do
        read -u 3
        {
             tmp_ip="${ip//:/ }"
             output=$(nc -w 1 -v -z $tmp_ip 2>&1)
            if [[ "$output" == *"succeeded"* ]]; then
                echo "$ip" >>"$valid_ip_output_file"
            fi
            echo >&3
        } &
    done <"$ip_input_file"
    wait
    exec 3>&-

    if [ ! -s "$valid_ip_output_file" ]; then
        echo "当前无可用的 IP，请稍候重试。" | tee -a "$LOG_FILE"
        return 1
    fi
    echo "连通性测试完成，有效 IP 数量: $(wc -l <"$valid_ip_output_file")" | tee -a "$LOG_FILE"
    return 0
}

# 函数：并发测试 IP 速度 (使用 curl)
test_ip_speed_concurrent() {
     valid_ip_input_file=$1
     stream_path=$2
     city=$3
     speed_log_file=$4
     MAX_PROCS=$(nproc)

    echo "============= 检索到有效 IP, 开始并发测速 (curl) ===============" | tee -a "$LOG_FILE"
    rm -f "$speed_log_file"

     fifo="/tmp/$$.fifo"
    mkfifo "$fifo"
    exec 3<>"$fifo"
    rm -f "$fifo"

    for ((i = 0; i < MAX_PROCS; i++)); do
        echo
    done >&3

     i=0
     linescount=$(wc -l <"$valid_ip_input_file")
    
    while IFS= read -r ip; do
        read -u 3
        {
            i=$((i + 1))
             url="http://$ip/$stream_path"
             start_time=$(date +%s.%N)
             speed_bytes=$(curl -s -o /dev/null --connect-timeout 3 --max-time 10 -w "%{speed_download}" "$url")
             end_time=$(date +%s.%N)
             elapsed=$(echo "$end_time - $start_time" | bc -l)
             speed_display=""

            if [[ -z "$speed_bytes" || "$speed_bytes" == "0" ]]; then
                speed_display="0B/s"
            elif (( $(echo "$speed_bytes >= 1048576" | bc -l) )); then
                speed_display=$(printf "%.2fMiB/s" $(echo "$speed_bytes / 1048576" | bc -l))
            elif (( $(echo "$speed_bytes >= 1024" | bc -l) )); then
                speed_display=$(printf "%.2fKiB/s" $(echo "$speed_bytes / 1024" | bc -l))
            else
                speed_display="${speed_bytes}B/s"
            fi
            
            echo "第 $i/$linescount 个：$ip $speed_display (耗时: ${elapsed}s)" | tee -a "$LOG_FILE"
            echo "$ip $speed_display" >>"$speed_log_file"

            echo >&3
        } &
    done <"$valid_ip_input_file"
    wait
    exec 3>&-

    if [ ! -s "$speed_log_file" ]; then
        echo "警告：未生成任何测速结果。" | tee -a "$LOG_FILE"
        return 1
    fi
    echo "测速完成。" | tee -a "$LOG_FILE"
    return 0
}

# 函数：清理临时文件
cleanup_temp_files() {
    echo "清理临时文件..." | tee -a "$LOG_FILE"
    rm -f "${IP_DIR}/${FOFA_SEARCH_RESULT_HTML}" "/tmp/$$.fifo"
    
    for option in "${!cities[@]}"; do
        IFS=' ' read -r city_name _ _ _ <<<"${cities[$option]}"
        rm -f "${IP_DIR}/${city_name}${IP_FILE_SUFFIX}" \
              "${IP_DIR}/${city_name}${VALID_IP_FILE_SUFFIX}" \
              "${SCRIPT_DIR}/${city_name}${SPEED_TEST_LOG_SUFFIX}"
    done
}

# --- 主处理函数 ---
process_city() {
     city=$1
     stream=$2
     channel_key=$3
     url_fofa=$4

    mkdir -p "${IP_DIR}"

     ipfile="${IP_DIR}/${city}${IP_FILE_SUFFIX}"
     validIP="${IP_DIR}/${city}${VALID_IP_FILE_SUFFIX}"
     template="${SCRIPT_DIR}/../multicastSource/${city}.txt"
     speed_log_file="${SCRIPT_DIR}/${city}${SPEED_TEST_LOG_SUFFIX}"

    # 1. 获取 Fofa IP 列表
    if ! get_fofa_ips "$city" "$url_fofa"; then
        failed_cities+=("$city")
        return
    fi

    # 2. 测试 IP 连通性
    if ! test_ip_connectivity_concurrent "$ipfile" "$validIP"; then
        failed_cities+=("$city")
        return
    fi

    # 3. 将当前在用 IP 加入测速队列
     ipinuse="$(grep -oPm 1 'http://\K[\d.]+:\d+' "$template")"
    if [[ -n "$ipinuse" ]]; then
        if ! grep -q "$ipinuse" "$validIP"; then
            sed -i "1i${ipinuse}" "$validIP"
            echo "现有 IP: ${ipinuse} 已加入 $validIP 测速队列。" | tee -a "$LOG_FILE"
        else
            echo "现有 IP: ${ipinuse} 已在测速队列中。" | tee -a "$LOG_FILE"
        fi
    else
        echo "当前模板文件 ${template} 中未找到现有 IP，直接测试新 IP。" | tee -a "$LOG_FILE"
    fi

    # 4. 对提取的有效 IP 进行测速
    if ! test_ip_speed_concurrent "$validIP" "$stream" "$city" "$speed_log_file"; then
        failed_cities+=("$city")
        return
    fi

    # 5. 只取前 10 个有效的 IP 进行排序和保存
     result_ip_file="${IP_DIR}/${city}${RESULT_IP_FILE_SUFFIX}"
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

    echo "测速日志 ${speed_log_file} 内容:" | tee -a "$LOG_FILE"
    cat "$speed_log_file" | tee -a "$LOG_FILE"
    echo "最佳 IP 结果 ${result_ip_file} 内容:" | tee -a "$LOG_FILE"
    cat "$result_ip_file" | tee -a "$LOG_FILE"

     best_ip=$(awk 'NR==1{print $1}' "$result_ip_file")
    echo "最佳 IP: $best_ip" | tee -a "$LOG_FILE"

    if [[ -z "$best_ip" ]]; then
        echo "当前无有效 IP，跳过更新 ${city}。" | tee -a "$LOG_FILE"
        failed_cities+=("$city")
        return
    fi

    # 6. 更新模板文件和生成 M3U
    sed -Ei "s|(https?://)[^/:]*(:[0-9]+)?|\1$best_ip|g" "$template"
    echo "$template 已更新！" | tee -a "$LOG_FILE"
    bash "${SCRIPT_DIR}/../rtp2m3u.sh" "$template"
    echo "$template m3u 已更新！" | tee -a "$LOG_FILE"

    cat "$template" >>"$DOMESTIC_CACHES_FILE"
    updated_cities+=("$city")
    printf " %24s: %s\n" "${city}" "${best_ip}" >>"$MSG_FILE"
}

# --- 主执行流程 ---

# 初始化文件
> "$DOMESTIC_CACHES_FILE"
> "$MSG_FILE"
> "$LOG_FILE"
echo "脚本开始执行: $(date)" | tee -a "$LOG_FILE"

# 创建必要目录
mkdir -p "$IP_DIR"

# 处理选项
if [ ${#city_choice[@]} -eq 1 ] && [ ${city_choice[0]} -eq 0 ]; then
    # 如果选择0，处理全部城市
    for option in "${!cities[@]}"; do
        IFS=' ' read -r city stream channel_key query <<<"${cities[$option]}"
         url_fofa="https://en.fofa.info/result?qbase64=$(echo "$query" | tr -d "'" | base64 -w 0)"
        process_city "$city" "$stream" "$channel_key" "$url_fofa"
    done
else
    # 处理指定的多个城市
    for option in "${city_choice[@]}"; do
        if [[ -n "${cities[$option]}" ]]; then
            IFS=' ' read -r city stream channel_key query <<<"${cities[$option]}"
             url_fofa="https://en.fofa.info/result?qbase64=$(echo "$query" | tr -d "'" | base64 -w 0)"
            process_city "$city" "$stream" "$channel_key" "$url_fofa"
        else
            echo "选择无法匹配：请检查输入 $option。" | tee -a "$LOG_FILE"
        fi
    done
done

# domestic.txt 频道处理
process_domestic_list() {
    echo "============= 开始处理频道列表 =============" | tee -a "$LOG_FILE"
    
    if [ ! -f "$DOMESTIC_CACHES_FILE" ]; then
        echo "错误：${DOMESTIC_CACHES_FILE} 不存在" | tee -a "$LOG_FILE"
        return 1
    fi

    if ! grep -q "http" "$DOMESTIC_CACHES_FILE" || [ ! -s "$DOMESTIC_CACHES_FILE" ]; then
        echo "警告：${DOMESTIC_CACHES_FILE} 无有效内容，跳过更新" | tee -a "$LOG_FILE"
        echo "无有效文件，不执行更新！" >> "$MSG_FILE"
        return 1
    fi

    local temp_file=$(mktemp)
    local temp_output=$(mktemp)
    
    grep -vP '购|購物|单音轨|画中画|购物|测试|精选|#genre#|https?-' "$DOMESTIC_CACHES_FILE" | \
    sed -e 's/CCTV\([^-]\)/CCTV-\1/g' \
        -e 's/[[:space:]]*\(高清\|HD\|\[高清\]\|\[超清\]\|\[HDR\]\)//g' > "$temp_file"

    echo "中央电视台,#genre#" > domestic.txt
    grep "CCTV" "$temp_file" >> domestic.txt

    echo "卫视频道,#genre#" >> domestic.txt
    grep "卫视" "$temp_file" | sort -t, -k1,1 >> domestic.txt

    echo "香港频道,#genre#" >> domestic.txt
    grep -iE '凤凰|星空|channel-?v' "$temp_file" >> domestic.txt
    echo "香港卫视,http://zhibo.hkstv.tv/livestream/mutfysrq/playlist.m3u8" >> domestic.txt
    echo "星光影视,http://ali.hlspull.yximgs.com/live/zxcvbnm9852.flv" >> domestic.txt

    echo "theTvApp,#genre#" >> domestic.txt
    [ -f "${SCRIPT_DIR}/../thetvapp/thetvapplist.txt" ] && cat "${SCRIPT_DIR}/../thetvapp/thetvapplist.txt" >> domestic.txt

    echo "moveOnJoy,#genre#" >> domestic.txt
    [ -f "${SCRIPT_DIR}/../MoveOnJoy.txt" ] && cat "${SCRIPT_DIR}/../MoveOnJoy.txt" >> domestic.txt

    echo "教育频道,#genre#" >> domestic.txt
    grep -iE '[^党员]教育|课堂|空中|学习|学堂|中教|科教' "$temp_file" | sort -V >> domestic.txt

    echo "动画频道,#genre#" >> domestic.txt
    grep -iE '动画|动漫|少儿|儿童|卡通|炫动|baby|disney|nick|boomerang|cartoon|discovery-?family' "$temp_file" | sort -V >> domestic.txt

    echo "其他频道,#genre#" >> domestic.txt
    grep -iEv 'CCTV|卫视|凤凰|星空|channel-?v|动画|动漫|少儿|儿童|卡通|炫动|baby|disney|nick|boomerang|cartoon|discovery-?family|[^党员]教育|课堂|空中|学习|学堂|中教|科教' "$temp_file" >> domestic.txt

    echo "#EXTM3U" > domestic.m3u
    [ -f "${SCRIPT_DIR}/../4gtv.txt" ] && grep -vE '^#EXTM3U$' "${SCRIPT_DIR}/../4gtv.txt" >> domestic.m3u
    grep -vE '^#EXTM3U$' domestic.txt >> domestic.m3u

    rm -f "$temp_file" "$temp_output"
    echo "频道列表处理完成" | tee -a "$LOG_FILE"
}

echo "============= 开始处理 domestic.txt 频道列表 =============" | tee -a "$LOG_FILE"
process_domestic_list
rm -f "$DOMESTIC_CACHES_FILE" "${SCRIPT_DIR}/tmp.list"

# --- 通知功能 ---
echo "============= 发送通知 =============" | tee -a "$LOG_FILE"
sed -i "1i\\
=========== 国内直播源 ===========\\
更新时间:$(TZ='Asia/Shanghai' date +%Y/%m/%d/%H:%M:%S)\\
" "$MSG_FILE"

send_notification() {
    local msg_file="$1"
    
    local msg_urlencode=$(urlencode "$(cat "$msg_file")")
    if ! curl -s "https://api.day.app/X7a24UtJyBYFHt5Fma7jpP/github_actions/${msg_urlencode}?isArchive=1"; then
        echo "Bark通知发送失败，尝试备用方式..." | tee -a "$LOG_FILE"
        
        local notify_file="${SCRIPT_DIR}/last_update_notify.txt"
        cp "$msg_file" "$notify_file"
    fi
}

printf "\n%s个省市数据已更新：\n" "${#updated_cities[@]}" >> "$MSG_FILE"
if [ ${#updated_cities[@]} -gt 0 ]; then
    printf " %s \n" "${updated_cities[@]}" | paste -sd ' | ' - >> "$MSG_FILE"
else
    echo " 无" >> "$MSG_FILE"
fi

printf "\n%s个省市数据未更新: \n" "${#failed_cities[@]}" >> "$MSG_FILE"
if [ ${#failed_cities[@]} -gt 0 ]; then
    printf " %s \n" "${failed_cities[@]}" | paste -sd ' | ' - >> "$MSG_FILE"
else
    echo " 无" >> "$MSG_FILE"
fi

send_notification "$MSG_FILE"
rm -f "$MSG_FILE"

echo "脚本执行完毕。" | tee -a "$LOG_FILE"
cleanup_temp_files
