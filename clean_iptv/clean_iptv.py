#!/usr/bin/env python3
# -*- coding: utf-8 -*-

import os
import re
import time
import logging
from urllib.parse import urlparse
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor, as_completed
import requests

# ------------------ 路径与配置 ------------------
SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
BASE_URL_FILE = os.path.join(SCRIPT_DIR, "baseURL.txt")
OUTPUT_FILE = os.path.join(SCRIPT_DIR, "live_clean.m3u")
REPORT_FILE = os.path.join(SCRIPT_DIR, "report.md")

TIMEOUT = 8
MAX_WORKERS = 15

# 分组规则（顺序敏感）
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

def clean_url(raw_url: str) -> str:
    """移除 M3U 中常见的非标准后缀（如 $IPV4•线路1）"""
    # 常见干扰模式
    patterns = [
        r'\$IPV4.*',
        r'\$.*',
        r'•.*',
        r'\s+.*',
    ]
    url = raw_url.strip()
    for pat in patterns:
        url = re.sub(pat, '', url)
    return url.rstrip('/?&')

def load_input_urls(file_path: str) -> list[str]:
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
        raise
    except Exception as e:
        logging.error(f"❌ 读取 {file_path} 时出错: {e}")
        raise
    
    if not urls:
        logging.error("❌ baseURL.txt 中未找到有效 URL")
        raise ValueError("baseURL.txt 为空或无有效 URL")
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
                filtered = [line for line in lines if not line.strip().upper().startswith("#EXTM3U")]
                return filtered
        except Exception as e:
            logging.warning(f"⚠️ 源加载失败: {url} ({e})")
        return []

    with ThreadPoolExecutor(max_workers=min(10, len(url_list))) as executor:
        futures = [executor.submit(fetch_one, url) for url in url_list]
        for future in as_completed(futures):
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

def is_valid_hls_content(content: str) -> bool:
    """验证 HLS 内容有效性"""
    content = content.strip()
    if not content.startswith("#EXTM3U"):
        return False
    # 检查是否包含流信息
    return "#EXTINF" in content or "#EXT-X-STREAM-INF" in content or "#EXT-X-TARGETDURATION" in content

