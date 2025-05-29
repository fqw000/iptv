#!/bin/bash
set -e # 遇到错误时立即退出
set -x # 调试模式，打印执行的命令 (生产环境请注释掉此行)

# --- 全局配置 ---
# city_choice=(0) # 执行全部
city_choice=(2 7 32) # 指定多个选项时使用

# 定义城市参数
# 格式：[索引]="城市英文名 流路径 Fofa查询字符串"
# 注意：这里的流路径和Fofa查询字符串需要根据实际情况调整，以匹配foodieguide.com的搜索逻辑
declare -A cities
cities=(
    [1]="AnHui_telecom rtp/238.1.78.166:7200 'udpxy && country=\"CN\" && region=\"Anhui\" && org=\"Chinanet\" && protocol=\"http\"'"
    [2]="BeiJing_unicom rtp/239.3.1.129:8008 'udpxy && country=\"CN\" && region=\"Beijing\" && org=\"China Unicom Beijing Province Network\" && protocol=\"http\"'"
    [3]="ChongQing_telecom rtp/235.254.196.249:1268 'udpxy && country=\"CN\" && region=\"Chongqing\" && org=\"Chinanet\" && protocol=\"http\"'"
    [4]="ChongQing_unicom udp/225.0.4.188:7980 'udpxy && country=\"CN\" && region=\"Chongqing\" && org=\"CHINA UNICOM China169 Backbone\" && protocol=\"http\"'"
    [5]="FuJian_telecom rtp/239.61.3.4:9542 'udpxy && country=\"CN\" && region=\"Fujian\" && org=\"Chinanet\" && protocol=\"http\"'"
    [6]="GanSu_telecom udp/239.255.30.250:8231 'udpxy && country=\"CN\" && region=\"Gansu\" && org=\"Chinanet\" && protocol=\"http\"'"
    [7]="GuangDong_mobile udp/239.77.1.19:5146 'udpxy && country=\"CN\" && region=\"Guangdong\" && org=\"Chinanet\" && protocol=\"http\"'"
    [8]="GuangDong_telecom udp/239.77.1.19:5146 'udpxy && country=\"CN\" && region=\"Guangdong\" && org=\"Chinanet\" && protocol=\"http\"'"
    [9]="GuangDong_unicom hls/80/index.m3u8 'udpxy && country=\"CN\" && region=\"Guangdong\" && org=\"CHINA UNICOM China169 Backbone\" && protocol=\"http\"'"
    [10]="GuangXi_telecom udp/239.81.0.107:4056 'udpxy && country=\"CN\" && region=\"Guangxi\" && org=\"Chinanet\" && protocol=\"http\"'"
    [11]="HaiNan_telecom rtp/239.253.64.14:5140 'udpxy && country=\"CN\" && region=\"Hainan\" && org=\"Chinanet\" && protocol=\"http\"'"
    [12]="HeBei_telecom rtp/239.254.200.45:8008 'udpxy && country=\"CN\" && region=\"Hebei\" && org=\"Chinanet\" && protocol=\"http\"'"
    [13]="HeBei_unicom rtp/239.253.92.154:6011 'udpxy && country=\"CN\" && region=\"Hebei\" && org=\"CHINA UNICOM China169 Backbone\" && protocol=\"http\"'"
    [14]="HeiLongJiang_telecom udp/229.58.190.14:5000 'udpxy && country=\"CN\" && region=\"HeiLongJiang\" && org=\"Chinanet\" && protocol=\"http\"'"
    [15]="HeNan_mobile rtp/225.1.4.98:1127 'udpxy && country=\"CN\" && region=\"Henan\" && org=\"Chinanet\" && protocol=\"http\"'"
    [16]="HeNan_mobile_2 rtp/239.16.20.21:10210 'udpxy && country=\"CN\" && region=\"Henan\" && org=\"Chinanet\" && protocol=\"http\"'"
    [17]="HeNan_telecom rtp/239.16.20.21:10210 'udpxy && country=\"CN\" && region=\"Henan\" && org=\"Chinanet\" && protocol=\"http\"'"
    [18]="HeNan_unicom rtp/225.1.4.98:1127 'udpxy && country=\"CN\" && region=\"Henan\" && org=\"CHINA UNICOM China169 Backbone\" && protocol=\"http\"'"
    [19]="HuBei_telecom rtp/239.69.1.40:9880 'udpxy && country=\"CN\" && region=\"Hubei\" && org=\"Chinanet\" && protocol=\"http\"'"
    [20]="HuNan_telecom udp/239.76.245.115:1234 'udpxy && country=\"CN\" && region=\"Hunan\" && org=\"Chinanet\" && protocol=\"http\"'"
    [21]="JiangSu_telecom rtp/239.49.8.107:8000 'udpxy && country=\"CN\" && region=\"Jiangsu\" && org=\"Chinanet\" && protocol=\"http\"'"
    [22]="JiangXi_telecom udp/239.252.220.63:5140 'udpxy && country=\"CN\" && region=\"Jiangxi\" && org=\"Chinanet\" && protocol=\"http\"'"
    [23]="JiLin_telecom hls/1/index.m3u8 'udpxy && country=\"CN\" && region=\"Jilin\" && org=\"Chinanet\" && protocol=\"http\"'"
    [24]="LiaoNing_unicom rtp/232.0.0.126:1234 'udpxy && country=\"CN\" && region=\"Liaoning\" && org=\"CHINA UNICOM China169 Backbone\" && protocol=\"http\"'"
    [25]="NeiMengGu_telecom udp/239.29.0.2:5000 'udpxy && country=\"CN\" && region=\"NeiMengGu\" && org=\"Chinanet\" && protocol=\"http\"'"
    [26]="QingHai_unicom udp/239.120.1.64:8332 'udpxy && country=\"CN\" && region=\"Qinghai\" && org=\"CHINA UNICOM China169 Backbone\" && protocol=\"http\"'"
    [27]="ShanDong_unicom udp/239.253.254.77:8000 'udpxy && country=\"CN\" && region=\"Shandong\" && org=\"CHINA UNICOM China169 Backbone\" && protocol=\"http\"'"
    [28]="ShangHai_telecom udp/239.45.3.209:5140 'udpxy && country=\"CN\" && region=\"Shanghai\" && org=\"Chinanet\" && protocol=\"http\"'"
    [29]="ShaanXi_telecom rtp/239.112.205.59:5140 'udpxy && country=\"CN\" && region=\"Shaanxi\" && org=\"Chinanet\" && protocol=\"http\"'"
    [30]="ShanXi_telecom udp/239.1.1.7:8007 'udpxy && country=\"CN\" && region=\"Shanxi\" && org=\"Chinanet\" && protocol=\"http\"'"
    [31]="ShanXi_unicom rtp/226.0.2.235:9792 'udpxy && country=\"CN\" && region=\"Shanxi\" && org=\"CHINA UNICOM China169 Backbone\" && protocol=\"http\"'"
    [32]="SiChuan_telecom udp/239.93.0.169:5140 'udpxy && country=\"CN\" && region=\"Sichuan\" && org=\"Chinanet\" && protocol=\"http\"'"
    [33]="SiChuan_unicom udp/239.93.0.169:5140 'udpxy && country=\"CN\" && region=\"Sichuan\" && org=\"CHINA UNICOM China169 Backbone\" && protocol=\"http\"'"
    [34]="TianJin_unicom udp/225.1.1.111:5002 'udpxy && country=\"CN\" && region=\"Tianjin\" && org=\"CHINA UNICOM China169 Backbone\" && protocol=\"http\"'"
    [35]="XinJiang_telecom udp/238.125.3.12:5140 'udpxy && country=\"CN\" && region=\"Xinjiang\" && org=\"Chinanet\" && protocol=\"http\"'"
    [36]="YunNan_telecom udp/239.200.200.178:8884 'udpxy && country=\"CN\" && region=\"Yunnan\" && org=\"Chinanet\" && protocol=\"http\"'"
    [37]="ZheJiang_telecom udp/233.50.201.100:5140 'udpxy && country=\"CN\" && region=\"Zhejiang\" && org=\"Chinanet\" && protocol=\"http\"'"
)

