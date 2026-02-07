#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
IPTV直播源清洗脚本（终极排查版 v4）
✅ 两阶段主机测速 | ✅ 频道级回退验证 | ✅ 完整URL输出 | ✅ 最小化测速请求
"""

import os
import re
import time
import json
import logging
import requests
from urllib.parse import urlparse, quote
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor, as_completed

# ================== 配置区 ==================
BASE_URL_FILE = "baseURL.txt"
OUTPUT_FILE = "live_clean.m3u"
REPORT_FILE = "report.md"

DEBUG_FILES = [
    "debug_1_merged_raw.m3u",
    "debug_2_grouped_channels.json",
    "debug_3_host_mapping.json",
    "debug_4_host_quality.json",
    "debug_5_host_ranking.md"  # 新增测速排名（含完整URL）
]

TIMEOUT = 8
MAX_WORKERS = 15
LOGO_BASE = "https://raw.githubusercontent.com/alantang1977/iptv_api/main/pic/logos/"

GROUP_RULES = [
    (r'(CCTV[-]?14|哈哈炫动|金鹰卡通|卡酷|宝宝|幼教|贝瓦|巧虎|新科动漫|小猪佩奇|汪汪队|海底小纵队|米老鼠|迪士尼|熊出没|喜羊羊)', "🧸 儿童动画"),
    (r'(央视|CCTV[0-9]*[高清]?|CGTN)', "🇨🇳 央视频道"),
    (r'(卫视|湖南|浙江|江苏|北京|广东|深圳|东方|安徽|山东|河南|湖北|四川|辽宁|东南|天津)', "📺 卫视频道"),
    (r'(翡翠|明珠|凤凰|TVB|华语|中天|东森|年代|民视|三立)', "🇭🇰 港澳台频道"),
    (r'(体育|CCTV5|高尔夫|足球|NBA|英超|西甲|欧冠)', "⚽ 体育频道"),
    (r'(电影|影院|CHC|HBO|星空|AXN|TCM|佳片)', "🎬 影视频道"),
    (r'(Discovery|国家地理|Animal Planet|BBC|NHK|DW|France24|CNN|Al Jazeera)', "🌍 国际频道"),
    (r'(教育|课堂|空中|大学|学习|国学|书画|考试)', "🎓 教育频道"),
]

# ================== 频道别名字典 ===================
CHANNEL_ALIAS_MAP = {
    # 央视
    "CCTV1综合": "CCTV1",
    "CCTV-1": "CCTV1",
    "CCTV1高清": "CCTV1",
    "CCTV1HD": "CCTV1",
    "CCTV-2财经": "CCTV2",
    "CCTV2财经": "CCTV2",
    "CCTV2高清": "CCTV2",
    "CCTV-3综艺": "CCTV3",
    "CCTV3综艺": "CCTV3",
    "CCTV-5体育": "CCTV5",
    "CCTV5体育": "CCTV5",
    "CCTV5+体育赛事": "CCTV5+",
    "CCTV5加": "CCTV5+",
    "CCTV-13新闻": "CCTV13",
    "CCTV13新闻": "CCTV13",
    "CGTN纪录": "CGTN Documentary",
    "CGTN英语": "CGTN",
    
    # 卫视
    "湖南卫视高清": "湖南卫视",
    "浙江卫视高清": "浙江卫视",
    "江苏卫视超清": "江苏卫视",
    "东方卫视高清": "东方卫视",
    "北京卫视高清": "北京卫视",
    "广东卫视高清": "广东卫视",
    "深圳卫视高清": "深圳卫视",
    
    # 港澳台
    "翡翠台": "TVB Jade",
    "明珠台": "TVB Pearl",
    "凤凰中文台": "Phoenix Chinese Channel",
    "凤凰资讯台": "Phoenix InfoNews Channel",
    "中天综合台": "CTi Variety",
    "中天新闻台": "CTi News",
    "东森新闻台": "ETTV News",
    "东森洋片台": "ETTV Foreign Movies",
    
    # 动画/少儿
    "金鹰卡通高清": "金鹰卡通",
    "卡酷少儿": "卡酷动画",
    "哈哈炫动卫视": "哈哈炫动",
    "新科动漫": "New Tang Dynasty TV",
}

# ================== 核心工具函数 ==================
def setup_logger():
    logging.basicConfig(
        level=logging.INFO,
        format='%(asctime)s | %(levelname)-8s | %(message)s',
        datefmt='%Y-%m-%d %H:%M:%S'
    )

def verify_and_log(filepath, desc, critical=False):
    abs_path = os.path.abspath(filepath)
    exists = os.path.exists(filepath)
    size = os.path.getsize(filepath) if exists else 0
    readable = False
    if exists and size > 0:
        try:
            with open(filepath, 'r', encoding='utf-8') as f:
                _ = f.read(100)
            readable = True
        except:
            pass
    
    if exists and size > 0 and readable:
        logging.info(f"✅ {desc} | 路径: {abs_path} | 大小: {size:,} bytes")
        return True
    else:
        status = []
        if not exists: status.append("不存在")
        elif size == 0: status.append("为空(0 bytes)")
        else: status.append("不可读")
        msg = f"❌ {desc} 失败! 状态: {' + '.join(status)} | 路径: {abs_path}"
        if critical:
            raise RuntimeError(msg)
        logging.error(msg)
        return False

def save_debug(content, filepath, desc):
    try:
        with open(filepath, 'w', encoding='utf-8') as f:
            if isinstance(content, str):
                f.write(content)
            else:
                json.dump(content, f, ensure_ascii=False, indent=2)
        verify_and_log(filepath, f"[中间] {desc}")
    except Exception as e:
        logging.error(f"⚠️ 保存 {desc} 失败: {e}")

def cleanup_debug_files():
    cleaned = []
    for f in DEBUG_FILES:
        if os.path.exists(f):
            try:
                os.remove(f)
                cleaned.append(f)
            except Exception as e:
                logging.warning(f"⚠️ 无法删除 {f}: {e}")
    if cleaned:
        logging.info(f"🧹 已清理 {len(cleaned)} 个中间文件")
    else:
        logging.info("ℹ️  无中间文件需清理")

# ================== 业务工具函数 ==================
def clean_url(raw): 
    return re.sub(r'[\$•].*|\s+.*', '', raw.strip()).rstrip('/?&')

def is_valid_url(u): 
    try: 
        r = urlparse(u)
        return r.scheme in ("http", "https") and bool(r.netloc)
    except: 
        return False

def get_host_key(u): 
    try: 
        p = urlparse(u)
        port = p.port or (443 if p.scheme == "https" else 80)
        return f"{p.hostname}:{port}" if p.hostname else None
    except: 
        return None

def normalize_channel_name(n):
    """三层清洗：别名字典 → 正则归一化 → 央视特规"""
    if not n or not isinstance(n, str):
        return "Unknown"
    
    original = n.strip()
    if not original:
        return "Unknown"
    
    # 第一层：查别名字典（子串匹配）
    for alias, standard in CHANNEL_ALIAS_MAP.items():
        if alias in original:
            return standard
    
    # 第二层：正则清洗
    name = original
    
    # 移除括号内容：(高清)、【官方】等
    name = re.sub(r'\s*[\(（【[].*?[\)）】\]]\s*', '', name)
    
    # 移除连接符和多余空格
    name = re.sub(r'[\s\-·•_\|]+', '', name)
    
    # 移除结尾冗余词（保留关键词如“卫视”）
    name = re.sub(
        r'(HD|FHD|UHD|4K|高清|超清|蓝光|标清|'
        r'综合|频道|直播|电视|TV|台|官方|正版|流畅|'
        r'Ch|CH|Channel|频道)*$',
        '',
        name,
        flags=re.IGNORECASE
    )
    
    # 第三层：央视/CGTN 特殊处理
    name = re.sub(r'^CCTV[-]?([0-9]+(?:\+|\s*[Kk])?)', r'CCTV\1', name, flags=re.IGNORECASE)
    name = re.sub(r'^CGTN[-\s]*', 'CGTN', name, flags=re.IGNORECASE)
    
    cleaned = name.strip()
    return cleaned if cleaned else original

def guess_group(t): 
    for pat, grp in GROUP_RULES:
        if re.search(pat, t, re.IGNORECASE): 
            return grp
    return "📺 其他频道"

def extract_logo(c):
    clean_name = re.sub(r'[^\w]', '', c).lower()
    return f"{LOGO_BASE}{clean_name}.png"

def is_valid_hls_content(txt): 
    txt = txt.strip()
    return txt.startswith("#EXTM3U") and any(k in txt for k in ["#EXTINF", "#EXT-X-STREAM-INF"])

def is_valid_hls_stream(url, timeout=TIMEOUT):
    """用于主机级测速：返回详细信息"""
    headers = {"User-Agent": "Mozilla/5.0", "Accept": "*/*"}
    start = time.time()
    try:
        try:
            h = requests.head(url, timeout=timeout//2, headers=headers, allow_redirects=True)
            if h.status_code not in (200, 206, 301, 302): 
                return {"alive": False, "latency": time.time()-start, "type": "dead"}
        except: 
            pass
        
        r = requests.get(url, timeout=timeout, headers=headers, stream=True, allow_redirects=True)
        if r.status_code != 200: 
            return {"alive": False, "latency": time.time()-start, "type": "dead"}
        
        content = b""
        for chunk in r.iter_content(512):
            content += chunk
            if len(content) > 2048: 
                break
        text = content.decode('utf-8', errors='ignore')
        latency = time.time() - start
        
        if not is_valid_hls_content(text): 
            return {"alive": False, "latency": latency, "type": "not_hls"}
        
        stream_type = "master" if "#EXT-X-STREAM-INF" in text else ("media" if ".ts" in text.lower() else "hls")
        return {"alive": True, "latency": latency, "type": stream_type}
    except Exception as e:
        return {"alive": False, "latency": time.time()-start, "type": "error", "error": str(e)}

def test_single_stream(url, timeout=TIMEOUT):
    """轻量级测速：仅验证 HLS 可用性（用于频道级回退）"""
    headers = {"User-Agent": "Mozilla/5.0", "Accept": "*/*"}
    try:
        r = requests.get(url, timeout=timeout, headers=headers, stream=True)
        if r.status_code != 200:
            return False
        content = b""
        for chunk in r.iter_content(512):
            content += chunk
            if len(content) > 2048:
                break
        text = content.decode('utf-8', errors='ignore')
        return is_valid_hls_content(text)
    except:
        return False

def parse_m3u(content):
    chs, lines = [], [l.strip() for l in content.splitlines() if l.strip()]
    i = 0
    while i < len(lines):
        if lines[i].upper().startswith("#EXTINF:"):
            name = lines[i].split(",", 1)[1] if "," in lines[i] else "Unknown"
            if i+1 < len(lines) and lines[i+1] and not lines[i+1].startswith("#"):
                url = clean_url(lines[i+1])
                if is_valid_url(url):
                    chs.append({"name": name, "url": url})
                i += 2
                continue
        i += 1
    return chs

def txt2m3u_content(txt_content: str) -> str:
    lines = txt_content.splitlines()
    group_title = ""
    m3u_lines = [
        '#EXTM3U x-tvg-url="https://live.fanmingming.com/e.xml"',
        f'# Generated by IPTV Cleaner at {time.strftime("%Y-%m-%d %H:%M:%S")}'
    ]
    logo_url_base = "https://live.fanmingming.com/tv/"

    for line in lines:
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        if line.endswith(",#genre#"):
            group_title = line[:-8].strip()
        elif "," in line and (line.count(",") == 1):
            parts = line.split(",", 1)
            channel_name = parts[0].strip()
            stream_url = parts[1].strip()
            if not stream_url.startswith(("http://", "https://")):
                continue
            tvg_id = re.sub(r'[\s\-]', '', channel_name)
            logo_url = f"{logo_url_base}{tvg_id}.png"
            m3u_lines.append(
                f'#EXTINF:-1 tvg-id="{tvg_id}" tvg-name="{tvg_id}" '
                f'tvg-logo="{logo_url}" group-title="{group_title}",{channel_name}'
            )
            m3u_lines.append(stream_url)
    return "\n".join(m3u_lines)

def detect_and_convert_to_m3u(content: str) -> str:
    stripped = content.strip()
    if not stripped:
        return ""
    
    upper_head = stripped[:200].upper()
    if "#EXTM3U" in upper_head and "#EXTINF" in upper_head:
        lines = [line for line in stripped.splitlines() if not line.strip().upper().startswith("#EXTM3U")]
        return "\n".join(["#EXTM3U"] + lines)
    else:
        return txt2m3u_content(stripped)

def load_input_urls():
    if not os.path.exists(BASE_URL_FILE):
        raise FileNotFoundError(f"❌ 配置文件未找到: {os.path.abspath(BASE_URL_FILE)}\n💡 请将 baseURL.txt 放在当前工作目录: {os.getcwd()}")
    urls = []
    with open(BASE_URL_FILE, "r", encoding="utf-8") as f:
        for i, line in enumerate(f, 1):
            raw = line.strip()
            if raw and not raw.startswith("#") and raw.startswith(("http://", "https://")):
                urls.append(raw)
            elif raw and not raw.startswith("#"):
                logging.warning(f"⚠️  忽略无效URL (第{i}行): {raw}")
    if not urls:
        raise ValueError("baseURL.txt中无有效源URL")
    return urls

def load_local_m3u_sources():
    local_dir = "baseM3U"
    if not os.path.exists(local_dir):
        logging.info("ℹ️  本地源目录 baseM3U 不存在，跳过本地文件加载")
        return []

    contents = []
    for fname in os.listdir(local_dir):
        if not fname.lower().endswith(('.txt', '.m3u')):
            continue
        fpath = os.path.join(local_dir, fname)
        try:
            with open(fpath, 'r', encoding='utf-8') as f:
                raw = f.read()
            if fname.lower().endswith('.txt'):
                m3u_content = txt2m3u_content(raw)
                logging.info(f"🔄 已转换本地 TXT 文件: {fpath}")
            else:
                m3u_content = raw
                logging.info(f"📥 已加载本地 M3U 文件: {fpath}")
            contents.append(m3u_content)
        except Exception as e:
            logging.error(f"❌ 加载本地文件失败: {fpath} | {e}")
    return contents

def fetch_and_merge_m3u_sources(urls):
    s = requests.Session()
    s.headers.update({"User-Agent": "Mozilla/5.0"})
    
    def fetch(u):
        try:
            r = s.get(u, timeout=10)
            if r.status_code == 200:
                raw_text = r.text
                converted = detect_and_convert_to_m3u(raw_text)
                if not converted.strip():
                    logging.warning(f"⚠️  远程源无有效内容（已跳过）: {u[:50]}...")
                    return []
                lines = [line for line in converted.splitlines() if not line.strip().upper().startswith("#EXTM3U")]
                return lines
            else:
                logging.warning(f"⚠️  远程源 HTTP {r.status_code}: {u[:50]}...")
        except Exception as e:
            logging.warning(f"⚠️  远程源加载失败: {u[:50]}... ({type(e).__name__})")
        return []
    
    merged = ["#EXTM3U"]
    with ThreadPoolExecutor(max_workers=min(10, len(urls))) as executor:
        futures = [executor.submit(fetch, u) for u in urls]
        for future in as_completed(futures):
            merged.extend(future.result())
    return "\n".join(merged)

def save_host_ranking(host_quality, filepath="debug_5_host_ranking.md"):
    """按延迟升序保存主机测速排名（输出完整URL）"""
    ranking = []
    for host, result in host_quality.items():
        if not result.get("alive"):
            continue
        rep_url = result.get("representative_url", "")
        latency_ms = int(result["latency"] * 1000)
        stream_type = result.get("type", "unknown")
        trials = result.get("trials", 1)
        ranking.append({
            "host": host,
            "url": rep_url,
            "latency_ms": latency_ms,
            "type": stream_type,
            "trials": trials
        })
    
    ranking.sort(key=lambda x: x["latency_ms"])
    
    lines = [
        "# 🚀 主机测速排名（按延迟升序）",
        "",
        "| 主机 | 延迟(ms) | 类型 | 尝试次数 | 测速链接（完整）|",
        "|------|----------|------|----------|------------------|"
    ]
    for item in ranking:
        # 完整 URL，用代码块包裹避免换行混乱
        url_display = f"`{item['url']}`"
        lines.append(
            f"| `{item['host']}` | **{item['latency_ms']}** | `{item['type']}` | {item['trials']} | {url_display} |"
        )
    
    try:
        with open(filepath, "w", encoding="utf-8") as f:
            f.write("\n".join(lines))
        verify_and_log(filepath, "[中间] 主机测速排名（含完整URL）")
    except Exception as e:
        logging.error(f"⚠️ 保存测速排名失败: {e}")

def send_bark_notification(title, stats, key):
    top_groups = sorted(stats['groups'].items(), key=lambda x: x[1], reverse=True)[:8]
    group_lines = [f"• {g}: {c}个" for g, c in top_groups]
    if len(stats['groups']) > 8:
        group_lines.append(f"• ...（共{len(stats['groups'])}组）")
    
    body = (
        "✅ IPTV源清洗完成\n"
        "━━━━━━━━━━━━━━━━\n"
        "📊 核心数据\n"
        f"原始频道: {stats['raw_channels']}\n"
        f"唯一主机: {stats['unique_hosts']}\n"
        f"✅ 存活主机: {stats['alive_hosts']} ({stats['survival_rate']:.1f}%)\n"
        f"📺 最终频道: {stats['final_channels']}\n"
        "\n📺 保留频道分组\n" +
        "\n".join(group_lines) +
        "\n\n💡 完整报告: report.md"
    )
    
    try:
        safe_title = quote(title, safe='')
        safe_body = quote(body, safe='')
        url = f"https://api.day.app/{key}/{safe_title}/{safe_body}?group=iptv&icon=📺&level=active"
        resp = requests.get(url, timeout=10)
        logging.info("✅ Bark通知发送成功" if resp.status_code == 200 else f"⚠️ Bark失败 (HTTP {resp.status_code})")
    except Exception as e:
        logging.error(f"❌ Bark异常: {e}")

# ================== 辅助函数：主机重试逻辑 ==================
def test_host_fallback_sequential(candidates):
    """
    对一个主机的候选URL列表串行测速，返回：
    (是否成功, 最后一次结果, 尝试次数)
    """
    for i, url in enumerate(candidates):
        res = is_valid_hls_stream(url)
        if res["alive"]:
            return True, {"latency": res["latency"], "type": res["type"], "url": url}, i + 1
    # 全部失败，返回最后一次结果
    last_res = is_valid_hls_stream(candidates[-1]) if candidates else None
    if last_res:
        return False, {"latency": last_res["latency"], "type": last_res["type"], "url": candidates[-1]}, len(candidates)
    else:
        return False, None, len(candidates)

# ================== 主流程 ==================
def main():
    setup_logger()
    logger = logging.getLogger()
    
    cwd = os.getcwd()
    logger.info(f"\n{'='*60}")
    logger.info(f"📍 脚本工作目录: {cwd}")
    logger.info(f"💡 请确认此目录包含: {BASE_URL_FILE}")
    logger.info(f"💡 所有输出文件将生成在此目录")
    logger.info(f"{'='*60}\n")
    
    try:
        test_file = ".write_check.tmp"
        with open(test_file, 'w') as f:
            f.write("dir_check")
        os.remove(test_file)
        logger.info(f"✅ 工作目录可写验证通过")
    except Exception as e:
        logger.critical(f"❌ 工作目录不可写! 请检查权限: {e}")
        return
    
    # --- 加载远程源 ---
    try:
        input_urls = load_input_urls()
        logger.info(f"📥 将从 {len(input_urls)} 个远程源合并M3U")
    except Exception as e:
        logger.error(f"❌ 远程源加载失败: {e}")
        return
    
    # --- 合并远程源 ---
    remote_content = fetch_and_merge_m3u_sources(input_urls)

    # --- 加载本地源 ---
    local_contents = load_local_m3u_sources()

    # --- 合并所有内容 ---
    all_contents = [remote_content] + local_contents
    raw_content = "\n".join(all_contents).strip()
    if not raw_content:
        logger.error("❌ 所有源（远程+本地）均为空或加载失败")
        return
    logger.info(f"🔗 总共合并了 {len(local_contents) + 1} 份源内容（1远程 + {len(local_contents)}本地）")

    save_debug(raw_content, DEBUG_FILES[0], "合并原始M3U")
    
    # --- 解析分组 ---
    raw_channels = parse_m3u(raw_content)
    logger.info(f"🧹 解析到 {len(raw_channels)} 条原始频道记录")
    
    grouped, seen = defaultdict(list), set()
    for ch in raw_channels:
        clean_name = normalize_channel_name(ch["name"])
        if ch["url"] not in seen:
            seen.add(ch["url"])
            grouped[clean_name].append({"original_name": ch["name"], "url": ch["url"]})
    logger.info(f"📦 分组后共 {len(grouped)} 个独立频道")
    save_debug(dict(grouped), DEBUG_FILES[1], "分组频道数据")
    
    # --- Host映射 ---
    host_to_urls, url_to_host = defaultdict(list), {}
    for items in grouped.values():
        for item in items:
            if (host := get_host_key(item["url"])):
                host_to_urls[host].append(item["url"])
                url_to_host[item["url"]] = host
    logger.info(f"🌐 唯一主机数: {len(host_to_urls)}")
    save_debug(dict(host_to_urls), DEBUG_FILES[2], "Host映射数据")
    
    # --- Host测速（两阶段：初筛 + 失败回查）---
    logger.info(f"⚡ 主机级两阶段测速中... (共 {len(host_to_urls)} 个主机)")

    def get_representative_url(url_list):
        """优先返回 .m3u8，否则返回第一个"""
        for u in url_list:
            if u.endswith(('.m3u8', '.m3u')):
                return u
        return url_list[0] if url_list else None

    # 准备主机数据（去重）
    host_data = {}
    for host, urls in host_to_urls.items():
        unique_urls = list(dict.fromkeys(urls))  # 保留顺序去重
        rep_url = get_representative_url(unique_urls)
        host_data[host] = {
            "all_urls": unique_urls,
            "rep_url": rep_url
        }

    host_quality = {}

    # === 第一阶段：初筛（每个主机测1个URL）===
    initial_results = {}
    with ThreadPoolExecutor(max_workers=MAX_WORKERS) as executor:
        future_to_host = {
            executor.submit(is_valid_hls_stream, data["rep_url"]): host
            for host, data in host_data.items() if data["rep_url"]
        }
        
        for future in as_completed(future_to_host):
            host = future_to_host[future]
            result = future.result()
            initial_results[host] = result
            if result["alive"]:
                # 初筛成功，直接记录
                host_quality[host] = {
                    "alive": True,
                    "latency": result["latency"],
                    "type": result["type"],
                    "representative_url": host_data[host]["rep_url"],
                    "trials": 1
                }

    # === 第二阶段：对初筛失败的主机进行重试 ===
    hosts_to_retry = []
    for host, data in host_data.items():
        if host not in host_quality:  # 初筛失败或无 rep_url
            # 收集未测过的候选 URL（最多3个，排除 rep_url）
            candidates = []
            for u in data["all_urls"]:
                if u != data["rep_url"] and u not in candidates:
                    candidates.append(u)
                    if len(candidates) >= 3:
                        break
            if candidates:
                hosts_to_retry.append((host, candidates))
            else:
                # 无其他 URL 可测，直接标记死亡
                host_quality[host] = {
                    "alive": False,
                    "latency": 999,
                    "type": "no_fallback",
                    "representative_url": data["rep_url"],
                    "trials": 1
                }

    logger.info(f"🔄 初筛失败主机数: {len(hosts_to_retry)}，开始二次测速...")

    # 二次测速
    if hosts_to_retry:
        with ThreadPoolExecutor(max_workers=MAX_WORKERS) as executor:
            future_to_retry = {}
            for host, candidates in hosts_to_retry:
                future = executor.submit(test_host_fallback_sequential, candidates)
                future_to_retry[future] = host
            
            for future in as_completed(future_to_retry):
                host = future_to_retry[future]
                success, final_result, trials = future.result()
                rep_url = host_data[host]["rep_url"]
                if success:
                    host_quality[host] = {
                        "alive": True,
                        "latency": final_result["latency"],
                        "type": final_result["type"],
                        "representative_url": final_result["url"],  # 使用成功的那个 URL
                        "trials": 1 + trials  # 初筛1次 + 重试trials次
                    }
                else:
                    # 全部失败
                    host_quality[host] = {
                        "alive": False,
                        "latency": final_result["latency"] if final_result else 999,
                        "type": final_result["type"] if final_result else "all_failed",
                        "representative_url": rep_url,
                        "trials": 1 + len(candidates)
                    }

    # 统计
    alive = sum(1 for r in host_quality.values() if r["alive"])
    survival_rate = alive / len(host_to_urls) * 100 if host_to_urls else 0
    logger.info(f"✅ 存活主机: {alive}/{len(host_to_urls)} ({survival_rate:.1f}%)")
    save_debug(host_quality, DEBUG_FILES[3], "Host测速结果（两阶段）")

    # --- 保存测速排名（完整URL）---
    save_host_ranking(host_quality, DEBUG_FILES[4])
    
    # --- 构建频道候选池（按延迟排序）---
    channel_to_candidates = {}
    for clean_name, items in grouped.items():
        candidates = []
        for item in items:
            url = item["url"]
            host = url_to_host.get(url)
            if host and host_quality.get(host, {}).get("alive"):
                latency = host_quality[host]["latency"]
                candidates.append({
                    "url": url,
                    "latency": latency,
                    "original_name": item["original_name"]
                })
        if candidates:
            # 按延迟升序（快的优先）
            candidates.sort(key=lambda x: x["latency"])
            channel_to_candidates[clean_name] = candidates
    
    # --- 第三阶段：频道级回退测速 ---
    logger.info(f"🔍 开始频道级精细测速（最多测试 {sum(len(c) for c in channel_to_candidates.values())} 个URL）...")
    final_channels = []
    
    for clean_name, candidates in channel_to_candidates.items():
        selected = None
        for cand in candidates:
            logger.debug(f"  → 测试 {clean_name}: {cand['url'][:60]}...")
            if test_single_stream(cand["url"]):
                selected = {
                    "channel": clean_name,
                    "original_name": cand["original_name"],
                    "url": cand["url"]
                }
                break
            else:
                logger.debug(f"    ✖ 失败: {cand['url'][:60]}...")
        
        if selected:
            final_channels.append(selected)
        else:
            logger.warning(f"⚠️  频道 '{clean_name}' 所有候选源均不可用，已跳过")
    
    logger.info(f"🎯 最终保留频道: {len(final_channels)}")
    
    # --- 生成M3U ---
    try:
        logger.info(f"\n📝 开始生成M3U文件...")
        with open(OUTPUT_FILE, "w", encoding="utf-8") as f:
            f.write('#EXTM3U x-tvg-url="https://live.fanmingming.com/europe.xml.gz"\n')
            for item in final_channels:
                g = guess_group(item["original_name"])
                logo = extract_logo(item["channel"])
                f.write(
                    f'#EXTINF:-1 tvg-id="{item["channel"]}" tvg-name="{item["channel"]}" '
                    f'tvg-logo="{logo}" group-title="{g}",{item["channel"]}\n'
                    f'{item["url"]}\n'
                )
        verify_and_log(OUTPUT_FILE, "[输出] 直播源M3U", critical=True)
    except Exception as e:
        logger.error(f"❌ 生成M3U失败: {e}")
        return
    
    # --- 生成报告 ---
    group_count = defaultdict(int)
    for item in final_channels:
        group_count[guess_group(item["original_name"])] += 1
    
    report = f"""# ✅ IPTV直播源清洗报告