def is_valid_hls_stream(url: str, timeout: int = 8) -> dict:
    """
    轻量验证 HLS 流有效性
    返回: {"alive": bool, "latency": float, "type": str}
    """
    headers = {
        "User-Agent": "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Safari/537.36",
        "Accept": "*/*",
        "Connection": "close"
    }
    
    try:
        start_time = time.time()
        
        # 先 HEAD 快速失败
        try:
            head_resp = requests.head(url, timeout=timeout//2, headers=headers)
            if head_resp.status_code not in (200, 206, 302):
                return {"alive": False, "latency": time.time() - start_time, "type": "dead"}
        except:
            pass  # HEAD 失败继续 GET
        
        # 再 GET 内容验证
        get_resp = requests.get(url, timeout=timeout, headers=headers, stream=True)
        if get_resp.status_code != 200:
            return {"alive": False, "latency": time.time() - start_time, "type": "dead"}
        
        # 读取前 2KB
        content = b""
        for chunk in get_resp.iter_content(chunk_size=512):
            content += chunk
            if len(content) > 2048:
                break
        
        text = content.decode('utf-8', errors='ignore')
        latency = time.time() - start_time
        
        if not is_valid_hls_content(text):
            return {"alive": False, "latency": latency, "type": "not_hls"}
        
        if "#EXT-X-STREAM-INF" in text:
            stream_type = "master"   # 多码率主列表
        elif "#EXTINF" in text and ".ts" in text:
            stream_type = "media"    # 直接 TS 流
        else:
            stream_type = "hls_partial"  # 可能是部分 M3U8
        
        return {
            "alive": True,
            "latency": latency,
            "type": stream_type
        }
        
    except Exception as e:
        return {
            "alive": False,
            "latency": time.time() - start_time,
            "type": "error",
            "error": str(e)
        }

def parse_m3u(content: str):
    lines = content.strip().splitlines()
    channels = []
    i = 0
    while i < len(lines):
        line = lines[i].strip()
        if line.startswith("#EXTINF"):
            name = line.split(",", 1)[1] if "," in line else "Unknown"
            if i + 1 < len(lines):
                raw_url = lines[i + 1].strip()
                if raw_url and not raw_url.startswith("#") and is_valid_url(raw_url):
                    clean_url_str = clean_url(raw_url)
                    if is_valid_url(clean_url_str):
                        channels.append({"name": name, "url": clean_url_str})
                        i += 2
                        continue
        i += 1
    return channels

def send_bark_notification(title: str, body: str, device_key: str, is_archive: bool = True):
    """安全发送 Bark 通知，自动处理中文和特殊字符"""
    try:
        from urllib.parse import quote
        encoded_title = quote(title, safe='')
        encoded_body = quote(body, safe='')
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

    # 1. 加载源
    input_urls = load_input_urls(BASE_URL_FILE)
    logger.info(f"📥 将从 {len(input_urls)} 个源合并 M3U")

    # 2. 合并内容
    raw_content = fetch_and_merge_m3u_sources(input_urls)
    if not raw_content.strip():
        logger.error("❌ 所有源均为空或加载失败")
        return

    # 3. 解析
    raw_channels = parse_m3u(raw_content)
    logger.info(f"🧹 解析到 {len(raw_channels)} 条原始频道记录")

    # 4. 分组去重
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

    # 5. Host 映射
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
        # 优先选择 .m3u8/.m3u 结尾的
        m3u8_urls = [u for u in urls if u.endswith(('.m3u8', '.m3u'))]
        rep_url = m3u8_urls[0] if m3u8_urls else urls[0]
        representative_urls.append(rep_url)

    # 7. 测速（每个 Host 只测 1 次代表 URL）
    logger.info(f"⚡ 对 {len(representative_urls)} 个主机进行 HLS 有效性测速...")
    host_quality = {}
    alive_hosts = 0
    with ThreadPoolExecutor(max_workers=MAX_WORKERS) as executor:
        future_to_host = {
            executor.submit(is_valid_hls_stream, url): url_to_host[url]
            for url in representative_urls
        }
        for future in as_completed(future_to_host):
            host = future_to_host[future]
            res = future.result()
            host_quality[host] = res
            if res["alive"]:
                alive_hosts += 1
            else:
                logger.debug(f"❌ Host {host} 无效: {res['type']}")

    logger.info(f"✅ {alive_hosts}/{len(representative_urls)} 个 Host 可用")

    # 8. 为每个频道选择最佳 URL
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
            # 按延迟升序排序，选最快的
            valid_items.sort(key=lambda x: x[0])
            best_item = valid_items[0][1]
            final_channels.append({
                "channel": channel,
                "original_name": best_item["original_name"],
                "url": best_item["url"]
            })

    logger.info(f"🎯 最终保留 {len(final_channels)} 个高质量频道")

    # 9. 输出 M3U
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

    # 10. 生成报告
    report_lines = [
        "✅ IPTV 源清洗完成",
        f"原始频道数: {len(grouped)}",
        f"唯一主机数: {len(host_to_urls)}",
        f"存活主机数: {alive_hosts}",
        f"最终频道数: {len(final_channels)}",
        "",
        "📊 分组统计:"
    ]

    group_count = defaultdict(int)
    for ch in final_channels:
        group = guess_group(ch["original_name"])
        group_count[group] += 1

    for group, count in sorted(group_count.items()):
        report_lines.append(f"  • {group}: {count} 个")

    report_text = "\n".join(report_lines)

    with open(REPORT_FILE, "w", encoding="utf-8") as f:
        f.write("\n" + report_text + "\n```\n") logger.info(f"📝 报告已保存: {REPORT_FILE}")
    
    # 11. 发送 Bark 通知（如果配置了密钥）
    bark_key = os.getenv("BARK_DEVICE_KEY")
    if bark_key and bark_key.strip():
        send_bark_notification(
            title="📺 Update IPTV_api List",
            body=report_text,
            device_key=bark_key.strip(),
            is_archive=True
        )
    else:
        logger.info("ℹ️ 未设置 BARK_DEVICE_KEY，跳过 Bark 通知") 
    if name == "main":
        main()