# --- 文件和目录定义 ---
IP_DIR="./ip"
FOFA_SEARCH_RESULT_HTML="${IP_DIR}/fofa_search_result.html" # 统一临时文件名，并放在IP_DIR下
IP_FILE_SUFFIX="_ip.txt"
VALID_IP_FILE_SUFFIX="_validIP.txt"
SPEED_TEST_LOG_SUFFIX="_speedtest.log"
RESULT_IP_FILE_SUFFIX="_result.txt"
DOMESTIC_CACHES_FILE="domestic_caches.txt"
MSG_FILE="msg.txt"

# Fofa Cookie，可能需要定期更新。请确保此Cookie有效，否则Fofa数据将无法获取。
FOFA_COOKIE="befor_router=; isRedirectLang=1; is_mobile=pc; baseShowChange=false; viewOneHundredData=false; __fcd=X2E8CZ9FXFR1NI0BADA621EF2EC2E8D7"

# foodieguide.com 相关 URL
FOODIEGUIDE_HOTEL_IPTV_URL="http://www.foodieguide.com/iptvsearch/hoteliptv.php"
FOODIEGUIDE_ALLLLIST_URL="http://www.foodieguide.com/iptvsearch/allllist.php"

# 全局日志文件（在脚本开始时清空一次，并在整个脚本运行期间累积）
GLOBAL_SUMMARY_LOG="global_summary.log"
GLOBAL_YT_DLP_LOG="global_yt_dlp.log"
GLOBAL_CURL_LOG="global_curl.log"

