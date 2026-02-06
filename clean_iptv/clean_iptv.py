#!/usr/bin/env python3
# -*- coding: utf-8 -*-

import re
import os
import sys
import time
import logging
from urllib.parse import urlparse
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor, as_completed

import requests

# ------------------ 配置 ------------------
INPUT_URL = "https://raw.githubusercontent.com/alantang1977/iptv_api/refs/heads/main/output/live_ipv4.m3u"
OUTPUT_FILE = "./live_clean.m3u"
TIMEOUT = 5  # 秒
MAX_WORKERS = 15
FINAL_PER_CHANNEL = 1  # 每频道最终保留数

# 分组关键词匹配（顺序敏感，先匹配的优先）
GROUP_RULES = [
    (r'(CCTV[-]?14|哈哈炫动|金鹰卡通|卡酷|宝宝|幼教|贝瓦|巧虎)', "🧸 儿童动画"),
    (r'(央视|CCTV[0-9]*[高清]?|CGTN)', "🇨🇳 央视频道"),
    (r'(卫视|湖南|浙江|江苏|北京|广东|深圳|东方|安徽|山东|河南|湖北|四川|辽宁|东南|天津)', "📺 卫视频道"),
    (r'(翡翠|明珠|凤凰|TVB|华语|中天|东森|年代|民视|三立)', "🇭🇰 港澳台频道"),
    (r'(体育|CCTV5|高尔夫|足球|NBA|英超|西甲|欧冠)', "⚽ 体育频道"),
    (r'(电影|影院|CHC|HBO|星空|AXN|TCM|佳片)', "🎬 影视频道"),
    (r'(动画|儿童|少儿|动漫|卡通|小猪佩奇|汪汪队|海底小纵队|米老鼠|迪士尼)', "🧸 儿童动画"),
    (r'(Discovery|国家地理|Animal Planet|BBC|NHK|DW|France24|CNN|BBC|Al Jazeera)', "🌍 国际频道"),
    (r'(教育|课堂|空中|大学|学习|国学|书画|考试)', "🎓 教育频道"),
]

LOGO_BASE = "https://raw.githubusercontent.com/alantang1977/iptv_api/main/pic/logos/"

# ------------------ 工具函数 ------------------

def normalize_channel_name(name: str) -> str:
    """清理频道名：去空格、统一命名"""
    name = re.sub(r'\s+', '', name)
    name = re.sub(r'[高清HD标清]+', '', name)
    return name.strip()

def guess_group(title: str) -> str:
    title_clean = title.lower()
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
    """轻量 HLS 探测：只验证 m3u8 内容合法性，不下载 TS"""
    headers = {"User-Agent": "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Safari/537.36"}
    try:
        # 优先对 .m3u8 做内容检查
        if url.endswith(('.m3u8', '.m3u')):
            resp = requests.get(url, timeout=TIMEOUT, headers=headers)
            if resp.status_code == 200:
                text = resp.text[:1024]  # 只读前 1KB
                if is_valid_hls_m3u8(text):
                    latency = resp.elapsed.total_seconds()
                    return {"url": url, "alive": True, "latency": latency}
        else:
            # 非 m3u8：简单连通性测试（如直连 TS）
            start = time.time()
            resp = requests.head(url, timeout=TIMEOUT, headers=headers)
            if resp.status_code in (200, 206):
                latency = time.time() - start
                return {"url": url, "alive": True, "latency": latency}
    except Exception:
        pass
    return {"url": url, "alive": False, "latency": float('inf')}

# ------------------ M3U 解析 ------------------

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
                    # 过滤非 HTTP(S) 协议
                    if not url.lower().startswith(("http://", "https://")):
                        i += 2
                        continue
                    channels.append({"name": name, "url": url})
                    i += 2
                    continue
        i += 1
    return channels

# ------------------ 主逻辑 ------------------

def main():
    logging.basicConfig(level=logging.INFO, format='%(asctime)s - %(levelname)s - %(message)s')
    logger = logging.getLogger()

    # 1. 下载原始 M3U
    logger.info("📥 下载原始 M3U 文件...")
    try:
        resp = requests.get(INPUT_URL, timeout=10)
        resp.raise_for_status()
        raw_content = resp.text
    except Exception as e:
        logger.error(f"❌ 无法下载 M3U: {e}")
        sys.exit(1)

    # 2. 解析并清洗
    logger.info("🧹 解析并清洗频道...")
    raw_channels = parse_m3u(raw_content)
    logger.info(f"共解析 {len(raw_channels)} 条原始记录")

    # 3. 按标准化频道名分组 + 去重 URL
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

    logger.info(f"分组后共 {len(grouped)} 个独立频道")

    # 4. 构建 Host 映射
    host_to_urls = defaultdict(list)
    url_to_host = {}
    for items in grouped.values():
        for item in items:
            url = item["url"]
            host = get_host_key(url)
            if host:
                host_to_urls[host].append(url)
                url_to_host[url] = host

    logger.info(f"发现 {len(host_to_urls)} 个唯一主机（Host）")

    # 5. 为每个 Host 选一个代表 URL（优先 .m3u8）
    representative_urls = []
    for host, urls in host_to_urls.items():
        m3u8_urls = [u for u in urls if u.endswith(('.m3u8', '.m3u'))]
        rep_url = m3u8_urls[0] if m3u8_urls else urls[0]
        representative_urls.append(rep_url)

    # 6. 并发测速 Host 代表 URL
    logger.info("⚡ 对每个 Host 进行轻量测速（并发）...")
    host_quality = {}
    with ThreadPoolExecutor(max_workers=MAX_WORKERS) as executor:
        future_to_host = {}
        for url in representative_urls:
            host = url_to_host[url]
            future = executor.submit(lightweight_hls_test, url)
            future_to_host[future] = host

        alive_hosts = 0
        for future in as_completed(future_to_host):
            host = future_to_host[future]
            res = future.result()
            host_quality[host] = res
            if res["alive"]:
                alive_hosts += 1

    logger.info(f"✅ {alive_hosts}/{len(representative_urls)} 个 Host 可用")

    # 7. 按 Host 质量筛选频道源
    final_channels = []
    total_candidates = 0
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
            total_candidates += 1

    logger.info(f"🎯 最终保留 {len(final_channels)} 个高质量频道")

    # 8. 输出标准 M3U
    logger.info("📤 生成 cleaned M3U 文件...")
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

if __name__ == "__main__":
    main()
