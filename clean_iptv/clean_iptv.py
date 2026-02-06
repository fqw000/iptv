#!/usr/bin/env python3
# -*- coding: utf-8 -*-

import re
import sys
import time
import logging
from urllib.parse import urlparse
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor, as_completed

import requests

# ------------------ 配置 ------------------
OUTPUT_FILE = "live_clean.m3u"
TIMEOUT = 5
MAX_WORKERS = 15
FINAL_PER_CHANNEL = 1
BARK_DEVICE_KEY = "X7a24UtJyBYFHt5Fma7jpP" 
BARK_TITLE = "📺 Update Clean IPTV List "

# 分组规则（顺序敏感，先匹配优先）
GROUP_RULES = [
    (r'(CCTV[-]?14|哈哈炫动|金鹰卡通|卡酷|宝宝|幼教|贝瓦|巧虎|新科动漫)', "🧸 儿童动画"),
    (r'(央视|CCTV[0-9]*[高清]?|CGTN)', "🇨🇳 央视频道"),
    (r'(卫视|湖南|浙江|江苏|北京|广东|深圳|东方|安徽|山东|河南|湖北|四川|辽宁|东南|天津)', "📺 卫视频道"),
    (r'(翡翠|明珠|凤凰|TVB|华语|中天|东森|年代|民视|三立)', "🇭🇰 港澳台频道"),
    (r'(体育|CCTV5|高尔夫|足球|NBA|英超|西甲|欧冠)', "⚽ 体育频道"),
    (r'(电影|影院|CHC|HBO|星空|AXN|TCM|佳片)', "🎬 影视频道"),
    (r'(动画|儿童|少儿|动漫|卡通|小猪佩奇|汪汪队|海底小纵队|米老鼠|迪士尼|熊出没|喜羊羊)', "🧸 儿童动画"),
    (r'(Discovery|国家地理|Animal Planet|BBC|NHK|DW|France24|CNN|Al Jazeera)', "🌍 国际频道"),
    (r'(教育|课堂|空中|大学|学习|国学|书画|考试)', "🎓 教育频道"),
]

LOGO_BASE = "https://raw.githubusercontent.com/alantang1977/iptv_api/main/pic/logos/"

# ------------------ 工具函数 ------------------

def setup_logger():
    logging.basicConfig(
        level=logging.INFO,
        format='%(asctime)s - %(levelname)s - %(message)s',
        datefmt='%Y-%m-%d %H:%M:%S'
    )

def load_input_urls(file_path: str = "baseURL.txt") -> list[str]:
    urls = []
    try:
        with open(file_path, "r", encoding="utf-8") as f:
            for line_num, line in enumerate(f, 1):
                raw = line.strip()
                if not raw or raw.startswith("#"):
                    continue
                if raw.startswith(("http://", "https://")):
                    urls.append(raw)
                else:
                    logging.warning(f"⚠️ 忽略无效 URL (第 {line_num} 行): {raw}")
    except FileNotFoundError:
        logging.error(f"❌ 配置文件未找到: {file_path}")
        sys.exit(1)
    except Exception as e:
        logging.error(f"❌ 读取 {file_path} 时出错: {e}")
        sys.exit(1)
    
    if not urls:
        logging.error("❌ baseURL.txt 中未找到有效 URL")
        sys.exit(1)
    return urls

def fetch_and_merge_m3u_sources(url_list: list[str]) -> str:
    merged_lines = ["#EXTM3U"]
    session = requests.Session()
    session.headers.update({"User-Agent": "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36"})

    def fetch_one(url):
        try:
            resp = session.get(url, timeout=10)
            if resp.status_code == 200:
                lines = resp.text.splitlines()
                # 过滤掉 #EXTM3U 行（保留合并后首行即可）
                filtered = [line for line in lines if not line.strip().upper().startswith("#EXTM3U")]
                return filtered
        except Exception as e:
            logging.warning(f"⚠️ 源加载失败: {url} ({e})")
        return []

    with ThreadPoolExecutor(max_workers=min(10, len(url_list))) as executor:
        futures = [executor.submit(fetch_one, url) for url in url_list]
        for future in futures:
            lines = future.result()
            merged_lines.extend(lines)

    return "\n".join(merged_lines)

def normalize_channel_name(name: str) -> str:
    name = re.sub(r'\s+', '', name)
    name = re.sub(r'[高清HD标清]+', '', name)
    return name.strip()