# --- 初始化全局状态变量 ---
updated_cities=()
failed_cities=()

# --- 辅助函数 ---

# 函数：URL 编码 (只定义一次)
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
# 参数: $1 - 城市名, $2 - Fofa 查询 URL
get_fofa_ips() {
    local city_name=$1
    local fofa_query_url=$2
    local ip_output_file="${IP_DIR}/${city_name}${IP_FILE_SUFFIX}"

    echo "=============== fofa查找 ${city_name} 当前可用ip =================" | tee -a "$GLOBAL_SUMMARY_LOG"
    # 使用 -s 静默模式，-L 跟踪重定向
    if ! curl -s -L -o "$FOFA_SEARCH_RESULT_HTML" "$fofa_query_url" -H "Cookie: ${FOFA_COOKIE}"; then
        echo "错误：curl 无法获取 ${city_name} fofa数据。" | tee -a "$GLOBAL_SUMMARY_LOG"
        return 1
    fi

    if [[ ! -s "$FOFA_SEARCH_RESULT_HTML" ]]; then
        echo "错误：Fofa 返回内容为空，无法获取 ${city_name} fofa数据。" | tee -a "$GLOBAL_SUMMARY_LOG"
        return 1
    fi

    # 检查文件内容是否包含 errorPage
    if grep -q "errorPage" "$FOFA_SEARCH_RESULT_HTML"; then
        local error_message=$(grep -oP '<p class="error-text"[^>]*>.*?</p>' "$FOFA_SEARCH_RESULT_HTML" | sed -n 's/<[^>]*>//gp')
        if [[ -z "$error_message" ]]; then
            error_message="未知错误"
        fi
        echo "错误：${city_name} fofa数据包含错误信息: ${error_message}" | tee -a "$GLOBAL_SUMMARY_LOG"
        return 1
    fi

    grep -oE '[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+:[0-9]+' "$FOFA_SEARCH_RESULT_HTML" | sort -u >"$ip_output_file"
    
    if [ ! -s "$ip_output_file" ]; then
        echo "警告：未从 Fofa 页面提取到任何 IP 地址，请检查 Fofa Cookie 或查询条件。" | tee -a "$GLOBAL_SUMMARY_LOG"
        return 1
    fi

    echo "ip提取完成。$ip_output_file" | tee -a "$GLOBAL_SUMMARY_LOG"
    echo "-------------------------" | tee -a "$GLOBAL_SUMMARY_LOG"
    cat "$ip_output_file" | tee -a "$GLOBAL_SUMMARY_LOG"
    return 0
}

# 函数：并发测试 IP 连通性 (使用 nc)
# 参数: $1 - 原始 IP 文件, $2 - 有效 IP 输出文件
test_ip_connectivity_concurrent() {
    local ip_input_file=$1
    local valid_ip_output_file=$2
    local MAX_PROCS=20 # 设置最大并发数，可以根据系统性能调整

    echo "============= 开始并发测试 IP 连通性 (nc) ===============" | tee -a "$GLOBAL_SUMMARY_LOG"
    rm -f "$valid_ip_output_file" # 清空旧的有效 IP 文件

    # 创建一个用于控制并发的管道
    local fifo="/tmp/$$.fifo"
    mkfifo "$fifo"
    exec 3<>"$fifo"
    rm -f "$fifo"

    # 初始化管道中并发槽位数量
    for ((i = 0; i < MAX_PROCS; i++)); do
        echo
    done >&3

    # 并发处理每个IP
    while IFS= read -r ip; do
        read -u 3 # 从并发槽位中取出一个令牌
        {
            local tmp_ip="${ip//:/ }" # 提取 IP 和端口
            local output=$(nc -w 1 -v -z $tmp_ip 2>&1)
            if [[ "$output" == *"succeeded"* ]]; then
                echo "$ip" >>"$valid_ip_output_file"
            fi
            echo >&3 # 完成后归还一个令牌
        } &
    done <"$ip_input_file"
    wait # 等待所有后台进程完成
    exec 3>&- # 关闭管道

    if [ ! -s "$valid_ip_output_file" ]; then
        echo "当前无可用的 IP，请稍候重试。" | tee -a "$GLOBAL_SUMMARY_LOG"
        return 1
    fi
    echo "连通性测试完成，有效 IP 数量: $(wc -l <"$valid_ip_output_file")" | tee -a "$GLOBAL_SUMMARY_LOG"
    return 0
}

