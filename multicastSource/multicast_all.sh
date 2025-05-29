#!/bin/bash
set -eo pipefail # Exit on error, treat pipe failures as errors

# --- Configuration ---
# API URLs
FETCH_SOURCE_URL="http://www.foodieguide.com/iptvsearch/hoteliptv.php"
FETCH_CHANNEL_LIST_URL="http://www.foodieguide.com/iptvsearch/allllist.php"

# Bark Notification Key (Replace with your actual key or use secrets for GitHub Actions)
BARK_API_KEY="X7a24UtJyBYFHt5Fma7jpP"
# BARK_SERVER_URL="https://api.day.app/${BARK_API_KEY}"
BARK_SERVER_URL="https://api.day.app/${BARK_API_KEY}" # Example, use your own

# Define 31 provinces/cities parameters
declare -A cities
cities["AnHui_mobile"]="%E5%AE%89%E5%BE%BD%E7%A7%BB%E5%8A%A8"
cities["AnHui_unicom"]="%E5%AE%89%E5%BE%BD%E8%81%94%E9%80%9A"
cities["AnHui_telecom"]="%E5%AE%89%E5%BE%BD%E7%94%B5%E4%BF%A1"
cities["BeiJing_mobile"]="%E5%8C%97%E4%BA%AC%E7%A7%BB%E5%8A%A8"
cities["BeiJing_unicom"]="%E5%8C%97%E4%BA%AC%E8%81%94%E9%80%9A"
cities["BeiJing_telecom"]="%E5%8C%97%E4%BA%AC%E7%94%B5%E4%BF%A1"
cities["ChongQing_mobile"]="%E9%87%8D%E5%BA%86%E7%A7%BB%E5%8A%A8"
cities["ChongQing_unicom"]="%E9%87%8D%E5%BA%86%E8%81%94%E9%80%9A"
cities["ChongQing_telecom"]="%E9%87%8D%E5%BA%86%E7%94%B5%E4%BF%A1"
cities["FuJian_mobile"]="%E7%A6%8F%E5%BB%BA%E7%A7%BB%E5%8A%A8"
cities["FuJian_unicom"]="%E7%A6%8F%E5%BB%BA%E8%81%94%E9%80%9A"
cities["FuJian_telecom"]="%E7%A6%8F%E5%BB%BA%E7%94%B5%E4%BF%A1"
cities["GanSu_mobile"]="%E7%94%98%E8%82%83%E7%A7%BB%E5%8A%A8"
cities["GanSu_unicom"]="%E7%94%98%E8%82%83%E8%81%94%E9%80%9A"
cities["GanSu_telecom"]="%E7%94%98%E8%82%83%E7%94%B5%E4%BF%A1"
# cities["GuangDong_mobile"]="%E5%B9%BF%E4%B8%9C%E7%A7%BB%E5%8A%A8" # Example: commented out
cities["GuangDong_unicom"]="%E5%B9%BF%E4%B8%9C%E8%81%94%E9%80%9A"
cities["GuangDong_telecom"]="%E5%B9%BF%E4%B8%9C%E7%94%B5%E4%BF%A1"
cities["GuangXi_mobile"]="%E5%B9%BF%E8%A5%BF%E7%A7%BB%E5%8A%A8"
cities["GuangXi_unicom"]="%E5%B9%BF%E8%A5%BF%E8%81%94%E9%80%9A"
cities["GuangXi_telecom"]="%E5%B9%BF%E8%A5%BF%E7%94%B5%E4%BF%A1"
cities["GuangZhou_mobile"]="%E5%B9%BF%E5%B7%9E%E7%A7%BB%E5%8A%A8"
cities["GuangZhou_unicom"]="%E5%B9%BF%E5%B7%9E%E8%81%94%E9%80%9A"
cities["GuangZhou_telecom"]="%E5%B9%BF%E5%B7%9E%E7%94%B5%E4%BF%A1"
cities["GuiZhou_mobile"]="%E8%B4%B5%E5%B7%9E%E7%A7%BB%E5%8A%A8"
cities["GuiZhou_unicom"]="%E8%B4%B5%E5%B7%9E%E8%81%94%E9%80%9A"
cities["GuiZhou_telecom"]="%E8%B4%B5%E5%B7%9E%E7%94%B5%E4%BF%A1"
cities["HaiNan_mobile"]="%E6%B5%B7%E5%8D%97%E7%A7%BB%E5%8A%A8"
cities["HaiNan_unicom"]="%E6%B5%B7%E5%8D%97%E8%81%94%E9%80%9A"
cities["HaiNan_telecom"]="%E6%B5%B7%E5%8D%97%E7%94%B5%E4%BF%A1"
cities["HeBei_mobile"]="%E6%B2%B3%E5%8C%97%E7%A7%BB%E5%8A%A8"
cities["HeBei_unicom"]="%E6%B2%B3%E5%8C%97%E8%81%94%E9%80%9A"
cities["HeBei_telecom"]="%E6%B2%B3%E5%8C%97%E7%94%B5%E4%BF%A1"
# cities["HeNan_mobile"]="%E6%B2%B3%E5%8D%97%E7%A7%BB%E5%8A%A8"
cities["HeNan_unicom"]="%E6%B2%B3%E5%8D%97%E8%81%94%E9%80%9A"
cities["HeNan_telecom"]="%E6%B2%B3%E5%8D%97%E7%94%B5%E4%BF%A1"
cities["HeiLongJiang"]="%E9%BB%91%E9%BE%99%E6%B1%9F"
# cities["HuBei_mobile"]="%E6%B9%96%E5%8C%97%E7%A7%BB%E5%8A%A8"
cities["HuBei_unicom"]="%E6%B9%96%E5%8C%97%E8%81%94%E9%80%9A"
cities["HuBei_telecom"]="%E6%B9%96%E5%8C%97%E7%94%B5%E4%BF%A1"
cities["HuNan_mobile"]="%E6%B9%96%E5%8D%97%E7%A7%BB%E5%8A%A8"
cities["HuNan_unicom"]="%E6%B9%96%E5%8D%97%E8%81%94%E9%80%9A"
cities["HuNan_telecom"]="%E6%B9%96%E5%8D%97%E7%94%B5%E4%BF%A1"
cities["JiLin"]="%E5%90%89%E6%9E%97"
cities["JiangSu_mobile"]="%E6%B1%9F%E8%8B%8F%E7%A7%BB%E5%8A%A8"
cities["JiangSu_unicom"]="%E6%B1%9F%E8%8B%8F%E8%81%94%E9%80%9A"
cities["JiangSu_telecom"]="%E6%B1%9F%E8%8B%8F%E7%94%B5%E4%BF%A1"
cities["JiangXi_mobile"]="%E6%B1%9F%E8%A5%BF%E7%A7%BB%E5%8A%A8"
cities["JiangXi_unicom"]="%E6%B1%9F%E8%A5%BF%E8%81%94%E9%80%9A"
cities["JiangXi_telecom"]="%E6%B1%9F%E8%A5%BF%E7%94%B5%E4%BF%A1"
cities["LiaoNing_mobile"]="%E8%BE%BD%E5%AE%81%E7%A7%BB%E5%8A%A8"
cities["LiaoNing_unicom"]="%E8%BE%BD%E5%AE%81%E8%81%94%E9%80%9A"
cities["LiaoNing_telecom"]="%E8%BE%BD%E5%AE%81%E7%94%B5%E4%BF%A1"
cities["NeiMengGu"]="%E5%86%85%E8%92%99"
cities["NingXia_mobile"]="%E5%AE%81%E5%A4%8F%E7%A7%BB%E5%8A%A8"
cities["NingXia_unicom"]="%E5%AE%81%E5%A4%8F%E8%81%94%E9%80%9A"
cities["NingXia_telecom"]="%E5%AE%81%E5%A4%8F%E7%94%B5%E4%BF%A1"
# cities["QingHai_mobile"]="%E9%9D%92%E6%B5%B7%E7%A7%BB%E5%8A%A8"
cities["QingHai_unicom"]="%E9%9D%92%E6%B5%B7%E8%81%94%E9%80%9A"
# cities["QingHai_telecom"]="%E9%9D%92%E6%B5%B7%E7%94%B5%E4%BF%A1"
cities["ShanDong_mobile"]="%E5%B1%B1%E4%B8%9C%E7%A7%BB%E5%8A%A8"
cities["ShanDong_unicom"]="%E5%B1%B1%E4%B8%9C%E8%81%94%E9%80%9A"
cities["ShanDong_telecom"]="%E5%B1%B1%E4%B8%9C%E7%94%B5%E4%BF%A1"
cities["ShanXi_mobile"]="%E5%B1%B1%E8%A5%BF%E7%A7%BB%E5%8A%A8"
cities["ShanXi_unicom"]="%E5%B1%B1%E8%A5%BF%E8%81%94%E9%80%9A"
cities["ShanXi_telecom"]="%E5%B1%B1%E8%A5%BF%E7%94%B5%E4%BF%A1"
cities["ShaanXi_mobile"]="%E9%99%95%E8%A5%BF%E7%A7%BB%E5%8A%A8"
cities["ShaanXi_unicom"]="%E9%99%95%E8%A5%BF%E8%81%94%E9%80%9A"
cities["ShaanXi_telecom"]="%E9%99%95%E8%A5%BF%E7%94%B5%E4%BF%A1"
cities["ShangHai_mobile"]="%E4%B8%8A%E6%B5%B7%E7%A7%BB%E5%8A%A8"
cities["ShangHai_unicom"]="%E4%B8%8A%E6%B5%B7%E8%81%94%E9%80%9A"
cities["ShangHai_telecom"]="%E4%B8%8A%E6%B5%B7%E7%94%B5%E4%BF%A1"
cities["SiChuan_mobile"]="%E5%9B%9B%E5%B7%9D%E7%A7%BB%E5%8A%A8"
cities["SiChuan_unicom"]="%E5%9B%9B%E5%B7%9D%E8%81%94%E9%80%9A"
cities["SiChuan_telecom"]="%E5%9B%9B%E5%B7%9D%E7%94%B5%E4%BF%A1"
cities["TianJin_mobile"]="%E5%A4%A9%E6%B4%A5%E7%A7%BB%E5%8A%A8"
cities["TianJin_unicom"]="%E5%A4%A9%E6%B4%A5%E8%81%94%E9%80%9A"
cities["TianJin_telecom"]="%E5%A4%A9%E6%B4%A5%E7%94%B5%E4%BF%A1"
cities["XiZang_mobile"]="%E8%A5%BF%E8%97%8F%E7%A7%BB%E5%8A%A8"
cities["XiZang_unicom"]="%E8%A5%BF%E8%97%8F%E8%81%94%E9%80%9A"
cities["XiZang_telecom"]="%E8%A5%BF%E8%97%8F%E7%94%B5%E4%BF%A1"
cities["XinJiang_mobile"]="%E6%96%B0%E7%96%86%E7%A7%BB%E5%8A%A8"
cities["XinJiang_unicom"]="%E6%96%B0%E7%96%86%E8%81%94%E9%80%9A"
cities["XinJiang_telecom"]="%E6%96%B0%E7%96%86%E7%94%B5%E4%BF%A1"
cities["YunNan_mobile"]="%E4%BA%91%E5%8D%97%E7%A7%BB%E5%8A%A8"
cities["YunNan_unicom"]="%E4%BA%91%E5%8D%97%E8%81%94%E9%80%9A"
cities["YunNan_telecom"]="%E4%BA%91%E5%8D%97%E7%94%B5%E4%BF%A1"
cities["ZheJiang_mobile"]="%E6%B5%99%E6%B1%9F%E7%A7%BB%E5%8A%A8"
cities["ZheJiang_unicom"]="%E6%B5%99%E6%B1%9F%E8%81%94%E9%80%9A"
cities["ZheJiang_telecom"]="%E6%B5%99%E6%B1%9F%E7%94%B5%E4%BF%A1"