def guess_group(title: str) -> str:
    for pattern, group in GROUP_RULES:
        if re.search(pattern, title, re.IGNORECASE):
            return group
    return "📺 其他频道"

def is_valid_url(url: str) -> bool:
    try:
        result = urlparse(url)
        return all([result.scheme in ("http", "https"), result.netloc])
    except Exception:
        return False

def get_host_key(url: str) -> str | None:
    try:
        parsed = urlparse(url)
        if not parsed.hostname:
            return None
        port = parsed.port or (443 if parsed.scheme == "https" else 80)
        return f"{parsed.hostname}:{port}"
    except Exception:
        return None

def extract_logo(channel: str) -> str:
    safe_name = re.sub(r'[^\w]', '', channel).lower()
    return f"{LOGO_BASE}{safe_name}.png"

def is_valid_hls_m3u8(content: str) -> bool:
    content = content.strip()
    return (
        content.startswith("#EXTM3U") and
        ("#EXTINF" in content or "#EXT-X-STREAM-INF" in content or "#EXT-X-TARGETDURATION" in content)
    )

def lightweight_hls_test(url: str) -> dict:
    headers = {"User-Agent": "VLC/3.0"}
    try:
        if url.endswith(('.m3u8', '.m3u')):
            resp = requests.get(url, timeout=TIMEOUT, headers=headers)
            if resp.status_code == 200:
                text = resp.text[:1024]
                if is_valid_hls_m3u8(text):
                    latency = resp.elapsed.total_seconds()
                    return {"url": url, "alive": True, "latency": latency}
        else:
            start = time.time()
            resp = requests.head(url, timeout=TIMEOUT, headers=headers)
            if resp.status_code in (200, 206):
                latency = time.time() - start
                return {"url": url, "alive": True, "latency": latency}
    except Exception:
        pass
    return {"url": url, "alive": False, "latency": float('inf')}

def parse_m3u(content: str):
    lines = content.strip().splitlines()
    channels = []
    i = 0
    while i < len(lines):
        line = lines[i].strip()
        if line.startswith("#EXTINF"):
            name = line.split(",", 1)[1] if "," in line else "Unknown"
            if i + 1 < len(lines):
                url = lines[i + 1].strip()
                if url and not url.startswith("#") and is_valid_url(url):
                    if url.lower().startswith(("http://", "https://")):
                        channels.append({"name": name, "url": url})
                        i += 2
                        continue
        i += 1
    return channels

def send_bark_notification(title: str, body: str, device_key: str, is_archive: bool = True):
    """发送 Bark 通知，自动处理 URL 编码"""
    import urllib.parse
    try:
        encoded_title = urllib.parse.quote(title, safe='')
        encoded_body = urllib.parse.quote(body, safe='')
        archive_param = "&isArchive=1" if is_archive else ""
        url = f"https://api.day.app/{device_key}/{encoded_title}/{encoded_body}?group=iptv{archive_param}"
        
        resp = requests.get(url, timeout=10)
        if resp.status_code == 200:
            logging.info("✅ Bark 通知发送成功")
        else:
            logging.warning(f"⚠️ Bark 通知失败 (HTTP {resp.status_code})")
    except Exception as e:
        logging.error(f"❌ Bark 发送异常: {e}")
        

# ------------------ 主逻辑 ------------------

