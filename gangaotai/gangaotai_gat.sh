#!/bin/bash
# set -e  # 遇到错误时立即退出

# 定义城市参数
declare -A cities
cities["taiwan"]="%E4%B8%AD%E8%A7%86:eowuxJvaa8brWPsOa5vg==" # 搜索关键字： 中视
# cities["hongkong"]="%E9%A6%99%E6%B8%AF:eowuxJvaa8browuxowuxowuxea4rw=="
# cities["macau"]="%E6%BE%B3%E9%97%A8:eowuxJvaa8braa8brsa8browuxXqA=="
# cities["feicuitai"]="%E7%BF%A0%E7%BF%A0%E5%8F%B0:eowuxJvaa8bre/oee/oOWPsA=="
# # 直播服务 (保持不变，如果需要激活请取消注释)
# cities["bestzb"]="bestzb:eowuxJva2Jlc3R6Yg=="
# cities["FifastbLive"]="FifastbLive:eowuxJva0ZpZowuxFzpdqGJMaXZl"
# cities["hnbblive"]="hnbblive:eowuxJva2Jlc3R6Yg=="
# cities["wasusyt"]="wasusyt:eowuxJva3pdqhc3VzeXQ="
# cities["ystenlive"]="ystenlive:eowuxJva3lzpdqGVubGl2ZQ=="

# 定义文件和目录
BASE_URL="http://foodieguide.com/iptvsearch/"
OUTPUT_DIR="../output"
RESPONSE_FILE="response.tmp"
UNIQUE_SEARCH_RESULTS_FILE="unique_search_results.tmp"
SPEED_TEST_LOG="speed_test.log"
BEST_URL_RESPONSE_FILE="best_url_response.tmp"
SUMMARY_FILE="summary.txt"
YT_DLP_LOG="yt_dlp_output.log"
MSG_FILE="msg.tmp"
COOKIES_FILE="cookies.tmp"

# 确保输出目录存在
mkdir -p "${OUTPUT_DIR}"

# 清空或创建汇总文件
: >"${SUMMARY_FILE}"
: >"${YT_DLP_LOG}"
: >"${MSG_FILE}"

# 函数：URL 编码
urlencode() {
    local old_lang=$LANG
    LANG=C
    local old_lc_collate=$LC_COLLATE
    LC_COLLATE=C

    local length="${#1}"
    for (( i = 0; i < length; i++ )); do
        local c="${1:i:1}"
        case $c in
            [a-zA-Z0-9.~_-]) printf "$c" ;;
            *) printf '%%%02X' "'$c" ;;
        esac
    done

    LANG=$old_lang
    LC_COLLATE=$old_lc_collate
}

# 函数：下载网页内容
fetch_page() {
    local url="$1"
    local data="$2"
    local output_file="$3"
    local use_cookies="$4" # 'true' or 'false'

    local curl_cmd="curl -s -X POST \"${url}\" -H \"Accept-Language: zh-CN,zh;q=0.9\" -d \"${data}\""

    if [[ "$use_cookies" == "true" ]]; then
        curl_cmd+=" -b \"${COOKIES_FILE}\""
    else
        curl_cmd+=" -c \"${COOKIES_FILE}\""
    fi
    curl_cmd+=" -o \"${output_file}\""

    eval "$curl_cmd"
    if [ $? -ne 0 ]; then
        echo "错误: 下载失败 ${url}" | tee -a "$SUMMARY_FILE"
        return 1
    fi
    return 0
}

# 函数：下载额外页面
fetch_additional_pages() {
    local search_key="$1"
    local search_value="$2"
    local start_page="$3"
    local max_page="$4"
    local output_file="$5"

    for page in $(seq "$start_page" "$max_page"); do
        echo "第${page}页 下载中" | tee -a "$SUMMARY_FILE"
        curl -s -G "${BASE_URL}" \
            -H "Accept-Language: zh-CN,zh;q=0.9" \
            -d "page=${page}" \
            -d "s=${search_key}" \
            -d "l=${search_value}" \
            -b "${COOKIES_FILE}" \
            >>"${output_file}"
        if [ $? -ne 0 ]; then
            echo "警告: 第${page}页 下载失败" | tee -a "$SUMMARY_FILE"
        fi
    done
}

