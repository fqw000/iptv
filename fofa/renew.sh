#!/bin/bash
set -e # 遇到错误时立即退出
# set -x # 调试模式，打印执行的命令

# --- 全局配置 ---
# city_choice=(0) # 选择 0 表示执行全部城市
city_choice=(2 7 32) # 指定多个城市选项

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
# 使用 mktemp 创建一个唯一的临时文件目录，更安全
TMP_DIR=$(mktemp -d) 
FOFA_SEARCH_RESULT_HTML="${TMP_DIR}/fofa_search_result.html"
IP_FILE_SUFFIX="_ip.txt"
VALID_IP_FILE_SUFFIX="_validIP.txt"
SPEED_TEST_LOG_SUFFIX="_speedtest.log"
RESULT_IP_FILE_SUFFIX="_result.txt"
DOMESTIC_CACHES_FILE="domestic_caches.txt"
MSG_FILE="msg.txt"

# 建议将 Cookie 存放在环境变量或外部文件中，此处为示例
FOFA_COOKIE="${FOFA_COOKIE:-"your_default_cookie_here"}" # 从环境变量读取，如果没有则使用默认值

# --- 初始化全局状态变量 ---
failed_cities=()
updated_cities=()

# --- 辅助函数 ---

# NEW: 脚本退出时自动清理临时文件
cleanup() {
    echo "正在清理临时文件..."
    rm -rf "$TMP_DIR"
    rm -f "${IP_DIR}/*${IP_FILE_SUFFIX}" \
          "${IP_DIR}/*${VALID_IP_FILE_SUFFIX}" \
          "${IP_DIR}/*${RESULT_IP_FILE_SUFFIX}" \
          "*${SPEED_TEST_LOG_SUFFIX}" \
          "$DOMESTIC_CACHES_FILE" \
          "tmp.list" \
          "output.list" \
          "$MSG_FILE"
    echo "清理完毕。"
}
trap cleanup EXIT

