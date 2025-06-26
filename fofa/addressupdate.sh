#!/bin/bash
set -e # 遇到错误时立即退出
# set -x # 调试模式，打印执行的命令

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
IP_DIR="./ip"
FOFA_SEARCH_RESULT_HTML="fofa_search_result.html" # 统一临时文件名
IP_FILE_SUFFIX="_ip.txt"
VALID_IP_FILE_SUFFIX="_validIP.txt"
SPEED_TEST_LOG_SUFFIX="_speedtest.log"
RESULT_IP_FILE_SUFFIX="_result.txt"
DOMESTIC_CACHES_FILE="domestic_caches.txt"
MSG_FILE="msg.txt"

FOFA_COOKIE="_ga=GA1.1.240673.1747447102; __fcd=HXOVQHJG6KERUJLF790BA272BE1E39D5; _ga_CX7MDY134G=GS2.1.s1747447102$o1$g1$t1747447616$j0$l0$h0; Hm_lvt_4275507ba9b9ea6b942c7a3f7c66da90=1747617563; isRedirectLang=1; befor_router=; is_mobile=pc" # Fofa Cookie，可能需要定期更新
# FOFA_COOKIE="befor_router=; isRedirectLang=1; is_mobile=pc; baseShowChange=false; viewOneHundredData=false; __fcd=X2E8CZ9FXFR1NI0BADA621EF2EC2E8D7" # Fofa Cookie，可能需要定期更新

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
# 参数: $1 - 城市名, $2 - Fofa 查询 URL
get_fofa_ips() {
     city=$1
     url_fofa=$2
     ipfile="${IP_DIR}/${city}${IP_FILE_SUFFIX}"
     fofa_html="${IP_DIR}/${FOFA_SEARCH_RESULT_HTML}" # 将 HTML 放在 IP_DIR 下

    echo "=============== fofa查找 ${city} 当前可用ip ================="
    # 使用 -s 静默模式，-L 跟踪重定向
    if ! curl -s -L -o "$fofa_html" "$url_fofa" -H "Cookie: ${FOFA_COOKIE}"; then
        echo "错误：curl 无法获取 ${city} fofa数据。"
        return 1
    fi

    if [[ ! -s "$fofa_html" ]]; then
        echo "错误：Fofa 返回内容为空，无法获取 ${city} fofa数据。"
        return 1
    fi

    # 检查文件内容是否包含 errorPage
    if grep -q "errorPage" "$fofa_html"; then
        # 尝试提取更具体的错误信息，如果存在
         error_message=$(grep -oP '<p class="error-text"[^>]*>.*?</p>' "$fofa_html" | sed -n 's/<[^>]*>//gp')
        if [[ -z "$error_message" ]]; then
            error_message="未知错误"
        fi
        echo "错误：${city} fofa数据包含错误信息: ${error_message}"
        return 1
    fi

    # 提取 IP 地址，更直接地从 HTML 中查找
    # 假设 IP:Port 格式通常出现在某个文本节点或属性中
    # 这里使用更通用的匹配方式，查找所有形如 A.B.C.D:PORT 的字符串
    grep -oE '[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+:[0-9]+' "$fofa_html" | sort -u >"$ipfile"
    
    if [ ! -s "$ipfile" ]; then
        echo "警告：未从 Fofa 页面提取到任何 IP 地址，请检查 Fofa Cookie 或查询条件。"
        return 1
    fi

    echo "ip提取完成。$ipfile"
    echo "-------------------------"
    cat "$ipfile"
    return 0
}

# 函数：并发测试 IP 连通性 (使用 nc)
# 参数: $1 - 原始 IP 文件, $2 - 有效 IP 输出文件
test_ip_connectivity_concurrent() {
     ip_input_file=$1
     valid_ip_output_file=$2
     MAX_PROCS=20 # 设置最大并发数，可以根据系统性能调整

    echo "============= 开始并发测试 IP 连通性 (nc) ==============="
    rm -f "$valid_ip_output_file" # 清空旧的有效 IP 文件

    # 创建一个用于控制并发的管道
     fifo="/tmp/$$.fifo"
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
             tmp_ip="${ip//:/ }" # 提取 IP 和端口
            # 使用nc检测连通性，超时1秒
             output=$(nc -w 1 -v -z $tmp_ip 2>&1)
            if [[ "$output" == *"succeeded"* ]]; then
                echo "$ip" >>"$valid_ip_output_file"
            fi
            echo >&3 # 完成后归还一个令牌
        } &
    done <"$ip_input_file"
    wait # 等待所有后台进程完成
    exec 3>&- # 关闭管道

    if [ ! -s "$valid_ip_output_file" ]; then
        echo "当前无可用的 IP，请稍候重试。"
        return 1
    fi
    echo "连通性测试完成，有效 IP 数量: $(wc -l <"$valid_ip_output_file")"
    return 0
}

