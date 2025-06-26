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
    # ... 其他城市配置保持不变 ...
)

# --- 文件和目录定义 ---
IP_DIR="${SCRIPT_DIR}/ip"
FOFA_SEARCH_RESULT_HTML="fofa_search_result.html"
IP_FILE_SUFFIX="_ip.txt"
VALID_IP_FILE_SUFFIX="_validIP.txt"
SPEED_TEST_LOG_SUFFIX="_speedtest.log"
RESULT_IP_FILE_SUFFIX="_result.txt"
DOMESTIC_CACHES_FILE="${SCRIPT_DIR}/domestic_caches.txt"  # 修正拼写错误：domestic -> domestic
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
    local old_lang=$LANG
    LANG=C
    local old_lc_collate=$LC_COLLATE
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

# 函数：获取 Fofa IP 列表
get_fofa_ips() {
    local city=$1
    local url_fofa=$2
    local ipfile="${IP_DIR}/${city}${IP_FILE_SUFFIX}"
    local fofa_html="${IP_DIR}/${FOFA_SEARCH_RESULT_HTML}"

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
        local error_message=$(grep -oP '<p class="error-text"[^>]*>.*?</p>' "$fofa_html" | sed -n 's/<[^>]*>//gp')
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
    echo "-------------------------" | tee -a "$LOG_FILE"
    cat "$ipfile" | tee -a "$LOG_FILE"
    return 0
}

# 函数：并发测试 IP 连通性 (使用 nc)
test_ip_connectivity_concurrent() {
    local ip_input_file=$1
    local valid_ip_output_file=$2
    local MAX_PROCS=20

    echo "============= 开始并发测试 IP 连通性 (nc) ===============" | tee -a "$LOG_FILE"
    rm -f "$valid_ip_output_file"

    local fifo="/tmp/$$.fifo"
    mkfifo "$fifo"
    exec 3<>"$fifo"
    rm -f "$fifo"

    for ((i = 0; i < MAX_PROCS; i++)); do
        echo
    done >&3

    while IFS= read -r ip; do
        read -u 3
        {
            local tmp_ip="${ip//:/ }"
            local output=$(nc -w 1 -v -z $tmp_ip 2>&1)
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
    local valid_ip_input_file=$1
    local stream_path=$2
    local city=$3
    local speed_log_file=$4
    local MAX_PROCS=$(nproc)

    echo "============= 检索到有效 IP, 开始并发测速 (curl) ===============" | tee -a "$LOG_FILE"
    rm -f "$speed_log_file"

    local fifo="/tmp/$$.fifo"
    mkfifo "$fifo"
    exec 3<>"$fifo"
    rm -f "$fifo"

    for ((i = 0; i < MAX_PROCS; i++)); do
        echo
    done >&3

    local i=0
    local linescount=$(wc -l <"$valid_ip_input_file")
    
    while IFS= read -r ip; do
        read -u 3
        {
            i=$((i + 1))
            local url="http://$ip/$stream_path"
            local start_time=$(date +%s.%N)
            local speed_bytes=$(curl -s -o /dev/null --connect-timeout 3 --max-time 10 -w "%{speed_download}" "$url")
            local end_time=$(date +%s.%N)
            local elapsed=$(echo "$end_time - $start_time" | bc -l)
            local speed_display=""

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
    local city=$1
    local stream=$2
    local channel_key=$3
    local url_fofa=$4

    mkdir -p "${IP_DIR}"

    local ipfile="${IP_DIR}/${city}${IP_FILE_SUFFIX}"
    local validIP="${IP_DIR}/${city}${VALID_IP_FILE_SUFFIX}"
    local template="${SCRIPT_DIR}/../multicastSource/${city}.txt"
    local speed_log_file="${SCRIPT_DIR}/${city}${SPEED_TEST_LOG_SUFFIX}"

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
    local ipinuse="$(grep -oPm1 'http://\K[\d.]+:\d+' "$template")"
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
    local result_ip_file="${IP_DIR}/${city}${RESULT_IP_FILE_SUFFIX}"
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

    local best_ip=$(awk 'NR==1{print $1}' "$result_ip_file")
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
        local url_fofa="https://en.fofa.info/result?qbase64=$(echo "$query" | tr -d "'" | base64 -w 0)"
        process_city "$city" "$stream" "$channel_key" "$url_fofa"
    done
else
    # 处理指定的多个城市
    for option in "${city_choice[@]}"; do
        if [[ -n "${cities[$option]}" ]]; then
            IFS=' ' read -r city stream channel_key query <<<"${cities[$option]}"
            local url_fofa="https://en.fofa.info/result?qbase64=$(echo "$query" | tr -d "'" | base64 -w 0)"
            process_city "$city" "$stream" "$channel_key" "$url_fofa"
        else
            echo "选择无法匹配：请检查输入 $option。" | tee -a "$LOG_FILE"
        fi
    done
fi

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