# NEW: 检查依赖的命令是否存在
check_dependencies() {
    local missing_deps=()
    for cmd in curl nc bc base64 grep sed awk sort mktemp; do
        if ! command -v "$cmd" &> /dev/null; then
            missing_deps+=("$cmd")
        fi
    done

    if [ ${#missing_deps[@]} -gt 0 ]; then
        echo "错误：缺少必要的命令: ${missing_deps[*]}. 请先安装它们。" >&2
        exit 1
    fi
}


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

    echo "=============== fofa查找 ${city} 当前可用ip ================="
    # 使用 -s 静默模式，-L 跟踪重定向，--fail 在服务器错误时无声失败并返回22
    if ! curl -sL --fail -o "$FOFA_SEARCH_RESULT_HTML" "$url_fofa" -H "Cookie: ${FOFA_COOKIE}"; then
        echo "错误：curl 无法获取 ${city} fofa数据 (可能网络问题或Cookie失效)。"
        return 1
    fi

    if [[ ! -s "$FOFA_SEARCH_RESULT_HTML" ]]; then
        echo "错误：Fofa 返回内容为空，无法获取 ${city} fofa数据。"
        return 1
    fi

    # 提取 IP 地址
    grep -oE '[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+:[0-9]+' "$FOFA_SEARCH_RESULT_HTML" | sort -u >"$ipfile"
    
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
# UPDATED: 使用 `nc` 退出码判断，更可靠
test_ip_connectivity_concurrent() {
    local ip_input_file=$1
    local valid_ip_output_file=$2
    local MAX_PROCS=20 # 设置最大并发数

    echo "============= 开始并发测试 IP 连通性 (nc) ==============="
    rm -f "$valid_ip_output_file" # 清空旧的有效 IP 文件

    local fifo="${TMP_DIR}/fifo_$$"
    mkfifo "$fifo"
    exec 3<>"$fifo"
    rm -f "$fifo"

    for ((i = 0; i < MAX_PROCS; i++)); do
        echo
    done >&3

    while IFS= read -r ip; do
        read -ru 3 # 从并发槽位中取出一个令牌
        {
            local host=${ip%:*}
            local port=${ip#*:}
            # 使用nc检测连通性，超时1秒，检查退出码
            if nc -w 1 -z "$host" "$port" &> /dev/null; then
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
    local valid_ip_input_file=$1
    local stream_path=$2
    local city=$3 # city 参数保留，以备将来使用
    local speed_log_file=$4
    local MAX_PROCS=10 # 设置最大并发数

    echo "============= 检索到有效 IP, 开始并发测速 (curl) ==============="
    rm -f "$speed_log_file" # 清空旧的测速日志

    local fifo="${TMP_DIR}/fifo_$$"
    mkfifo "$fifo"
    exec 3<>"$fifo"
    rm -f "$fifo"

    for ((i = 0; i < MAX_PROCS; i++)); do
        echo
    done >&3

    local i=0
    local linescount=$(wc -l <"$valid_ip_input_file")
    
    # 并发处理每个IP
    while IFS= read -r ip; do
        read -ru 3 # 从并发槽位中取出一个令牌
        {
            i=$((i + 1))
            local url="http://${ip}/${stream_path}"
            # 使用 curl 的 --write-out 选项获取下载速度
            local speed_bytes
            speed_bytes=$(curl -s -o /dev/null --connect-timeout 3 --max-time 10 -w "%{speed_download}" "$url")
            speed_bytes=${speed_bytes%.*} # 去掉小数部分，转为整数

            if [[ -n "$speed_bytes" && "$speed_bytes" -gt 0 ]]; then
                # 直接记录IP和速度（Bytes/s），便于后续统一处理
                echo "$ip $speed_bytes" >>"$speed_log_file"
                # 计算可读的速度用于实时显示
                local speed_display
                if (( speed_bytes >= 1048576 )); then # 1MB = 1024*1024 Bytes
                    speed_display=$(printf "%.2fMiB/s" "$(echo "$speed_bytes / 1048576" | bc -l)")
                elif (( speed_bytes >= 1024 )); then # 1KB = 1024 Bytes
                    speed_display=$(printf "%.2fKiB/s" "$(echo "$speed_bytes / 1024" | bc -l)")
                else
                    speed_display="${speed_bytes}B/s"
                fi
                echo "第 $i/$linescount 个：$ip $speed_display"
            else
                 echo "第 $i/$linescount 个：$ip 测速失败或速度为0"
            fi

            echo >&3 # 完成后归还一个令牌
        } &
    done <"$valid_ip_input_file"
    wait # 等待所有后台进程完成
    exec 3>&- # 关闭管道

    if [ ! -s "$speed_log_file" ]; then
        echo "警告：未生成任何有效的测速结果。"
        return 1
    fi
    echo "测速完成。"
    return 0
}


# --- 主处理函数 ---
# 参数: $1 - 城市名, $2 - 流路径, $3 - Fofa 查询 URL
process_city() {
    local city=$1
    local stream=$2
    # local channel_key=$3 # 未使用，保留
    local url_fofa=$4

    mkdir -p "${IP_DIR}" # 确保 IP 目录存在

    local ipfile="${IP_DIR}/${city}${IP_FILE_SUFFIX}"
    local validIP="${IP_DIR}/${city}${VALID_IP_FILE_SUFFIX}"
    local template="../multicastSource/${city}.txt"
    local speed_log_file="${city}${SPEED_TEST_LOG_SUFFIX}"
    local result_ip_file="${IP_DIR}/${city}${RESULT_IP_FILE_SUFFIX}"

    # 1. 获取 Fofa IP 列表
    if ! get_fofa_ips "$city" "$url_fofa"; then
        failed_cities+=("$city")
        return
    fi

    # 2. 测试连通性
    if ! test_ip_connectivity_concurrent "$ipfile" "$validIP"; then
        failed_cities+=("$city")
        return
    fi

    # 3. 将当前在用 IP 加入测速队列
    local ip_in_use
    ip_in_use=$(grep -oPm 1 'http://\K[\d.]+:\d+' "$template" || true) # 使用 || true 避免在文件不存在或无匹配时出错
    if [[ -n "$ip_in_use" ]] && ! grep -qF "$ip_in_use" "$validIP"; then
        sed -i "1i${ip_in_use}" "$validIP"
        echo "现有 IP: ${ip_in_use} 已加入测速队列。"
    fi

    # 4. 测速
    if ! test_ip_speed_concurrent "$validIP" "$stream" "$city" "$speed_log_file"; then
        failed_cities+=("$city")
        return
    fi

    # 5. 对结果进行排序，格式化并选出最佳 IP
    # awk-sort-awk 管道：1. 读取ip和速度(bytes) 2. 按速度降序排 3. 格式化速度单位并输出
    sort -k2 -nr "$speed_log_file" | awk '
    !seen[$1]++ {
        ip = $1; speed_bytes = $2;
        if (speed_bytes >= 1048576) {
            speed_display = sprintf("%.2fMiB/s", speed_bytes / 1048576);
        } else if (speed_bytes >= 1024) {
            speed_display = sprintf("%.2fKiB/s", speed_bytes / 1024);
        } else {
            speed_display = sprintf("%dB/s", speed_bytes);
        }
        print ip " " speed_display;
    }' | head -n 10 >"$result_ip_file"

    echo "最佳 IP 结果 ${result_ip_file} 内容:"
    cat "$result_ip_file"

    local best_ip
    best_ip=$(awk 'NR==1{print $1}' "$result_ip_file")

    if [[ -z "$best_ip" ]]; then
        echo "当前无有效 IP，跳过更新 ${city}。"
        failed_cities+=("$city")
        return
    fi

    echo "最佳 IP: $best_ip"

    # 6. 更新模板文件和生成 M3U
    sed -i -E "s|(https?://)[^/:]+(:[0-9]+)?|\1${best_ip}|g" "$template"
    echo "$template 已更新！"
    
    if [ -f ../rtp2m3u.sh ]; then
        bash ../rtp2m3u.sh "$template"
        echo "$template m3u 已更新！"
    else
        echo "警告: ../rtp2m3u.sh 脚本不存在，跳过 m3u 生成。"
    fi
    
    cat "$template" >>"$DOMESTIC_CACHES_FILE"
    updated_cities+=("$city")
    printf " %-24s: %s\n" "${city}" "${best_ip}" >>"$MSG_FILE"
}

# --- 主执行流程 ---

# NEW: 检查依赖
check_dependencies

# 初始化文件
> "$DOMESTIC_CACHES_FILE"
> "$MSG_FILE"

# 处理城市选择
process_options() {
    local option=$1
    if [[ -n "${cities[$option]}" ]]; then
        # 使用 read -r -a 将字符串分割到数组，避免带空格的查询问题
        local -a city_details
        read -r -a city_details <<< "${cities[$option]}"
        
        local city="${city_details[0]}"
        local stream="${city_details[1]}"
        # channel_key is city_details[2]
        # 从第四个元素开始都是查询部分
        local query_part="${city_details[@]:3}"
        # 移除查询两端的单引号
        query_part="${query_part#\'}"
        query_part="${query_part%\'}"
        
        local url_fofa="https://en.fofa.info/result?qbase64=$(echo -n "$query_part" | base64 -w 0)"
        process_city "$city" "$stream" "$url_fofa"
    else
        echo "选择无法匹配：请检查输入 $option。"
    fi
}

if [ ${#city_choice[@]} -eq 1 ] && [ ${city_choice[0]} -eq 0 ]; then
    for key in "${!cities[@]}"; do
        process_options "$key"
    done
else
    for key in "${city_choice[@]}"; do
        process_options "$key"
    done
fi


# domestic.txt 频道处理
echo "============= 开始处理 domestic.txt 频道列表 ============="
if grep -q "http" "$DOMESTIC_CACHES_FILE" && [ -s "$DOMESTIC_CACHES_FILE" ]; then
    # 对所有更新的源进行去重和格式化处理
    cat "$DOMESTIC_CACHES_FILE" | \
    grep -vP '购|購物|单音轨|画中画|购物|测试|精选|#genre#|https?-' | \
    sed 's/CCTV\([^-]\)/CCTV-\1/g' | \
    sed -E 's/[[:space:]]*(高清|HD|\[高清\]|\[超清\]|\[HDR\])//g' | \
    awk -F, '!seen[$1]++' | \
    sort -t, -k1,1 -V > tmp.list

    # 异常频道处理
    sed -i '/＋/d; /CCTV-4 中文国际 欧洲/d; /CCTV-4 中文国际 美洲/d; /CCTV-4欧洲/d; /CCTV-4美洲/d; /CCTV-16 奥林匹克/d' tmp.list

    # --- 开始构建最终列表 output.list ---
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
        cat '../thetvapp/thetvapplist.txt' 2>/dev/null || echo "# a"

        echo 'moveOnJoy,#genre#'
        cat '../MoveOnJoy.txt' 2>/dev/null || echo "# a"

        echo '其他频道,#genre#'
        grep -iEv 'CCTV|卫视|凤凰|星空|channel-?v|动画|动漫|少儿|儿童|卡通|炫动|baby|disney|nick|boomerang|cartoon|discovery-?family|[^党员]教育|课堂|空中|学习|学堂|中教|科教' tmp.list

        echo '教育,#genre#'
        grep -iE '[^党员]教育|课堂|空中|学习|学堂|中教|科教' tmp.list | sort -V

        echo '动画,#genre#'
        grep -iE '动画|动漫|少儿|儿童|卡通|炫动|baby|disney|nick|boomerang|cartoon|discovery-?family' tmp.list | sort -V
    } > output.list

    mv output.list domestic.txt
    
    # 生成 M3U 文件
    echo '#EXTM3U' > domestic.m3u
    # 确保文件存在，如果不存在则忽略错误
    cat ../4gtv.txt 2>/dev/null | grep -vE '^#EXTM3U$' >> domestic.m3u
    cat domestic.txt | grep -vE '^#EXTM3U$' >> domestic.m3u
    echo "domestic.txt 和 domestic.m3u 已更新。"
else
    echo "警告：${DOMESTIC_CACHES_FILE} 无有效内容，不执行 domestic.txt 和 domestic.m3u 更新。"
    echo "无有效文件，不执行更新！" > "$MSG_FILE"
fi

# --- Bark 通知 ---
# 只有在 MSG_FILE 有内容时才发送（即至少有一个城市被处理）
if [ -s "$MSG_FILE" ]; then
    echo "============= 发送 Bark 通知 ============="
    # 构建消息头部
    final_msg="=========== 国内直播源 ===========\n"
    final_msg+="更新时间:$(TZ='Asia/Shanghai' date +%Y/%m/%d/%H:%M:%S)\n\n"
    final_msg+=$(cat "$MSG_FILE")

    # 添加成功和失败列表
    final_msg+="\n\n${#updated_cities[@]}个省市数据已更新：\n"
    if [ ${#updated_cities[@]} -gt 0 ]; then
        final_msg+=$(printf " %s |" "${updated_cities[@]}")
    else
        final_msg+=" 无"
    fi

    final_msg+="\n\n${#failed_cities[@]}个省市数据未更新:\n"
    if [ ${#failed_cities[@]} -gt 0 ]; then
        final_msg+=$(printf " %s |" "${failed_cities[@]}")
    else
        final_msg+=" 无"
    fi
    
    msg_urlencode=$(urlencode "$final_msg")
    # 使用 || true 避免 curl 失败导致脚本退出
    curl -s "https://api.day.app/X7a24UtJyBYFHt5Fma7jpP/github_actions/${msg_urlencode}?isArchive=1" || echo "错误: Bark 通知发送失败。"
fi

echo "脚本执行完毕。"
# cleanup 函数将通过 trap 自动调用
