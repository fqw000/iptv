#!/usr/bin/env python3
# -*- coding: utf-8 -*-

import re
import os
import sys
import time
import json
import logging
import subprocess
from urllib.parse import urlparse
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor, as_completed

import requests

# ------------------ 配置 ------------------
INPUT_URL = "https://raw.githubusercontent.com/alantang1977/iptv_api/refs/heads/main/output/live_ipv4.m3u"
OUTPUT_FILE = "live_clean.m3u"
TIMEOUT = 5  # 秒
MAX_WORKERS = 20
CANDIDATES_PER_CHANNEL = 3  # 第一阶段每频道保留候选数
FINAL_PER_CHANNEL = 1       # 最终保留数

# 标准化分组映射（可扩展）
GROUP_MAP = {
    "央视": "🇨🇳 央视频道",
    "CCTV": "🇨🇳 央视频道",
    "卫视": "📺 卫视频道",
    "湖南": "📺 卫视频道",
    "浙江": "📺 卫视频道",
    "江苏": "📺 卫视频道",
    "北京": "📺 卫视频道",
    "广东": "📺 卫视频道",
    "深圳": "📺 卫视频道",
    "翡翠": "🇭🇰 港澳频道",
    "明珠": "🇭🇰 港澳频道",
    "凤凰": "🇭🇰 港澳频道",
    "TVB": "🇭🇰 港澳频道",
    "星空": "🌍 国际频道",
    "Discovery": "🌍 国际频道",
    "HBO": "🌍 国际频道",
    "体育": "⚽ 体育频道",
    "电影": "🎬 影视频道",
    "卡通": "🧸 少儿频道",
    "动画": "🧸 少儿频道",
    "教育": "🎓 教育频道",
}

LOGO_BASE = "https://raw.githubusercontent.com/alantang1977/iptv_api/main/pic/logos/"

# ------------------ 工具函数 ------------------

def normalize_channel_name(name: str) -> str:
    """清理频道名：去空格、统一命名"""
    name = re.sub(r'\s+', '', name)
    name = name.replace('高清', '').replace('HD', '').replace('标清', '')
    return name

def guess_group(title: str) -> str:
    title = title.lower()
    for keyword, group in GROUP_MAP.items():
        if keyword.lower() in title:
            return group
    return "📺 其他频道"

def is_valid_url(url: str) -> bool:
    try:
        result = urlparse(url)
        return all([result.scheme, result.netloc])
    except Exception:
        return False

def extract_logo(channel: str) -> str:
    # 简单映射 logo 文件名（可根据实际调整）
    safe_name = re.sub(r'[^\w]', '', channel).lower()
    return f"{LOGO_BASE}{safe_name}.png"

# ------------------ 测速函数 ------------------

def quick_test(url: str) -> dict:
    """第一阶段：快速测速（仅测连通性+响应时间）"""
    if not is_valid_url(url):
        return {"url": url, "alive": False, "latency": float('inf')}
    try:
        start = time.time()
        resp = requests.get(url, timeout=TIMEOUT, stream=True)
        latency = time.time() - start
        alive = resp.status_code == 200
        resp.close()
        return {"url": url, "alive": alive, "latency": latency if alive else float('inf')}
    except Exception:
        return {"url": url, "alive": False, "latency": float('inf')}

def deep_test(url: str) -> dict:
    """第二阶段：用 ffprobe 检测是否为有效 HLS/TS 流，并获取码率"""
    if not is_valid_url(url):
        return {"url": url, "valid": False, "bitrate": 0}
    try:
        # 使用 ffprobe 获取第一个视频流的 bitrate
        cmd = [
            "ffprobe",
            "-v", "quiet",
            "-print_format", "json",
            "-show_streams",
            "-show_format",
            "-timeout", str(TIMEOUT * 1000000),  # 微秒
            url
        ]
        result = subprocess.run(cmd, capture_output=True, text=True, timeout=TIMEOUT + 2)
        if result.returncode != 0:
            return {"url": url, "valid": False, "bitrate": 0}

        data = json.loads(result.stdout)
        # 优先找视频流的 bitrate
        bitrate = 0
        for stream in data.get("streams", []):
            if stream.get("codec_type") == "video":
                br = int(stream.get("bit_rate", 0))
                if br > bitrate:
                    bitrate = br
        if bitrate == 0:
            bitrate = int(float(data.get("format", {}).get("bit_rate", 0)))
        return {"url": url, "valid": bitrate > 0, "bitrate": bitrate}
    except Exception as e:
        return {"url": url, "valid": False, "bitrate": 0}