# 函数：并发测试 IP 速度 (使用 curl)
# 参数: $1 - 有效 IP 输入文件, $2 - 流路径, $3 - 城市名, $4 - 测速日志输出文件
test_ip_speed_concurrent() {
     valid_ip_input_file=$1
     stream_path=$2
     city=$3
     speed_log_file=$4
     MAX_PROCS=10 # 设置最大并发数，可以根据系统性能调整

    echo "============= 检索到有效 IP, 开始并发测速 (curl) ==============="
    rm -f "$speed_log_file" # 清空旧的测速日志

    # 创建一个用于控制并发的管道
     fifo="/tmp/$$.fifo"
    mkfifo "$fifo"
    exec 3<>"$fifo"
    rm -f "$fifo"

    # 初始化管道中并发槽位数量
    for ((i = 0; i < MAX_PROCS; i++)); do
        echo
    done >&3

     i=0
     linescount=$(wc -l <"$valid_ip_input_file")
    
    # 并发处理每个IP
    while IFS= read -r ip; do
        read -u 3 # 从并发槽位中取出一个令牌
        {
            i=$((i + 1))
             url="http://$ip/$stream_path"
            # 使用 curl 的 --write-out 选项获取下载速度，更可靠
            # %{speed_download} Bytes/second
             speed_bytes=$(curl -s -o /dev/null --connect-timeout 3 --max-time 10 -w "%{speed_download}" "$url")
             speed_display=""

            if [[ -z "$speed_bytes" || "$speed_bytes" == "0" ]]; then
                speed_display="0B/s"
            elif (( $(echo "$speed_bytes >= 1048576" | bc -l) )); then # 1MB = 1024*1024 Bytes
                speed_display=$(printf "%.2fMiB/s" $(echo "$speed_bytes / 1048576" | bc -l))
            elif (( $(echo "$speed_bytes >= 1024" | bc -l) )); then # 1KB = 1024 Bytes
                speed_display=$(printf "%.2fKiB/s" $(echo "$speed_bytes / 1024" | bc -l))
            else
                speed_display="${speed_bytes}B/s"
            fi
            
            echo "第 $i/$linescount 个：$ip $speed_display"
            echo "$ip $speed_display" >>"$speed_log_file" # 写入测速日志

            echo >&3 # 完成后归还一个令牌
        } &
    done <"$valid_ip_input_file"
    wait # 等待所有后台进程完成
    exec 3>&- # 关闭管道

    if [ ! -s "$speed_log_file" ]; then
        echo "警告：未生成任何测速结果。"
        return 1
    fi
    echo "测速完成。"
    return 0
}

# 函数：清理临时文件
cleanup_temp_files() {
    rm -f "${IP_DIR}/${FOFA_SEARCH_RESULT_HTML}" "/tmp/$$.fifo"
    # 清理所有城市相关的临时文件
    for option in "${!cities[@]}"; do
        IFS=' ' read -r city_name _ _ _ <<<"${cities[$option]}"
        rm -f "${IP_DIR}/${city_name}${IP_FILE_SUFFIX}" \
              "${IP_DIR}/${city_name}${VALID_IP_FILE_SUFFIX}" \
              "${city_name}${SPEED_TEST_LOG_SUFFIX}"
     #        "${IP_DIR}/${city_name}${RESULT_IP_FILE_SUFFIX}"
    done
}