def main():
    setup_logger()
    logger = logging.getLogger()

    # 1. 加载源地址
    input_urls = load_input_urls("baseURL.txt")
    logger.info(f"📥 将从 {len(input_urls)} 个源合并 M3U")

    # 2. 合并所有源
    raw_content = fetch_and_merge_m3u_sources(input_urls)
    if not raw_content.strip():
        logger.error("❌ 所有源均为空或加载失败")
        sys.exit(1)

    # 3. 解析频道
    raw_channels = parse_m3u(raw_content)
    logger.info(f"🧹 解析到 {len(raw_channels)} 条原始频道记录")

    # 4. 按频道名分组 + URL 去重
    grouped = defaultdict(list)
    seen_urls = set()
    for ch in raw_channels:
        clean_name = normalize_channel_name(ch["name"])
        url = ch["url"]
        if url in seen_urls:
            continue
        seen_urls.add(url)
        grouped[clean_name].append({
            "original_name": ch["name"],
            "url": url
        })

    logger.info(f"📦 分组后共 {len(grouped)} 个独立频道")

    # 5. 构建 Host 映射
    host_to_urls = defaultdict(list)
    url_to_host = {}
    for items in grouped.values():
        for item in items:
            url = item["url"]
            host = get_host_key(url)
            if host:
                host_to_urls[host].append(url)
                url_to_host[url] = host

    logger.info(f"🌐 发现 {len(host_to_urls)} 个唯一主机（Host）")

    # 6. 为每个 Host 选代表 URL（优先 .m3u8）
    representative_urls = []
    for host, urls in host_to_urls.items():
        m3u8_urls = [u for u in urls if u.endswith(('.m3u8', '.m3u'))]
        rep_url = m3u8_urls[0] if m3u8_urls else urls[0]
        representative_urls.append(rep_url)

    # 7. 并发测速 Host
    logger.info("⚡ 对每个 Host 进行轻量测速...")
    host_quality = {}
    with ThreadPoolExecutor(max_workers=MAX_WORKERS) as executor:
        future_to_host = {
            executor.submit(lightweight_hls_test, url): url_to_host[url]
            for url in representative_urls
        }
        alive_hosts = 0
        for future in as_completed(future_to_host):
            host = future_to_host[future]
            res = future.result()
            host_quality[host] = res
            if res["alive"]:
                alive_hosts += 1

    logger.info(f"✅ {alive_hosts}/{len(representative_urls)} 个 Host 可用")

    # 8. 生成最终频道列表
    final_channels = []
    for channel, items in grouped.items():
        valid_items = []
        for item in items:
            url = item["url"]
            host = url_to_host.get(url)
            if host and host_quality.get(host, {}).get("alive", False):
                latency = host_quality[host]["latency"]
                valid_items.append((latency, item))
        if valid_items:
            valid_items.sort(key=lambda x: x[0])
            best_item = valid_items[0][1]
            final_channels.append({
                "channel": channel,
                "original_name": best_item["original_name"],
                "url": best_item["url"]
            })

    logger.info(f"🎯 最终保留 {len(final_channels)} 个高质量频道")

    # 9. 输出标准 M3U
    with open(OUTPUT_FILE, "w", encoding="utf-8") as f:
        f.write('#EXTM3U\n')
        for ch in final_channels:
            group = guess_group(ch["original_name"])
            logo = extract_logo(ch["channel"])
            extinf_line = (
                f'#EXTINF:-1 tvg-id="{ch["channel"]}" '
                f'tvg-name="{ch["channel"]}" '
                f'tvg-logo="{logo}" '
                f'group-title="{group}",{ch["channel"]}'
            )
            f.write(extinf_line + '\n')
            f.write(ch["url"] + '\n')

    logger.info(f"🎉 输出完成: {OUTPUT_FILE}")

    # 10. 检测报告及消息推送
    # ====== 生成检测报告 ======
    report_lines = [
        "✅ IPTV 源清洗完成",
        f"原始频道数: {len(grouped)}",
        f"唯一主机数: {len(host_to_urls)}",
        f"存活主机数: {alive_hosts}",
        f"最终频道数: {len(final_channels)}",
        "",
        "📊 分组统计:"
    ]

    # 统计各 group 频道数
    group_count = defaultdict(int)
    for ch in final_channels:
        group = guess_group(ch["original_name"])
        group_count[group] += 1

    for group, count in sorted(group_count.items()):
        report_lines.append(f"  • {group}: {count} 个")

    report_text = "\n".join(report_lines)

    # 保存 report.md（供调试或 artifact 使用）
    report_path = os.path.join(SCRIPT_DIR, "report.md")
    with open(report_path, "w", encoding="utf-8") as f:
        f.write("```\n" + report_text + "\n```\n")

    # === 新增：发送 Bark 通知 ===
    bark_key = os.getenv("BARK_DEVICE_KEY") or BARK_DEVICE_KEY
    if bark_key and bark_key != "X7a24UtJyBYFHt5Fma7jpP":  # 避免默认值误发
        send_bark_notification(
            title="IPTV 源更新完成",
            body=report_text,
            device_key=bark_key,
            is_archive=True
        )
    else:
        logging.info("ℹ️ 未配置 BARK_DEVICE_KEY，跳过通知")

if __name__ == "__main__":
    main()