# 函数：获取 foodieguide.com 上的有效 URL
# 参数: $1 - IP:Port, $2 - 临时输出文件
get_valid_foodieguide_url() {
    local ip_port=$1
    local output_file=$2
    local full_url="http://${ip_port}" # 假设allllist.php的s参数需要完整的IP:Port
    
    # 清空临时文件
    : > "$output_file"

    curl -X GET "${FOODIEGUIDE_ALLLLIST_URL}" \
        -G \
        --data-urlencode "s=${full_url}" \
        --data-urlencode "y=y" \
        --compressed \
        --connect-timeout 5 \
        --max-time 15 \
        -o "$output_file" 2>>"$GLOBAL_CURL_LOG" # 将curl日志输出到全局日志

    if grep -q '暂时失效' "$output_file"; then
        echo "地址 ${ip_port} 暂时失效" | tee -a "$GLOBAL_SUMMARY_LOG"
        return 1
    else
        echo "地址 ${ip_port} 有效" | tee -a "$GLOBAL_SUMMARY_LOG"
        return 0
    fi
}

# 函数：并发测试 IP 速度 (使用 yt-dlp)
# 参数: $1 - 有效 IP 输入文件, $2 - 流路径, $3 - 城市名, $4 - 测速日志输出文件
test_ip_speed_concurrent_yt_dlp() {
    local valid_ip_input_file=$1
    local stream_path=$2
    local city_name=$3
    local speed_log_file="${city_name}${SPEED_TEST_LOG_SUFFIX}" # 每个城市独立的测速日志文件
    local MAX_PROCS=5 # 设置最大并发数，yt-dlp可能更耗资源，适当调低

    echo "============= 检索到有效 IP, 开始并发测速 (yt-dlp) ===============" | tee -a "$GLOBAL_SUMMARY_LOG"
    rm -f "$speed_log_file" # 清空旧的测速日志

    local fifo="/tmp/$$.fifo.speed" # 使用不同的fifo名称
    mkfifo "$fifo"
    exec 4<>"$fifo" # 使用文件描述符4
    rm -f "$fifo"

    for ((i = 0; i < MAX_PROCS; i++)); do
        echo
    done >&4

    local i=0
    local linescount=$(wc -l <"$valid_ip_input_file")
    
    while IFS= read -r ip_port; do
        read -u 4 # 从并发槽位中取出一个令牌
        {
            i=$((i + 1))
            local full_stream_url="http://${ip_port}/${stream_path}"
            local temp_output_ts="/tmp/output_${RANDOM}.ts" # 唯一的临时输出文件
            local temp_yt_log="/tmp/yt_${RANDOM}.log" # 唯一的yt-dlp临时日志

            echo "[第 ${i}/${linescount} 个]: ${ip_port}" | tee -a "$GLOBAL_SUMMARY_LOG"

            # 运行 yt-dlp，捕获其所有输出
            local output=$(timeout 40 yt-dlp --ignore-config --no-cache-dir --output "$temp_output_ts" \
                            --download-archive /dev/null --external-downloader ffmpeg \
                            --external-downloader-args "ffmpeg:-t 5" "${full_stream_url}" 2>&1)
            
            echo "${output}" >>"$GLOBAL_YT_DLP_LOG" # 追加到全局yt-dlp日志
            echo "${output}" >"$temp_yt_log" # 保存到临时文件进行分析

            # 检查下载是否成功（yt-dlp会输出下载进度百分比）
            if ! grep -qE "^\s?\[download\]\s+[0-9]+%" "$temp_yt_log"; then
                echo "下载失败: ${ip_port}" | tee -a "$GLOBAL_SUMMARY_LOG"
                echo "下载失败: ${ip_port}" >>"$speed_log_file"
            elif [ -s "$temp_output_ts" ]; then # 检查文件是否存在且大小合理
                # 提取下载速度信息 (例如 "1.23MiB/s" 或 "456KiB/s")
                local speed_line=$(grep -oP '\[download\]\s+\d+\.?\d*(MiB|KiB|B)/s' "$temp_yt_log" | tail -n 1)
                local speed_value=$(echo "$speed_line" | grep -oP '\d+\.?\d*(MiB|KiB|B)/s' | head -n 1)

                if [[ -n "$speed_value" ]]; then
                    echo "连接质量: ${speed_line}" | tee -a "$GLOBAL_SUMMARY_LOG"
                    echo "${ip_port} ${speed_value}" >>"$speed_log_file"
                else
                    echo "测速成功，但未提取到速度信息: ${ip_port}" | tee -a "$GLOBAL_SUMMARY_LOG"
                    echo "${ip_port} 0B/s" >>"$speed_log_file" # 记录为0B/s
                fi
            else
                echo "测速失败 (无输出文件): ${ip_port}" | tee -a "$GLOBAL_SUMMARY_LOG"
                echo "测速失败: ${ip_port}" >>"$speed_log_file"
            fi

            # 清理本次测速的临时文件
            rm -f "$temp_output_ts" "$temp_yt_log"
            echo >&4 # 完成后归还一个令牌
        } &
    done <"$valid_ip_input_file"
    wait # 等待所有后台进程完成
    exec 4>&- # 关闭管道

    if [ ! -s "$speed_log_file" ]; then
        echo "警告：未生成任何测速结果。" | tee -a "$GLOBAL_SUMMARY_LOG"
        return 1
    fi
    echo "测速完成。" | tee -a "$GLOBAL_SUMMARY_LOG"
    return 0
}