# --- Global Variables & Initialization ---
TMP_DIR=$(mktemp -d)
# Trap to ensure cleanup on exit, HUP, INT, QUIT, TERM
trap 'echo "Cleaning up temporary directory: $TMP_DIR"; rm -rf -- "$TMP_DIR"; exit' EXIT HUP INT QUIT TERM

FINAL_RUN_SUMMARY_FILE="multicast_run_summary.txt"
MSG_FOR_BARK_FILE="${TMP_DIR}/bark_message_content.txt"
SUCCESS_DETAILS_FOR_BARK="${TMP_DIR}/bark_success_details.txt"

# Initialize/clear global logs and result arrays
> "${FINAL_RUN_SUMMARY_FILE}"
> "${MSG_FOR_BARK_FILE}"
> "${SUCCESS_DETAILS_FOR_BARK}"

updated_cities_array=()
failed_cities_array=()

# --- Functions ---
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

log_message() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "${CURRENT_CITY_DETAIL_LOG}" "${FINAL_RUN_SUMMARY_FILE}"
}

# --- Main Processing Loop ---
for city_key in "${!cities[@]}"; do
    NET_VALUE="${cities[$city_key]}"
    # Output files for this city will be in the current directory, named like AnHui_Mobile_123.txt
    # Intermediate files for this city will be in TMP_DIR
    RESPONSE_FILE="${TMP_DIR}/${city_key}_response.txt"
    UNIQUE_SEARCH_RESULTS_FILE="${TMP_DIR}/${city_key}_unique_searchresults.txt"
    SPEED_TEST_LOG="${TMP_DIR}/${city_key}_speedtest.log"
    BEST_URL_RESPONSE_FILE="${TMP_DIR}/${city_key}_besturl_response.txt"
    YT_DLP_DETAIL_LOG="${TMP_DIR}/${city_key}_ytdlp_detail.log" # More specific name
    CURL_DETAIL_LOG="${TMP_DIR}/${city_key}_curl_detail.log"   # More specific name
    VALID_URL_LIST_FILE="${TMP_DIR}/${city_key}_validurlist.txt"
    SORTED_VALID_URL_FILE="${TMP_DIR}/${city_key}_sorted_validurl.txt"
    CURL_LIST_TEMP_FILE="${TMP_DIR}/${city_key}_curl_list_temp.txt"
    YT_DLP_OUTPUT_TEMP_FILE="${TMP_DIR}/${city_key}_ytdlp_output_temp.txt"
    SPEED_TEMP_LOG_FILE="${TMP_DIR}/${city_key}_speed_temp.log" # For awk conversion

    CURRENT_CITY_DETAIL_LOG="${TMP_DIR}/${city_key}_processing_details.log"
    > "${CURRENT_CITY_DETAIL_LOG}" # Clear log for current city processing details

    log_message "==== 开始处理: ${city_key} ======"

    # Clear or create per-iteration files
    > "${RESPONSE_FILE}"
    > "${SPEED_TEST_LOG}"
    > "${YT_DLP_DETAIL_LOG}"
    > "${CURL_DETAIL_LOG}"
    > "${VALID_URL_LIST_FILE}"

    # 1. 获取初始源列表
    log_message "正在从 ${FETCH_SOURCE_URL} 获取 ${city_key} 的初始源..."
    http_code=$(curl -s -o "${RESPONSE_FILE}" -w "%{http_code}" \
        -X POST "${FETCH_SOURCE_URL}" \
        -H "Accept-Language: en-CN,en;q=0.9,zh-CN;q=0.8,zh;q=0.7,en-GB;q=0.6,en-US;q=0.5" \
        -d "search=${NET_VALUE}&Submit=+&names=Tom&city=HeZhou&url=Ca94122" \
        --connect-timeout 10 \
        --max-time 20)

    if [[ "${http_code}" -ne 200 ]] || [[ ! -s "${RESPONSE_FILE}" ]]; then
        log_message "错误: 获取 ${city_key} 初始数据失败 (HTTP: ${http_code}, 文件空: $([[ ! -s "${RESPONSE_FILE}" ]] && echo true || echo false)). 跳过."
        failed_cities_array+=("${city_key}")
        continue
    fi

    # 2. 提取源地址并整理
    awk 'BEGIN { RS = "<div class=\"result\">" ; FS = "</div>" } { if ($0 !~ /暂时失效/) { print "<div class=\"result\">" $0 "</div>" } }' "${RESPONSE_FILE}" > "${TMP_DIR}/filtered_results.html"
    grep -oP '<b><img[^>]*>\K[^<]*' "${TMP_DIR}/filtered_results.html" | grep -v '盗链' | sed 's/ //g' | sort | uniq > "${UNIQUE_SEARCH_RESULTS_FILE}"
    
    log_message "提取到的唯一搜索结果:"
    cat "${UNIQUE_SEARCH_RESULTS_FILE}" | tee -a "${CURRENT_CITY_DETAIL_LOG}"

    # 3. 将在用地址加入测速列表
    # Note: Existing files are expected to be in the format ${city_key}_*.txt in the current directory
    ipinuse=$(grep -oPm1 'http://\K[\d.]+:\d+' "./${city_key}_"*.txt 2>/dev/null || true) # Ensure command doesn't fail script if no files
    if [[ -n "${ipinuse}" ]]; then
        log_message "现有IP: ${ipinuse} 已加入测速队列."
        sed -i "1i${ipinuse}" "${UNIQUE_SEARCH_RESULTS_FILE}"
    else
        log_message "当前无 ${city_key} 在用IP，或查找失败。"
    fi

    # 4. 筛选有效性并获取完整M3U8 (up to 10)
    log_message "==== 有效地址提取与初步验证开始 ===="
    search_results_count=$(wc -l < "${UNIQUE_SEARCH_RESULTS_FILE}" | xargs)
    processed_count=0
    log_message "========= ${city_key} === 初步验证日志 =========" >> "${CURL_DETAIL_LOG}"
    
    while IFS= read -r base_url_ip; do
        [[ -z "$base_url_ip" ]] && continue # Skip empty lines
        processed_count=$((processed_count + 1))
        
        current_valid_urls_count=$(wc -l < "${VALID_URL_LIST_FILE}" | xargs)
        if [[ "${current_valid_urls_count}" -ge 10 ]]; then
            log_message "有效M3U8列表 (${VALID_URL_LIST_FILE}) 已达到10行，停止初步验证。"
            break
        fi

        log_message "[${processed_count}/${search_results_count}]: 验证 ${base_url_ip}"
        
        temp_curl_list_path="${TMP_DIR}/${city_key}_${RANDOM}_curl.list" # Unique temp file
        http_code_validate=$(curl -s -o "${temp_curl_list_path}" -w "%{http_code}" \
            -X GET "${FETCH_CHANNEL_LIST_URL}" \
            -G \
            --data-urlencode "s=${base_url_ip}" \
            --data-urlencode "y=y" \
            --compressed \
            --connect-timeout 8 \
            --max-time 20)
        
        echo -e "[${processed_count}/${search_results_count}]: ${base_url_ip} curl response code ${http_code_validate}" >> "${CURL_DETAIL_LOG}"
        cat "${temp_curl_list_path}" >> "${CURL_DETAIL_LOG}" # Append content for debugging
        echo "" >> "${CURL_DETAIL_LOG}"

        if [[ "${http_code_validate}" -ne 200 ]]; then
            log_message "验证 ${base_url_ip} 失败 (HTTP: ${http_code_validate})."
            rm -f "${temp_curl_list_path}"
            continue
        fi

        if grep -q '暂时失效' "${temp_curl_list_path}"; then
            log_message "${base_url_ip} 标记为暂时失效."
        else
            # Extract the first full M3U8 URL associated with this base_url_ip
            extracted_m3u8_url=$(grep -oP "\s\Khttps?://${base_url_ip}[^<]*" "${temp_curl_list_path}" 2>/dev/null | head -n 1)
            if [[ -n "${extracted_m3u8_url}" ]]; then
                log_message "${base_url_ip} 有效, 提取到M3U8: ${extracted_m3u8_url}"
                echo "${extracted_m3u8_url}" >> "${VALID_URL_LIST_FILE}"
            else
                log_message "${base_url_ip} 未找到对应的M3U8链接."
            fi
        fi
        rm -f "${temp_curl_list_path}"
        sleep 0.1 # Be nice to the server
    done < "${UNIQUE_SEARCH_RESULTS_FILE}"

    if [[ ! -s "${VALID_URL_LIST_FILE}" ]]; then
        log_message "错误: ${city_key} 未找到任何有效的M3U8链接进行测速. 跳过."
        failed_cities_array+=("${city_key}")
        continue
    fi

    # 5. 测试下载速度 (up to 5 successful)
    log_message "==== M3U8链接整理完成, 开始测速 (${VALID_URL_LIST_FILE}) ===="
    valid_m3u8_count=$(wc -l < "${VALID_URL_LIST_FILE}" | xargs)
    tested_m3u8_count=0
    log_message "========= ${city_key} === 详细测速日志 =========" >> "${YT_DLP_DETAIL_LOG}"

    while IFS= read -r m3u8_url_to_test; do
        [[ -z "$m3u8_url_to_test" ]] && continue
        tested_m3u8_count=$((tested_m3u8_count + 1))

        successful_speed_tests_count=$(grep -cv '测速失败' "${SPEED_TEST_LOG}" | xargs) # Count lines NOT containing '测速失败'
        if [[ "${successful_speed_tests_count}" -ge 5 ]]; then
            log_message "有效测速结果已达到5个，停止测速。"
            break
        fi
        
        log_message "[${tested_m3u8_count}/${valid_m3u8_count}]: 测速 ${m3u8_url_to_test}"
        
        # Clear temporary download files for yt-dlp for this specific URL
        rm -f "${TMP_DIR}/output.ts" "${TMP_DIR}/new-archive.txt" "${YT_DLP_OUTPUT_TEMP_FILE}"

        # Run yt-dlp with a timeout, save its output to YT_DLP_OUTPUT_TEMP_FILE and also to YT_DLP_DETAIL_LOG
        timeout 40s yt-dlp --ignore-config --no-cache-dir \
            --output "${TMP_DIR}/output.ts" \
            --download-archive "${TMP_DIR}/new-archive.txt" \
            --external-downloader ffmpeg --external-downloader-args "ffmpeg_i:-t 5" \
            "${m3u8_url_to_test}" > "${YT_DLP_OUTPUT_TEMP_FILE}" 2>&1 || true # Allow timeout/error to not kill script here

        cat "${YT_DLP_OUTPUT_TEMP_FILE}" >> "${YT_DLP_DETAIL_LOG}" # Append full output to detailed log
        echo "" >> "${YT_DLP_DETAIL_LOG}"

        if ! grep -qE "^\s?\[download\]\s+[0-9]+(\.[0-9]+)?%" "${YT_DLP_OUTPUT_TEMP_FILE}"; then
            log_message "下载失败: ${m3u8_url_to_test} (无下载进度)"
            echo "测速失败: ${m3u8_url_to_test}" >> "${SPEED_TEST_LOG}"
        else
            speed=$(grep -P "^\s?\[download\]\s+[0-9]+(\.[0-9]+)?%" "${YT_DLP_OUTPUT_TEMP_FILE}" | grep -oP 'at\s\K[0-9.]+.*(?:iB/s)?|ETA\s\K[0-9:]+$' | tail -n 1)
            speedinfo=$(grep -P "^\s?\[download\]\s+[0-9]+(\.[0-9]+)?%" "${YT_DLP_OUTPUT_TEMP_FILE}" | tail -n 1)

            if [[ -s "${TMP_DIR}/output.ts" ]] && [[ -n "${speed}" ]]; then
                log_message "测速成功: ${speedinfo}"
                echo "${speed} ${m3u8_url_to_test}" >> "${SPEED_TEST_LOG}"
            else
                log_message "测速失败 (文件小或无速度信息): ${m3u8_url_to_test}"
                echo "测速失败: ${m3u8_url_to_test}" >> "${SPEED_TEST_LOG}"
            fi
        fi
        # Clean up per-URL download files
        rm -f "${TMP_DIR}/output.ts" "${TMP_DIR}/new-archive.txt" "${YT_DLP_OUTPUT_TEMP_FILE}"
    done < "${VALID_URL_LIST_FILE}"

    if ! grep -qv '测速失败' "${SPEED_TEST_LOG}"; then # Check if any line DOES NOT contain '测速失败'
        log_message "错误: ${city_key} 没有找到有效的测速结果. 跳过."
        failed_cities_array+=("${city_key}")
        continue
    fi
    
    # 6. 排序并选择最优源
    log_message "对 ${SPEED_TEST_LOG} 中的速度进行排序..."
    grep -v '测速失败' "${SPEED_TEST_LOG}" > "${TMP_DIR}/valid_speeds.tmp"

    if grep -qE 'MiB/s|KiB/s' "${TMP_DIR}/valid_speeds.tmp"; then
        log_message "检测到速度单位 (KiB/s, MiB/s)，转换为KiB/s并降序排列."
        awk '{
            if ($1 ~ /MiB\/s/) {
                value = $1;
                sub(/MiB\/s/, "", value);
                printf "%.2f %s\n", value * 1024, $2; # Output KiB value and URL
            } else if ($1 ~ /KiB\/s/) {
                value = $1;
                sub(/KiB\/s/, "", value);
                printf "%.2f %s\n", value, $2; # Output KiB value and URL
            } else { # Fallback for other formats, print as is, might not sort correctly
                print $0
            }
        }' "${TMP_DIR}/valid_speeds.tmp" | sort -k1,1nr -k2,2 > "${SORTED_VALID_URL_FILE}"
    else # Assuming lower is better (e.g. time in ETA hh:mm:ss format)
        log_message "未检测到明确速度单位，按时间升序排列 (假设格式为 ETA hh:mm:ss)."
         # Sort based on time: first field (ETA), then second (hh:mm:ss like)
        sort -k1,1 -k2,2n "${TMP_DIR}/valid_speeds.tmp" > "${SORTED_VALID_URL_FILE}"
    fi
    
    if [[ ! -s "${SORTED_VALID_URL_FILE}" ]]; then
        log_message "错误: ${city_key} 排序后无有效源. 跳过."
        failed_cities_array+=("${city_key}")
        continue
    fi

    # Extract the host (IP:PORT) of the best URL
    best_full_url=$(awk '{print $2}' "${SORTED_VALID_URL_FILE}" | head -n 1)
    best_host_ip=$(echo "${best_full_url}" | sed -n 's|.*//\([^/]*\)/.*|\1|p')

    if [[ -z "${best_host_ip}" ]]; then
        log_message "错误: ${city_key} 无法从最优URL (${best_full_url}) 中提取主机IP. 跳过."
        failed_cities_array+=("${city_key}")
        continue
    fi
    log_message "========== 最优源域名/IP: ${best_host_ip} (来自: ${best_full_url}) =========="

    # 7. 获取最优源的完整频道列表
    log_message "正在从 ${FETCH_CHANNEL_LIST_URL} 获取 ${best_host_ip} 的完整频道列表..."
    http_code_best=$(curl -s -o "${BEST_URL_RESPONSE_FILE}" -w "%{http_code}" \
        -X GET "${FETCH_CHANNEL_LIST_URL}" \
        -G \
        --data-urlencode "s=${best_host_ip}" \
        --data-urlencode "y=y" \
        --compressed \
        --connect-timeout 10 \
        --max-time 30)

    if [[ "${http_code_best}" -ne 200 ]] || [[ ! -s "${BEST_URL_RESPONSE_FILE}" ]]; then
        log_message "错误: 获取 ${best_host_ip} 的频道列表失败 (HTTP: ${http_code_best}, 文件空: $([[ ! -s "${BEST_URL_RESPONSE_FILE}" ]] && echo true || echo false)). 跳过 ${city_key}."
        failed_cities_array+=("${city_key}")
        continue
    fi

    # 8. 生成频道列表文件 (in current directory)
    # Final output file will be in the current directory, e.g., ./AnHui_mobile_123.txt
    TEMP_CITY_OUTPUT_FILE="${TMP_DIR}/${city_key}_temp_output.txt"

    grep -oP '^\s*<div style="float: left;"[^>]*>\K[^<]*(?=</div>)|\s\Khttps?[^<]*' "${BEST_URL_RESPONSE_FILE}" |
        awk '{
            if ($0 ~ /^http/) { # If line starts with http (is a URL)
                gsub(/[[:space:]]/, "", $0); # Remove all spaces from URL
                if (channel_name != "") {
                    print channel_name "," $0;
                    channel_name = ""; # Reset channel name after printing
                }
            } else { # Line is a channel name
                channel_name=$0;
            }
        }' > "${TEMP_CITY_OUTPUT_FILE}"

    if [[ ! -s "${TEMP_CITY_OUTPUT_FILE}" ]]; then
        log_message "错误: ${city_key} 处理后未生成有效频道数据. 跳过."
        failed_cities_array+=("${city_key}")
        continue
    fi
    
    # Add header and count lines
    final_channel_count=$(wc -l < "${TEMP_CITY_OUTPUT_FILE}" | xargs)
    FINAL_OUTPUT_FILE_PATH="./${city_key}_${final_channel_count}.txt" # Saved in current dir

    {
        echo "${city_key},#genre#"
        cat "${TEMP_CITY_OUTPUT_FILE}"
    } > "${FINAL_OUTPUT_FILE_PATH}"

    log_message "${FINAL_OUTPUT_FILE_PATH} 已更新完成 (${final_channel_count}个频道)."
    updated_cities_array+=("${city_key}")
    printf "%-30s: %s\n" "${city_key}" "${best_host_ip}" >> "${SUCCESS_DETAILS_FOR_BARK}"


    # Call external script if it exists and is executable
    if [[ -x "../rtp2m3u.sh" ]]; then
        log_message "调用 ../rtp2m3u.sh 处理 ${FINAL_OUTPUT_FILE_PATH}"
        "../rtp2m3u.sh" "${FINAL_OUTPUT_FILE_PATH}"
        log_message "${city_key}_${final_channel_count}.m3u (由rtp2m3u.sh生成) 应已更新完成."
    else
        log_message "警告: ../rtp2m3u.sh 不存在或不可执行。"
    fi
    
    log_message "==== ${city_key} 处理完成 ===="