# --- 主处理函数 ---
# 参数: $1 - 城市名, $2 - 流路径, $3 - 频道关键词, $4 - Fofa 查询 URL
process_city() {
     city=$1
     stream=$2
     channel_key=$3 # 未在脚本中使用，但保留以便未来扩展
     url_fofa=$4

    mkdir -p "${IP_DIR}" # 确保 IP 目录存在

     ipfile="${IP_DIR}/${city}${IP_FILE_SUFFIX}"
     validIP="${IP_DIR}/${city}${VALID_IP_FILE_SUFFIX}"
     template="../multicastSource/${city}.txt"
     speed_log_file="${city}${SPEED_TEST_LOG_SUFFIX}" # 测速日志文件

    # 1. 获取 Fofa IP 列表
    if ! get_fofa_ips "$city" "$url_fofa"; then
        failed_cities+=("$city")
        return # 跳过当前城市
    fi

    # 2. 遍历 IP 地址并测试连通性 (并发)
    if ! test_ip_connectivity_concurrent "$ipfile" "$validIP"; then
        failed_cities+=("$city")
        return # 跳过当前城市
    fi

    # 3. 将当前在用 IP 加入测速队列，防止被负更新
     ipinuse="$(grep -oPm 1 'http://\K[\d.]+:\d+' "$template")"
    if [[ -n "$ipinuse" ]]; then
        # 检查 ipinuse 是否已经在 validIP 中，避免重复添加
        if ! grep -q "$ipinuse" "$validIP"; then
            sed -i "1i${ipinuse}" "$validIP"
            echo "现有 IP: ${ipinuse} 已加入 $validIP 测速队列。"
        else
            echo "现有 IP: ${ipinuse} 已在测速队列中。"
        fi
    else
        echo "当前模板文件 ${template} 中未找到现有 IP，直接测试新 IP。"
    fi

    # 4. 对提取的有效 IP 进行测速 (并发)
    if ! test_ip_speed_concurrent "$validIP" "$stream" "$city" "$speed_log_file"; then
        failed_cities+=("$city")
        return # 跳过当前城市
    fi

    # 5. 只取前 10 个有效的 IP 进行排序和保存
     result_ip_file="${IP_DIR}/${city}${RESULT_IP_FILE_SUFFIX}"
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

    echo "测速日志 ${speed_log_file} 内容:"
    cat "$speed_log_file"
    echo "最佳 IP 结果 ${result_ip_file} 内容:"
    cat "$result_ip_file"

     best_ip=$(awk 'NR==1{print $1}' "$result_ip_file")
    echo "最佳 IP: $best_ip"

    if [[ -z "$best_ip" ]]; then
        echo "当前无有效 IP，跳过更新 ${city}。"
        failed_cities+=("$city")
        return
    fi

    # 6. 更新模板文件和生成 M3U
    # 使用 sed -i -E 确保兼容性，并使用 \1 引用捕获组
    sed -Ei "s|(https?://)[^/:]*(:[0-9]+)?|\1$best_ip|g" "$template" # 匹配 http:// 或 https:// 后面的域名或 IP:端口
    echo "$template 已更新！"
    bash ../rtp2m3u.sh "$template" # 假设 rtp2m3u.sh 存在且功能正常
    echo "$template m3u 已更新！"

    # 将更新后的模板内容追加到 domestic_caches.txt
    cat "$template" >>"$DOMESTIC_CACHES_FILE"
    updated_cities+=("$city")
    printf " %24s: %s\n" "${city}" "${best_ip}" >>"$MSG_FILE"
}

# --- 主执行流程 ---

# 初始化文件
> "$DOMESTIC_CACHES_FILE" # 每次运行清空，确保只包含本次更新的有效数据
> "$MSG_FILE"