# ------------------ 主逻辑 ------------------

def parse_m3u(content: str):
    lines = content.strip().splitlines()
    channels = []
    i = 0
    while i < len(lines):
        line = lines[i].strip()
        if line.startswith("#EXTINF"):
            # 提取属性
            extinf = line
            name = line.split(",", 1)[1] if "," in line else "Unknown"
            # 下一行应为 URL
            if i + 1 < len(lines):
                url = lines[i + 1].strip()
                if url and not url.startswith("#"):
                    channels.append({"extinf": extinf, "name": name, "url": url})
                    i += 2
                    continue
        i += 1
    return channels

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

    # 2. 解析频道
    logger.info("🧹 解析并清洗频道...")
    raw_channels = parse_m3u(raw_content)
    logger.info(f"共解析 {len(raw_channels)} 条原始记录")

    # 3. 按标准化频道名分组
    grouped = defaultdict(list)
    seen_urls = set()
    for ch in raw_channels:
        clean_name = normalize_channel_name(ch["name"])
        url = ch["url"]
        if not is_valid_url(url) or url in seen_urls:
            continue
        seen_urls.add(url)
        # 过滤 P2P 等非 HTTP 协议
        if url.lower().startswith(("p2p://", "rtp://", "rtmp://")):
            continue
        grouped[clean_name].append({
            "original_name": ch["name"],
            "url": url,
            "extinf": ch["extinf"]
        })

    logger.info(f"分组后共 {len(grouped)} 个独立频道")

    # 4. 第一阶段：快速测速，每频道选 top-CANDIDATES_PER_CHANNEL
    logger.info("⚡ 第一阶段：快速测速（并发）...")
    candidates = {}
    all_urls = [item["url"] for group in grouped.values() for item in group]
    url_to_result = {}

    with ThreadPoolExecutor(max_workers=MAX_WORKERS) as executor:
        future_to_url = {executor.submit(quick_test, url): url for url in all_urls}
        for future in as_completed(future_to_url):
            res = future.result()
            url_to_result[res["url"]] = res

    for channel, items in grouped.items():
        valid_items = []
        for item in items:
            res = url_to_result.get(item["url"])
            if res and res["alive"]:
                valid_items.append((res["latency"], item))
        # 按延迟排序，取最快 N 个
        valid_items.sort(key=lambda x: x[0])
        candidates[channel] = [item for _, item in valid_items[:CANDIDATES_PER_CHANNEL]]

    logger.info(f"第一阶段后，共 {sum(len(v) for v in candidates.values())} 个候选源")

    # 5. 第二阶段：深度检测，每频道选 1 个最优（按 bitrate）
    logger.info("🔍 第二阶段：深度检测（ffprobe）...")
    final_channels = []
    tested_urls = {}

    for channel, items in candidates.items():
        best_item = None
        best_bitrate = 0

        for item in items:
            url = item["url"]
            if url not in tested_urls:
                tested_urls[url] = deep_test(url)
            res = tested_urls[url]

            if res["valid"] and res["bitrate"] > best_bitrate:
                best_bitrate = res["bitrate"]
                best_item = item

        if best_item:
            final_channels.append({
                "channel": channel,
                "original_name": best_item["original_name"],
                "url": best_item["url"]
            })

    logger.info(f"✅ 最终保留 {len(final_channels)} 个高质量频道")

    # 6. 输出标准 M3U
    logger.info("📤 生成 cleaned M3U 文件...")
    with open(OUTPUT_FILE, "w", encoding="utf-8") as f:
        f.write('#EXTM3U\n')
        for ch in final_channels:
            group = guess_group(ch["original_name"])
            logo = extract_logo(ch["channel"])
            # 构造标准 EXTINF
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