done # End of main city loop

# --- Final Summary and Notification ---
echo "------------------------------------------------------" | tee -a "${FINAL_RUN_SUMMARY_FILE}"
echo "脚本执行完毕." | tee -a "${FINAL_RUN_SUMMARY_FILE}"
echo "成功更新的城市列表 (${#updated_cities_array[@]}个): ${updated_cities_array[*]}" | tee -a "${FINAL_RUN_SUMMARY_FILE}"
echo "未能更新的城市列表 (${#failed_cities_array[@]}个): ${failed_cities_array[*]}" | tee -a "${FINAL_RUN_SUMMARY_FILE}"

# Prepare Bark message content
{
    echo "📺 IPTV源更新报告"
    echo "更新时间: $(TZ='Asia/Shanghai' date +'%Y/%m/%d %H:%M:%S')"
    echo ""
    echo "✅ ${#updated_cities_array[@]}个省市直播源已更新:"
    if [[ -s "${SUCCESS_DETAILS_FOR_BARK}" ]]; then
        cat "${SUCCESS_DETAILS_FOR_BARK}"
    else
        echo "  (无详细成功列表)"
    fi
    echo ""
    if [[ "${#failed_cities_array[@]}" -gt 0 ]]; then
        echo "❌ ${#failed_cities_array[@]}个省市数据未更新:"
        printf "  %s\n" "${failed_cities_array[@]}"
    else
        echo "🎉 所有已配置城市均已成功更新！"
    fi
} > "${MSG_FOR_BARK_FILE}"