# 函数：清理临时文件 (保留 _result.txt)
cleanup_temp_files() {
    rm -f "$FOFA_SEARCH_RESULT_HTML" "/tmp/$$.fifo" "/tmp/$$.fifo.speed"
    # 清理所有城市相关的临时文件，但保留 _result.txt
    for option in "${!cities[@]}"; do
        IFS=' ' read -r city_name _ _ <<<"${cities[$option]}" # 修正IFS读取
        rm -f "${IP_DIR}/${city_name}${IP_FILE_SUFFIX}" \
              "${IP_DIR}/${city_name}${VALID_IP_FILE_SUFFIX}" \
              "${city_name}${SPEED_TEST_LOG_SUFFIX}"
              # 移除了对 ${IP_DIR}/${city_name}${RESULT_IP_FILE_SUFFIX} 的清理
    done
}

# --- 主处理函数 ---
# 参数: $1 - 城市名, $2 - 流路径, $3 - Fofa查询字符串
process_city() {
    local city_name=$1
    local stream_path=$2
    local fofa_query_string=$3

    mkdir -p "${IP_DIR}" # 确保 IP 目录存在

    local ip_list_file="${IP_DIR}/${city_name}${IP_FILE_SUFFIX}"
    local valid_ip_connectivity_file="${IP_DIR}/${city_name}${VALID_IP_FILE_SUFFIX}"
    local best_ip_result_file="${IP_DIR}/${city_name}${RESULT_IP_FILE_SUFFIX}"
    local city_template_file="../multicastSource/${city_name}.txt"
    local temp_foodieguide_response_file="${IP_DIR}/foodieguide_response_${city_name}.html" # 每个城市独立的临时文件

    # 1. 获取 Fofa IP 列表
    # 将 Fofa 查询字符串进行 base64 编码
    local encoded_fofa_query=$(echo "$fofa_query_string" | tr -d "'" | base64 -w 0)
    local fofa_url="https://en.fofa.info/result?qbase64=${encoded_fofa_query}"

    if ! get_fofa_ips "$city_name" "$fofa_url"; then
        failed_cities+=("$city_name")
        return # 跳过当前城市
    fi

    # 2. 遍历 IP 地址并测试连通性 (并发)
    if ! test_ip_connectivity_concurrent "$ip_list_file" "$valid_ip_connectivity_file"; then
        failed_cities+=("$city_name")
        return # 跳过当前城市
    fi

    # 3. 将当前在用 IP 加入测速队列，防止被负更新
    local existing_ip_in_template="$(grep -oPm 1 'http://\K[\d.]+:\d+' "$city_template_file" 2>/dev/null)"
    if [[ -n "$existing_ip_in_template" ]]; then
        if ! grep -q "$existing_ip_in_template" "$valid_ip_connectivity_file"; then
            sed -i "1i${existing_ip_in_template}" "$valid_ip_connectivity_file"
            echo "现有 IP: ${existing_ip_in_template} 已加入 ${valid_ip_connectivity_file} 测速队列。" | tee -a "$GLOBAL_SUMMARY_LOG"
        else
            echo "现有 IP: ${existing_ip_in_template} 已在测速队列中。" | tee -a "$GLOBAL_SUMMARY_LOG"
        fi
    else
        echo "当前模板文件 ${city_template_file} 中未找到现有 IP，直接测试新 IP。" | tee -a "$GLOBAL_SUMMARY_LOG"
    fi

    # 4. 对提取的有效 IP 进行测速 (并发)
    if ! test_ip_speed_concurrent_yt_dlp "$valid_ip_connectivity_file" "$stream_path" "$city_name"; then
        failed_cities+=("$city_name")
        return # 跳过当前城市
    fi

    # 5. 只取前 10 个有效的 IP 进行排序和保存
    local city_speed_log_file="${city_name}${SPEED_TEST_LOG_SUFFIX}"
    # 统一单位到 Bytes/s 进行排序，然后转换回 MiB/s 或 KiB/s 显示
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
            speed_bytes = speed_str; # Assume B/s if no unit
        }
        print speed_bytes " " ip;
    }' "$city_speed_log_file" | sort -nr | awk '{
        ip = $2; speed_bytes = $1;
        if (speed_bytes >= 1048576) {
            speed_display = sprintf("%.2fMiB/s", speed_bytes / 1048576);
        } else if (speed_bytes >= 1024) {
            speed_display = sprintf("%.2fKiB/s", speed_bytes / 1024);
        } else {
            speed_display = sprintf("%dB/s", speed_bytes);
        }
        print ip " " speed_display;
    }' | uniq | head -n 10 >"$best_ip_result_file"

    echo "测速日志 ${city_speed_log_file} 内容:" | tee -a "$GLOBAL_SUMMARY_LOG"
    cat "$city_speed_log_file" | tee -a "$GLOBAL_SUMMARY_LOG"
    echo "最佳 IP 结果 ${best_ip_result_file} 内容:" | tee -a "$GLOBAL_SUMMARY_LOG"
    cat "$best_ip_result_file" | tee -a "$GLOBAL_SUMMARY_LOG"

    local best_ip_port=$(awk 'NR==1{print $1}' "$best_ip_result_file")
    echo "最佳 IP: $best_ip_port" | tee -a "$GLOBAL_SUMMARY_LOG"

    if [[ -z "$best_ip_port" ]]; then
        echo "当前无有效 IP，跳过更新 ${city_name}。" | tee -a "$GLOBAL_SUMMARY_LOG"
        failed_cities+=("$city_name")
        return
    fi

    # 6. 更新模板文件和生成 M3U
    # 确保 output 目录存在
    mkdir -p "../output"
    local output_file_pattern="../output/${city_name}_NUM.txt" # 最终输出文件模式
    local current_output_file_temp="${city_name}_temp_output.txt" # 临时文件用于收集频道列表

    # 获取 best_ip_port 对应的直播源列表
    echo "${best_ip_port} 源列表获取中 " | tee -a "$GLOBAL_SUMMARY_LOG"
    if ! get_valid_foodieguide_url "$best_ip_port" "$temp_foodieguide_response_file"; then
        echo "错误：无法从 ${best_ip_port} 获取有效源列表，跳过 ${city_name}。" | tee -a "$GLOBAL_SUMMARY_LOG"
        failed_cities+=("$city_name")
        return
    fi

    # 提取频道名称和 m3u8 链接到临时文件
    grep -oP '^\s*<div style="float: left;"[^>]*>\K[^<]*(?=</div>)|\s\Khttps?[^<]*' "$temp_foodieguide_response_file" |
        awk '{
        if ($0 ~ /http/) {
            gsub(/ /, "", $0);
            if (channel != "") {
                print channel "," $0;
            }
        } else {
            channel=$0;
        }
    }' >"$current_output_file_temp"

    # 检查临时输出文件是否有效
    if [ ! -s "$current_output_file_temp" ]; then
        echo "警告：未从 ${best_ip_port} 找到任何频道列表，跳过 ${city_name}。" | tee -a "$GLOBAL_SUMMARY_LOG"
        failed_cities+=("$city_name")
        rm -f "$current_output_file_temp" # 清理临时文件
        return
    fi

    # 清除旧的输出文件（如果有）
    find "../output" -maxdepth 1 -type f -name "${city_name}_*.txt" -delete

    # 添加头部并重命名最终文件
    sed -i "1i ${city_name},#genre#" "$current_output_file_temp"
    local line_count_output=$(($(wc -l < "$current_output_file_temp") - 1))
    local final_output_file="${output_file_pattern//NUM/$line_count_output}"
    mv "$current_output_file_temp" "$final_output_file"

    echo "$final_output_file 已经更新完成" | tee -a "$GLOBAL_SUMMARY_LOG"

    # 更新模板文件 (这里是更新 multicastSource 下的模板文件，而不是 output 目录下的)
    # 假设模板文件中的 IP 地址是 http://IP:PORT/stream_path 格式
    sed -Ei "s|(https?://)[^/:]*(:[0-9]+)?|\1$best_ip_port|g" "$city_template_file"
    echo "$city_template_file 已更新！" | tee -a "$GLOBAL_SUMMARY_LOG"

    bash ../rtp2m3u.sh "$final_output_file" # 假设 rtp2m3u.sh 存在且功能正常，处理的是 output 文件
    echo "${city_name}_${line_count_output}.m3u 已经更新完成 " | tee -a "$GLOBAL_SUMMARY_LOG"

    # 将更新后的模板内容追加到 domestic_caches.txt
    cat "$city_template_file" >>"$DOMESTIC_CACHES_FILE"
    updated_cities+=("$city_name")
    printf "%27s: %s\n" "${city_name}" "${best_ip_port}" >> "$MSG_FILE"

    echo "==== ${city_name} 处理完成 ====" | tee -a "$GLOBAL_SUMMARY_LOG"
    rm -f "$temp_foodieguide_response_file" # 清理当前城市的foodieguide响应临时文件
}