# 处理选项
if [ ${#city_choice[@]} -eq 1 ] && [ ${city_choice[0]} -eq 0 ]; then
    # 如果选择0，处理全部城市
    for option in "${!cities[@]}"; do
        IFS=' ' read -r city stream channel_key query <<<"${cities[$option]}"
        # base64 -w 0 确保没有换行符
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
            echo "选择无法匹配：请检查输入 $option。"
        fi
    done
fi

# domestic.txt 频道处理 - 优化版
process_domestic_list() {
    echo "============= 开始优化处理频道列表 =============" 
    
    # 检查输入文件有效性
    if ! grep -q "http" "$DOMESTIC_CACHES_FILE" || [ ! -s "$DOMESTIC_CACHES_FILE" ]; then
        echo "警告：${DOMESTIC_CACHES_FILE} 无有效内容，跳过更新" 
        echo "无有效文件，不执行更新！" >> "$MSG_FILE"
        return 1
    fi

    # 1. 准备基础文件
    echo ">> 准备基础文件..." 
    cat "$DOMESTIC_CACHES_FILE" > domestic.txt
    cp ../multicastSource/BeiJing_unicom_145.m3u ../rtp.m3u 2>/dev/null || 
        echo "警告: 无法复制 BeiJing_unicom_145.m3u" 

    # 2. 提取IP并测速（如果尚未执行）
    # 1. IP测速函数
perform_ip_speed_test() {
    echo ">> 正在执行IP测速..."
    
    # 提取所有唯一IP
    grep -oE 'http://[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}' "$DOMESTIC_CACHES_FILE" \
        | cut -d/ -f3 | sort -u > unique_ips.txt
    
    # 测试每个IP的速度
    echo "IP地址,平均速度(KB/s),测试时间" > "$IP_SPEED_FILE"
    while read -r ip; do
        echo "测试IP: $ip"
        
        test_url=$(grep -m1 "$ip" "$DOMESTIC_CACHES_FILE" | cut -d, -f2)
        [ -z "$test_url" ] && continue
        
        total_speed=0
        valid_tests=0
        for i in {1..3}; do
            speed=$(curl -o /dev/null -L -s -w "%{speed_download}" \
                    --connect-timeout 3 --max-time 5 "$test_url" | \
                    awk '{printf "%.0f", $1/1024}')
            
            if [ "$speed" -gt 0 ]; then
                total_speed=$((total_speed + speed))
                valid_tests=$((valid_tests + 1))
                echo "  测试$i: ${speed}KB/s"
            else
                echo "  测试$i: 失败"
            fi
            sleep 1
        done
        
        if [ "$valid_tests" -gt 0 ]; then
            avg_speed=$((total_speed / valid_tests))
            echo "$ip,$avg_speed,$(date +"%Y-%m-%d %H:%M:%S")" >> "$IP_SPEED_FILE"
            echo "  平均速度: ${avg_speed}KB/s"
        else
            echo "$ip,0,$(date +"%Y-%m-%d %H:%M:%S")" >> "$IP_SPEED_FILE"
            echo "  测试失败，记录速度为0"
        fi
    done < unique_ips.txt
}
 # 调用测速函数
    if [ ! -f "$IP_SPEED_FILE" ]; then
        perform_ip_speed_test
    fi

    # 3. 智能频道选择
    echo ">> 执行智能频道选择..." 
    declare -A ip_scores
    while IFS=, read -r ip speed _; do
        [ "$ip" = "IP地址" ] && continue
        ip_scores["$ip"]=$speed
    done < "$IP_SPEED_FILE"

    # 4. 高级过滤和处理
    echo ">> 执行高级过滤和处理..." 
    temp_file=$(mktemp)
    
    # 应用多级过滤
    grep -vP '购|購物|单音轨|画中画|购物|测试|精选|#genre#|https?-' domestic.txt | \
    sed -e 's/CCTV\([^-]\)/CCTV-\1/g' \
        -e 's/[[:space:]]*\(高清\|HD\|\[高清\]\|\[超清\]\|\[HDR\]\)//g' | \
    awk -F, '{
        # 提取IP并获取评分
        ip = $2;
        gsub(/^http:\/\//, "", ip);
        gsub(/\/.*$/, "", ip);
        split(ip, parts, ":");
        ip = parts[1];
        score = ip_scores[ip] + 0;
        
        # 标准化频道名
        name = $1;
        gsub(/[[:space:]]+/, " ", name);
        sub(/^ /, "", name);
        sub(/ $/, "", name);
        
        # 只保留每个频道最高分的版本
        if (!(name in best) || score > best_score[name]) {
            best[name] = $0;
            best_score[name] = score;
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

    # 5. 生成分类输出
    echo ">> 生成分类频道列表..." 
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

    # 6. 生成M3U文件
    echo ">> 生成M3U文件..." 
    echo "#EXTM3U" > domestic.m3u
    [ -f '../4gtv.txt' ] && grep -vE '^#EXTM3U$' '../4gtv.txt' >> domestic.m3u
    grep -vE '^#EXTM3U$' domestic.txt >> domestic.m3u

    rm "$temp_file"
    echo "频道列表优化完成" 
}

# 在原有位置替换为调用新函数
echo "============= 开始处理 domestic.txt 频道列表 ============="
process_domestic_list

rm -f "$DOMESTIC_CACHES_FILE" tmp.list # 清理 domestic_caches.txt 和 tmp.list

# --- Bark 通知 ---
echo "============= 发送 Bark 通知 ============="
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
curl -s "https://api.day.app/X7a24UtJyBYFHt5Fma7jpP/github_actions/${msg_urlencode}?isArchive=1" || echo "错误: Bark 通知发送失败。"

rm -f "$MSG_FILE" # 清理最终消息文件

echo "脚本执行完毕。"
cleanup_temp_files # 确保所有临时文件都被清理
