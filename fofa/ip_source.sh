#!/bin/bash
# ============================================================================
# ip_source.sh — 可插拔的 udpxy 候选 IP 数据源
#
# 设计目标：
#   1. 本地存活池优先（ip_pool/<city>.txt），不再依赖任何引擎的实时额度
#   2. 外部引擎（ZoomEye / FOFA）仅作为"尽力而为"的可选补种，默认关闭
#   3. 每个城市的存活池由每次测速的真实结果回写维护，死一个补一个
#
# 重要说明（2026-12 实测）：
#   - FOFA：Web 0/300、API 0/0，额度耗尽；网页现在"登录可看"，免登录失效
#   - ZoomEye API v2：提供的 API key 返回 401 API key not recognized（失效）
#   - ZoomEye 匿名接口：仅支持纯 title:udpxy，不能按省份过滤、不返回端口，
#     且命中的 body 不含 udpxy（误命中严重），故默认不启用（zoomeye 需显式开启）
#   结论：外部源当前都不可靠，主力必须是"本地池 + 存活回写"
#
# 对外接口：
#   source_ip_source_init <ip_dir>                # 初始化目录，需在 main 前调用
#   get_candidate_ips <city> <query> <outfile>    # 生成候选 IP 到 outfile，成功返回 0
#   save_survivor_ips <city> <resultfile>         # 测速后把存活 IP 回写池子
#   seed_pool_from_templates                      # 首次运行：从 52 城模板初始化池子
#
# 依赖：bash 4+、curl、python3、grep -P、sort、awk、nc
# ============================================================================

# 被单独 source 时也要能定位脚本目录（addressupdate.sh 会先定义，此处兜底）
SCRIPT_DIR="${SCRIPT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"

# ---- Python 解释器探测（GitHub Actions 只有 python3，本地可能是 python3.11）----
PY_BIN="${PY_BIN:-}"
if [ -z "$PY_BIN" ]; then
    for _py in python3.11 python3 python; do
        if command -v "$_py" >/dev/null 2>&1; then PY_BIN="$_py"; break; fi
    done
fi
PY_BIN="${PY_BIN:-python3}"

# ---- 可调参数（也可用环境变量覆盖）----
IPOOL_DIR="${IPOOL_DIR:-./ip_pool}"                # 存活池目录
SOURCE_MODE="${SOURCE_MODE:-auto}"                 # auto(默认) | pool | fofa | zoomeye
FOFA_REFRESH_DAYS="${FOFA_REFRESH_DAYS:-30}"       # FOFA 补种间隔（天，默认每月1次）
POOL_MAX_IPS="${POOL_MAX_IPS:-80}"                 # 每城市池上限
UA="Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"

source_ip_source_init() {
    IP_DIR="${1:-./ip}"
    mkdir -p "$IPOOL_DIR" "$IP_DIR"
}

# 从 query 里提取 region（英文省名），供 ZoomEye 组合查询
_extract_region() {
    local query="$1" region=""
    region=$(printf '%s' "$query" | grep -oP 'region=\\?"\K[^"\\]+' | head -1)
    printf '%s' "$region"
}

# ---- ZoomEye 匿名接口补种（无需 key，默认关闭）----
# 文档: https://www.zoomeye.org/agent.md ；匿名限额 10 次/分钟/IP
# 实测：匿名接口不支持省份过滤、不返回端口；title:udpxy 误命中严重，
#       仅 header:"udpxy" 为真特征但数量很少。故仅作尽力而为补种。
_fetch_zoomeye() {
    local city="$1" query="$2" outfile="$3"
    local zq='header:"udpxy"'          # 唯一实测为真的 udpxy 特征
    local enc; enc=$("$PY_BIN" -c 'import urllib.parse,sys;print(urllib.parse.quote(sys.argv[1]))' "$zq")

    local resp; resp=$(curl -sS --max-time 25 -A "$UA" \
        "https://www.zoomeye.org/api/search?q=$enc" 2>/dev/null)
    [ -z "$resp" ] && return 1

    # 匿名接口不返回端口：对每个 IP 试常见 udpxy 端口，后续 nc 会筛掉不通的
    printf '%s' "$resp" | "$PY_BIN" -c '
import sys,json
try:
    d=json.load(sys.stdin)
except Exception:
    sys.exit(1)
if d.get("status")!=200: sys.exit(1)
PORTS=(4022,8080,8000,9999,5140)
n=0
for m in d.get("matches",[]):
    ip=m.get("ip") or ""
    if not ip: continue
    port=m.get("port")
    if port:
        print(f"{ip}:{port}"); n+=1
    else:
        for p in PORTS:
            print(f"{ip}:{p}"); n+=1
sys.exit(0 if n>0 else 1)
' > "$outfile" 2>/dev/null
    return $?
}