# Send Bark notification
if [[ -n "${BARK_API_KEY}" ]] && [[ "${BARK_API_KEY}" != "YOUR_BARK_KEY_HERE" ]]; then
    log_message "正在发送Bark通知..."
    bark_title_encoded=$(urlencode "IPTV源更新完成")
    bark_body_encoded=$(urlencode "$(cat "${MSG_FOR_BARK_FILE}")")
    
    bark_full_url="${BARK_SERVER_URL}/${bark_title_encoded}/${bark_body_encoded}?isArchive=1&group=IPTVUpdates"
    
    # Using -L to follow redirects, common with notification services
    curl_response_code=$(curl -s -L -o "${TMP_DIR}/bark_response.txt" -w "%{http_code}" "${bark_full_url}")
    if [[ "${curl_response_code}" -eq 200 ]]; then
        log_message "Bark通知发送成功."
    else
        log_message "错误: Bark通知发送失败 (HTTP: ${curl_response_code}). 响应内容:"
        cat "${TMP_DIR}/bark_response.txt" | tee -a "${FINAL_RUN_SUMMARY_FILE}"
    fi
else
    log_message "未配置有效的Bark API Key，跳过通知。"
fi

log_message "脚本结束. 临时文件目录 ${TMP_DIR} 将被自动清理."
# Trap will clean TMP_DIR on exit.
# rm -f "${MSG_FOR_BARK_FILE}" # This is inside TMP_DIR, so trap will get it.
# rm -f "${SUCCESS_DETAILS_FOR_BARK}" # Also in TMP_DIR.

exit 0