# 函数：清理临时文件
cleanup_temp_files() {
    rm -f "${RESPONSE_FILE}" "${UNIQUE_SEARCH_RESULTS_FILE}" "${SPEED_TEST_LOG}" "${BEST_URL_RESPONSE_FILE}" \
          "${COOKIES_FILE}" out.tmp valid_url.txt new-archive.txt output.ts
}

# 主循环
for channel_name in "${!cities[@]}"; do
    IFS=':' read -r channel_key_url channel_value <<<"${cities[$channel_name]}"
    CHANNEL_OUTPUT_FILE_PATTERN="${OUTPUT_DIR}/${channel_name}_gat_NUM.txt"

    echo "==== 开始获取数据: ${channel_name} ====" | tee -a "$SUMMARY_FILE"

    # 清空当前的日志和临时文件
    : >"${RESPONSE_FILE}"
    : >"${SPEED_TEST_LOG}"
    : >"${YT_DLP_LOG}" # 每次循环都清空 yt-dlp 日志

    # 获取第一页数据
    echo "第1页 下载中" | tee -a "$SUMMARY_FILE"
    fetch_page "${BASE_URL}" "search=${channel_key_url}&Submit=+" "${RESPONSE_FILE}" "false"
    if [ $? -ne 0 ]; then
        echo "错误: 无法获取 ${channel_name} 的第一页数据，跳过。" | tee -a "$SUMMARY_FILE"
        cleanup_temp_files
        continue
    fi

    # 循环获取其余页面数据 (最多3页)
    fetch_additional_pages "${channel_key_url}" "${channel_value}" 2 3 "${RESPONSE_FILE}"

    echo "==== 提取源地址结果 ====" | tee -a "$SUMMARY_FILE"
    grep -oP "\s\Khttps://[^<]*" "${RESPONSE_FILE}" | awk -F/ '!seen[$3]++' >"${UNIQUE_SEARCH_RESULTS_FILE}"
    cat "${UNIQUE_SEARCH_RESULTS_FILE}" | tee -a "$SUMMARY_FILE"

    # 剔除已知干扰地址
    sed -i '/epg.pw/d' "${UNIQUE_SEARCH_RESULTS_FILE}"

    # 测试每个源的下载速度 - **并行测速改进点**
    echo "==== 整理数据完成, 开始测速 ====" | tee -a "$SUMMARY_FILE"
    readarray -t urls < "${UNIQUE_SEARCH_RESULTS_FILE}"
    line_count=${#urls[@]}
    echo "待测速 URL 数量: ${line_count}" | tee -a "$SUMMARY_FILE"

    echo "========= ${channel_name} ===测速日志==========" >>"$YT_DLP_LOG"

    # 使用 xargs 进行并行测速，-P 4 表示同时运行 4 个进程
    # 为了避免并行输出混乱，每个测速结果直接写入 SPEED_TEST_LOG
    # 注意：yt-dlp 的 --output "output.ts" 会导致文件冲突，这里改成唯一文件名
    # 可以在 xargs 内部使用子 shell 来处理，或者让 yt-dlp 输出到 /dev/null
    # 这里为了提取速度，仍然需要输出到临时文件
    export -f urlencode # 导出函数以便 xargs 使用

    # 创建一个临时目录用于存储并行下载的临时文件
    SPEED_TEST_TEMP_DIR="speed_test_temp_${channel_name}"
    mkdir -p "${SPEED_TEST_TEMP_DIR}"

    # 修改 yt-dlp 的执行方式，让其输出到单独的文件
    # 注意：这里需要确保每个并行任务的临时文件是唯一的
    # 使用一个简单的循环来替代 xargs，因为 xargs 处理复杂的文件名和输出可能更麻烦
    # 或者使用 GNU Parallel，但考虑到并非所有系统都有，先用循环处理
    i=0
    for url in "${urls[@]}"; do
        i=$((i + 1))
        echo "[第 ${i}/${line_count} 个]:  ${url}" | tee -a "$SUMMARY_FILE"
        
        # 为每个测速任务创建唯一的输出文件
        local_output_ts="${SPEED_TEST_TEMP_DIR}/output_${i}.ts"
        local_out_tmp="${SPEED_TEST_TEMP_DIR}/out_${i}.tmp"

        # 执行 yt-dlp
        output=$(yt-dlp --ignore-config --no-check-certificate --no-cache-dir \
                        --output "${local_output_ts}" \
                        --download-archive /dev/null \
                        --external-downloader ffmpeg \
                        --external-downloader-args "ffmpeg:-t 5" "${url}" 2>&1)
        
        echo "${output}" >"${local_out_tmp}"
        echo "${output}" >>"${YT_DLP_LOG}" # 将所有 yt-dlp 输出记录到总日志

        # 检查下载是否成功
        if grep -q "ERROR" "${local_out_tmp}"; then
            echo "下载失败" | tee -a "$SUMMARY_FILE"
            echo "下载失败: ${url}" >>"$SPEED_TEST_LOG"
        elif [ -s "${local_output_ts}" ]; then # 检查文件是否存在且大小合理
            # 提取下载速度信息
            speed_info=$(grep -E "\s?\[download\]\s[0-9.]+(MiB|KiB)/s" "${local_out_tmp}" | tail -n 1) # 取最后一行
            if [[ -n "$speed_info" ]]; then
                speed_value=$(echo "$speed_info" | grep -oP '\d+\.?\d*(MiB|KiB)/s' | head -n 1)
                echo -n "连接质量: ${speed_info}" | tee -a "$SUMMARY_FILE"
                echo "${speed_value} ${url}" >>"$SPEED_TEST_LOG"
            else
                echo "测速成功，但未提取到速度信息" | tee -a "$SUMMARY_FILE"
                echo "测速成功 (无速度): ${url}" >>"$SPEED_TEST_LOG" # 仍然记录，但标记
            fi
        else
            echo "测速失败!!" | tee -a "$SUMMARY_FILE"
            echo "测速失败: ${url}" >>"$SPEED_TEST_LOG"
        fi

        # 清理本次测速的临时文件
        rm -f "${local_output_ts}" "${local_out_tmp}"
    done
    rmdir "${SPEED_TEST_TEMP_DIR}" # 清理临时目录

    # 检查是否有有效的速度信息
    if [ ! -s "$SPEED_TEST_LOG" ] || ! grep -v '失败' "$SPEED_TEST_LOG" | grep -q '[0-9.]+(MiB|KiB)/s'; then
        echo "没有找到有效的测速结果，跳过 ${channel_name}" | tee -a "$SUMMARY_FILE"
        cleanup_temp_files
        continue
    fi

    # 排序并选择速度最快的源地址
    # 统一单位到 KiB/s 进行排序
    awk '{
        if ($1 ~ /MiB\/s/) {
            value = $1;
            sub(/MiB\/s/, "", value);
            value = value * 1024;
            printf "%.2fKiB/s %s\n", value, $2;
        } else if ($1 ~ /KiB\/s/) {
            print $0;
        }
    }' "$SPEED_TEST_LOG" > speed_temp_converted.log

    # 过滤掉失败的，并按速度降序排序（KiB/s 值越大越快）
    grep -v '失败' speed_temp_converted.log | sort -nr -k1 | awk '{print $2 " " $1}' > valid_url.txt
    rm -f speed_temp_converted.log # 清理临时文件

    best_url_entry=$(head -n 1 valid_url.txt)
    best_url_candidate=$(echo "$best_url_entry" | awk '{print $1}')
    best_url_domain=$(echo "$best_url_candidate" | sed -n 's|.*//\([^/]*\)/.*|\1|p')

    if [[ -z "$best_url_domain" ]]; then
        echo "错误: 未能提取到最优源域名，跳过 ${channel_name}" | tee -a "$SUMMARY_FILE"
        cleanup_temp_files
        continue
    fi

    echo "========== 最优源域名: ${best_url_domain}" | tee -a "$SUMMARY_FILE"

    # 获取 best_url 对应的直播源列表
    echo "${best_url_domain} 第1页 下载中" | tee -a "$SUMMARY_FILE"
    fetch_page "${BASE_URL}" "search=${best_url_domain}&Submit=+" "${BEST_URL_RESPONSE_FILE}" "false"
    if [ $? -ne 0 ]; then
        echo "错误: 无法获取 ${best_url_domain} 的第一页数据，跳过。" | tee -a "$SUMMARY_FILE"
        cleanup_temp_files
        continue
    fi

    # 提取最大页面数和 l 参数
    max_page=$(grep -oP 'page=\K\d+' "$BEST_URL_RESPONSE_FILE" | sort -nr 2>/dev/null | head -n 1)
    l_param=$(grep -oP "&l=\K[^']*" "$BEST_URL_RESPONSE_FILE" | head -n 1) # 修正变量名以避免与 'l' 混淆

    # 检查 max_page 是否存在且大于 1
    if [[ -n "$max_page" && "$max_page" -gt 1 ]]; then
        echo "最大 page 值是: ${max_page}" | tee -a "$SUMMARY_FILE"
        fetch_additional_pages "${best_url_domain}" "${l_param}" 2 "$max_page" "${BEST_URL_RESPONSE_FILE}"
    else
        echo "仅此一页" | tee -a "$SUMMARY_FILE"
    fi

    # 清除旧的输出文件
    find "${OUTPUT_DIR}" -maxdepth 1 -type f -name "${channel_name}_gat_*.txt" -delete
    
    # 提取频道名称和 m3u8 链接
    echo "==== 提取频道名称和 m3u8 链接结果 ====" | tee -a "$SUMMARY_FILE"
    CURRENT_OUTPUT_FILE_TEMP="${OUTPUT_DIR}/${channel_name}_temp.txt" # 临时输出文件
    grep -oP '^\s*<div style="float: left;"[^>]*>\K[^<]*(?=</div>)|\s\Khttps?[^<]*' "$BEST_URL_RESPONSE_FILE" |
        awk '{
        if ($0 ~ /http/) {
            gsub(/ /, "", $0);
            if (channel != "") {
                print channel "," $0;
            }
        } else {
            channel=$0;
        }
    }' >"${CURRENT_OUTPUT_FILE_TEMP}"

    sed -i "1i \\${channel_name},#genre#" "${CURRENT_OUTPUT_FILE_TEMP}"
    lines_count=$(($(wc -l < "${CURRENT_OUTPUT_FILE_TEMP}") - 1))
    FINAL_OUTPUT_FILE="${CHANNEL_OUTPUT_FILE_PATTERN//NUM/$lines_count}"
    mv "${CURRENT_OUTPUT_FILE_TEMP}" "${FINAL_OUTPUT_FILE}"

    echo "${channel_name}_$lines_count ：${best_url_domain}" >> "${MSG_FILE}"
    
    # 清理本次循环的临时文件
    cleanup_temp_files

done

# 添加时间戳到消息文件
sed -i "1i $(TZ='Asia/Shanghai' date +%Y/%m/%d/%H:%M:%S)\n港澳台直播源列表已更新: " "${MSG_FILE}"

# bark 通知
msg_urlencode=$(urlencode "$(cat "${MSG_FILE}")")
# 确保 ${{ secrets.BARK_SERVER }} 在 GitHub Actions 中正确配置
curl -s "${{ secrets.BARK_SERVER }}/github_actions/${msg_urlencode}?isArchive=1" || echo "Bark 通知发送失败"

rm -f "${MSG_FILE}" # 清理最终消息文件

echo "所有频道处理完毕！" | tee -a "$SUMMARY_FILE"