# ---- 首次运行：从现有 52 城模板初始化每个城市的存活池 ----
seed_pool_from_templates() {
    local tpl_dir="${1:-../multicastSource}"
    mkdir -p "$IPOOL_DIR"
    [ -d "$tpl_dir" ] || return 1
    local seeded=0
    for tpl in "$tpl_dir"/*.txt; do
        [ -f "$tpl" ] || continue
        local city; city=$(basename "$tpl" .txt)
        local pool="${IPOOL_DIR}/${city}.txt"
        [ -s "$pool" ] && continue     # 已有池子不覆盖
        grep -oE 'https?://[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+:[0-9]+' "$tpl" \
            | sed -E 's#https?://##' | sort -u > "$pool"
        [ -s "$pool" ] && seeded=$((seeded+1))
    done
    echo "[ip_source] 从模板初始化存活池：$seeded 个城市"
}

# ---- FOFA 补种：优先用签名 API（免 Cookie），网页抓取作兜底 ----
# FOFA_API_MODE: api(默认) | web | off
#   api — 用 fofa_api.py 复刻前端应用级凭据签名，直接调 /v1/search，不依赖 Cookie
#   web — 原 Cookie 爬网页方式（Cookie 过期即失效）
FOFA_API_MODE="${FOFA_API_MODE:-api}"
_fetch_fofa() {
    local city="$1" query="$2" outfile="$3"
    local b64; b64=$(printf '%s' "$query" | tr -d "'" | base64 -w 0)

    # 首选：签名 API（免 Cookie）
    if [ "$FOFA_API_MODE" = "api" ] && [ -f "${SCRIPT_DIR}/fofa_api.py" ]; then
        # fofa_api.py 自动从环境变量 FOFA_TOKEN / FOFA_COOKIE 读取登录态
        # --filter-type last_year：你在浏览器验证有效的参数；脚本自带 45012 限流退避
        local extra=()
        [ -n "${FOFA_FILTER_TYPE:-last_year}" ] && extra+=(--filter-type "${FOFA_FILTER_TYPE:-last_year}")
        if "$PY_BIN" "${SCRIPT_DIR}/fofa_api.py" --qbase64 "$b64" \
                --size "${FOFA_API_SIZE:-40}" \
                --retries "${FOFA_RETRIES:-3}" --backoff "${FOFA_BACKOFF:-8}" \
                "${extra[@]}" \
                > "$outfile" 2>"${IP_DIR}/fofa_api.err"; then
            if [ -s "$outfile" ]; then
                # 城市间节流，避免连续请求触发 45012
                [ -n "${FOFA_REQUEST_DELAY:-}" ] && sleep "${FOFA_REQUEST_DELAY}"
                return 0
            fi
        fi
        # API 失败时回退网页方式
        echo "[ip_source] $city: FOFA API 失败，回退网页方式: $(head -c 150 "${IP_DIR}/fofa_api.err" 2>/dev/null)" >&2
    fi

    # 兜底：原 Cookie 爬网页
    [ "$FOFA_API_MODE" = "off" ] && return 1
    local url="https://en.fofa.info/result?qbase64=$b64"
    local html="${IP_DIR}/fofa_search_result.html"
    curl -s -L -o "$html" "$url" -H "Cookie: ${FOFA_COOKIE:-}" || return 1
    [ -s "$html" ] || return 1
    grep -q "errorPage\|登录可看\|立即登录" "$html" && return 1
    grep -oE '[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+:[0-9]+' "$html" | sort -u > "$outfile"
    [ -s "$outfile" ]
}

# ---- 主接口：生成候选 IP ----
# 语义：池子里的历史 IP 永远 Inclusion；只有池子为空/过期且 mode 允许时才联网补种
get_candidate_ips() {
    local city="$1" query="$2" outfile="$3"
    local pool="${IPOOL_DIR}/${city}.txt"
    local stamp="${IPOOL_DIR}/${city}.stamp"
    : > "$outfile"

    # 1) 本地池种子（永远纳入）
    if [ -f "$pool" ] && [ -s "$pool" ]; then
        cat "$pool" >> "$outfile"
    fi

    # 2) 判断是否该补种（默认每月 1 次，配合 FOFA 300次/月免费额度）
    local need_refresh=0
    if [ ! -f "$stamp" ]; then
        need_refresh=1
    else
        local last; last=$(cat "$stamp" 2>/dev/null)
        local now; now=$(date +%s)
        local interval=$(( FOFA_REFRESH_DAYS * 86400 ))
        [ $(( now - last )) -ge $interval ] && need_refresh=1
    fi

    # 3) 补种（受 mode 控制；失败不影响主流程）
    if [ "$need_refresh" -eq 1 ] && [ "$SOURCE_MODE" != "pool" ]; then
        local fresh="${IP_DIR}/${city}_fresh.txt"
        : > "$fresh"
        # auto/fofa：优先 FOFA Web（月初重置的免费额度，低频用不完）
        if [ "$SOURCE_MODE" = "auto" ] || [ "$SOURCE_MODE" = "fofa" ]; then
            _fetch_fofa "$city" "$query" "$fresh" && {
                cat "$fresh" >> "$outfile"
                echo "[ip_source] $city: FOFA 补种 $(wc -l < "$fresh") 条"
            }
        fi
        # zoomeye：显式开启的尽力而为补种（实测质量差，默认不用）
        if [ "$SOURCE_MODE" = "zoomeye" ]; then
            _fetch_zoomeye "$city" "$query" "$fresh" && {
                cat "$fresh" >> "$outfile"
                echo "[ip_source] $city: ZoomEye 补种 $(wc -l < "$fresh") 条"
            }
        fi
        # 只有真的补到新 IP 才写时间戳；失败则下次运行重试（不浪费月初额度）
        if [ -s "$fresh" ]; then
            date +%s > "$stamp"
        fi
        rm -f "$fresh"
    fi

    # 4) 兜底：池子+补种都空，用模板里正在用的 IP（保证脚本至少能跑）
    if [ ! -s "$outfile" ]; then
        local tpl="../multicastSource/${city}.txt"
        [ -f "$tpl" ] && grep -oE 'https?://[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+:[0-9]+' "$tpl" \
            | sed -E 's#https?://##' | sort -u > "$outfile"
    fi

    # 5) 规范化 + 去重 + 限量
    sort -u "$outfile" | grep -E '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+:[0-9]+$' \
        | head -n "$POOL_MAX_IPS" > "${outfile}.tmp"
    mv "${outfile}.tmp" "$outfile"
    [ -s "$outfile" ]
}

# ---- 测速后回写存活池 ----
save_survivor_ips() {
    local city="$1" resultfile="$2"   # resultfile 格式: "IP:端口 速度"
    local pool="${IPOOL_DIR}/${city}.txt"
    mkdir -p "$IPOOL_DIR"
    [ -f "$resultfile" ] || return 0
    local merged="${pool}.tmp"
    {
        [ -f "$pool" ] && cat "$pool"
        awk '{print $1}' "$resultfile"
    } | grep -E '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+:[0-9]+$' \
      | sort -u | head -n "$POOL_MAX_IPS" > "$merged"
    mv "$merged" "$pool"
    echo "[ip_source] $city: 存活池更新为 $(wc -l < "$pool") 条"
}