**生成时间**: {time.strftime('%Y-%m-%d %H:%M:%S')}
**存活率**: {survival_rate:.1f}%

## 📊 核心统计
| 项目 | 数量 |
|------|------|
| 原始频道 | {len(grouped)} |
| 唯一主机 | {len(host_to_urls)} |
| 存活主机 | {alive} |
| 最终频道 | {len(final_channels)} |

## 📺 分组分布
"""
    for g, c in sorted(group_count.items(), key=lambda x: x[1], reverse=True):
        report += f"- **{g}**: {c} 个\n"
    
    try:
        with open(REPORT_FILE, "w", encoding="utf-8") as f:
            f.write(report)
        verify_and_log(REPORT_FILE, "[输出] 清洗报告")
    except Exception as e:
        logger.error(f"⚠️ 生成报告失败（不影响M3U）: {e}")
    
    # --- Bark通知 ---
    stats = {
        "raw_channels": len(grouped),
        "unique_hosts": len(host_to_urls),
        "alive_hosts": alive,
        "survival_rate": survival_rate,
        "final_channels": len(final_channels),
        "groups": dict(group_count)
    }
    
    if (key := os.getenv("BARK_DEVICE_KEY", "").strip()):
        send_bark_notification("📺 IPTV源更新成功", stats, key)
    else:
        logger.info("ℹ️  未设置 BARK_DEVICE_KEY，跳过通知")
    
    # --- 终极确认 ---
    logger.info("\n" + "="*70)
    logger.info("🔍【终极确认】请核对以下文件路径")
    logger.info("="*70)
    for desc, fname in [(" cleaned M3U", OUTPUT_FILE), ("Report", REPORT_FILE)]:
        abs_path = os.path.abspath(fname)
        if os.path.exists(fname) and os.path.getsize(fname) > 0:
            logger.info(f"✅ {desc} | {abs_path}")
        else:
            logger.error(f"❌ {desc} 未找到! | {abs_path}")
    logger.info("="*70)
    logger.info(f"📌 工作目录: {cwd}")
    logger.info("="*70 + "\n")
    
    # cleanup_debug_files()  # 排查时注释掉以保留中间文件

if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        logging.info("\n⚠️  用户中断执行")
        exit(1)
    except Exception as e:
        logging.exception(f"❌ 脚本执行异常: {e}")
        logging.info("💡 异常发生！中间文件已保留")
        exit(1)