# --- 主执行流程 ---

# 初始化全局日志文件和消息文件
> "$GLOBAL_SUMMARY_LOG"
> "$GLOBAL_YT_DLP_LOG"
> "$GLOBAL_CURL_LOG"
> "$DOMESTIC_CACHES_FILE" # 每次运行清空，确保只包含本次更新的有效数据
> "$MSG_FILE"

# 确保 IP 目录存在
mkdir -p "${IP_DIR}"

# 处理选项
if [ ${#city_choice[@]} -eq 1 ] && [ ${city_choice[0]} -eq 0 ]; then
    # 如果选择0，处理全部城市
    for option_index in "${!cities[@]}"; do
        IFS=' ' read -r city_name stream_path fofa_query_string <<<"${cities[$option_index]}"
        process_city "$city_name" "$stream_path" "$fofa_query_string"
    done
else
    # 处理指定的多个城市
    for option_index in "${city_choice[@]}"; do
        if [[ -n "${cities[$option_index]}" ]]; then
            IFS=' ' read -r city_name stream_path fofa_query_string <<<"${cities[$option_index]}"
            process_city "$city_name" "$stream_path" "$fofa_query_string"
        else
            echo "警告：选择无法匹配：请检查输入 $option_index。" | tee -a "$GLOBAL_SUMMARY_LOG"
        fi
    done
fi

# domestic.txt 频道处理
echo "============= 开始处理 domestic.txt 频道列表 =============" | tee -a "$GLOBAL_SUMMARY_LOG"
# 只有当 domestic_caches.txt 包含有效 http 链接时才更新 domestic.txt
if grep -q "http" "$DOMESTIC_CACHES_FILE" && [ -s "$DOMESTIC_CACHES_FILE" ]; then
    # 确保文件更新了以后，复制一个用来共享
    # 假设 ../multicastSource/BeiJing_unicom_145.m3u 是一个有效的 M3U 文件
    cat ../multicastSource/BeiJing_unicom_145.m3u > ../rtp.m3u 2>/dev/null || echo "警告: 无法复制 BeiJing_unicom_145.m3u 到 rtp.m3u" | tee -a "$GLOBAL_SUMMARY_LOG"

    # 对 domestic_caches.txt 进行处理，生成最终的 domestic.txt
    cat "$DOMESTIC_CACHES_FILE" > domestic.txt
    # 过滤和格式化
    grep -vP '购|購物|单音轨|画中画|购物|测试|精选|#genre#|https?-' domestic.txt | \
    sed 's/CCTV\([^-]\)/CCTV-\1/g' | \
    sed -E 's/[[:space:]]*(高清|HD|\[高清\]|\[超清\]|\[HDR\])//g' | \
    awk -F, '!seen[$1]++' | sort -t, -k1,1 -V >tmp.list

    # 异常处理
    sed -i '/＋/d; /CCTV-4 中文国际 欧洲/d; /CCTV-4 中文国际 美洲/d; /CCTV-4欧洲/d; /CCTV-4美洲/d; /CCTV-16 奥林匹克/d' tmp.list

    # 确保所有分类都追加到 output.list
    echo '中央电视台,#genre#' > output.list
    grep 'CCTV' tmp.list >> output.list

    echo '卫视频道,#genre#' >> output.list
    grep '卫视' tmp.list | sort -t, -k1,1 >> output.list

    echo '香港,#genre#' >> output.list
    grep -iE '凤凰|星空|channel-?v' tmp.list >> output.list
    echo '香港卫视,http://zhibo.hkstv.tv/livestream/mutfysrq/playlist.m3u8' >> output.list

    # /gangaotai 目前抓取的数据质量太差，还需要调整
    # echo '港澳台,#genre#' >> output.list
    # grep -v '#genre#' ../output/hongkong_gat_*.txt >> output.list
    # grep -v '#genre#' ../output/taiwan_gat_*.txt >> output.list
    # grep -v '#genre#' ../output/macau_gat_*.txt >> output.list

    echo 'theTvApp,#genre#' >> output.list
    cat '../thetvapp/thetvapplist.txt' >> output.list

    echo 'moveOnJoy,#genre#' >> output.list
    cat '../MoveOnJoy.txt' >> output.list

    echo '其他频道,#genre#' >> output.list
    grep -iEv 'CCTV|卫视|凤凰|星空|channel-?v|动画|动漫|少儿|儿童|卡通|炫动|baby|disney|nick|boomerang|cartoon|discovery-?family|[^党员]教育|课堂|空中|学习|学堂|中教|科教' tmp.list >> output.list

    echo '教育,#genre#' >> output.list
    grep -iE '[^党员]教育|课堂|空中|学习|学堂|中教|科教' tmp.list | sort -V >> output.list

    echo '动画,#genre#' >> output.list
    grep -iE '动画|动漫|少儿|儿童|卡通|炫动|baby|disney|nick|boomerang|cartoon|discovery-?family' tmp.list | sort -V >> output.list

    mv output.list domestic.txt
    
    # 生成 domestic.m3u
    echo '#EXTM3U' > domestic.m3u # 确保 domestic.m3u 从 #EXTM3U 开始
    grep -vE '^#EXTM3U$' ../4gtv.txt >> domestic.m3u
    grep -vE '^#EXTM3U$' domestic.txt >> domestic.m3u # 将处理后的 domestic.txt 内容也加入 m3u
    echo "domestic.txt 和 domestic.m3u 已更新。" | tee -a "$GLOBAL_SUMMARY_LOG"
else
    echo "警告：${DOMESTIC_CACHES_FILE} 无有效内容，不执行 domestic.txt 和 domestic.m3u 更新。" | tee -a "$GLOBAL_SUMMARY_LOG"
    sed -i '1i 无有效文件，不执行更新！' "$MSG_FILE" # 写入消息文件
fi

rm -f "$DOMESTIC_CACHES_FILE" tmp.list output.list # 清理 domestic_caches.txt, tmp.list, output.list

# --- Bark 通知 ---
echo "============= 发送 Bark 通知 =============" | tee -a "$GLOBAL_SUMMARY_LOG"
# 消息头部
sed -i "1i\\
=========== 国内直播源 ===========\\
更新时间:$(TZ='Asia/Shanghai' date +%Y/%m/%d/%H:%M:%S)\\
" "$MSG_FILE"

# 更新成功的城市列表
printf "\n%s个省市数据已更新：\n" "${#updated_cities[@]}" >> "$MSG_FILE"
if [ ${#updated_cities[@]} -gt 0 ]; then
    printf " %s \n" "${updated_cities[@]}" | paste -sd ' | ' - >> "$MSG_FILE"
else
    echo " 无" >> "$MSG_FILE"
fi

# 更新失败的城市列表
printf "\n%s个省市数据未更新: \n" "${#failed_cities[@]}" >> "$MSG_FILE"
if [ ${#failed_cities[@]} -gt 0 ]; then
    printf " %s \n" "${failed_cities[@]}" | paste -sd ' | ' - >> "$MSG_FILE"
else
    echo " 无" >> "$MSG_FILE"
fi

msg_urlencode=$(urlencode "$(cat "$MSG_FILE")")
# 使用 || true 避免 curl 失败导致脚本退出，同时打印错误信息
curl -s "https://api.day.app/X7a24UtJyBYFHt5Fma7jpP/github_actions/${msg_urlencode}?isArchive=1" || echo "错误: Bark 通知发送失败。" | tee -a "$GLOBAL_SUMMARY_LOG"

rm -f "$MSG_FILE" # 清理最终消息文件

echo "脚本执行完毕。" | tee -a "$GLOBAL_SUMMARY_LOG"
cleanup_temp_files # 确保所有临时文件都被清理
