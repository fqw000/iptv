#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
IPTV直播源智能清洗脚本
功能：合并多源 → 清洗分组 → Host级HLS验证 → 优选最快有效流 → 生成高质量M3U
作者：AI助手 | 优化逻辑：Host级测速（非URL级）+ HLS内容验证
"""

import os
import re
import time
import logging
import requests
from urllib.parse import urlparse
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor, as_completed

# ================== 配置区 ==================
SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
BASE_URL_FILE = os.path.join(SCRIPT_DIR, "baseURL.txt")  # 源列表文件
OUTPUT_FILE = os.path.join(SCRIPT_DIR, "live_clean.m3u")  # 输出文件
REPORT_FILE = os.path.join(SCRIPT_DIR, "report.md")       # 报告文件

TIMEOUT = 8          # 单次请求超时(秒)
MAX_WORKERS = 15     # 并发测速线程数
LOGO_BASE = "https://raw.githubusercontent.com/alantang1977/iptv_api/main/pic/logos/"

# 频道分组规则（顺序敏感，优先匹配靠前规则）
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

# ================== 工具函数 ==================
def setup_logger():
    """初始化日志"""
    logging.basicConfig(
        level=logging.INFO,
        format='%(asctime)s | %(levelname)-8s | %(message)s',
        datefmt='%Y-%m-%d %H:%M:%S'
    )

def clean_url(raw_url: str) -> str:
    """清洗URL：移除M3U非标准后缀（$IPV4•线路1等）"""
    patterns = [
        r'\$IPV4[^\s]*', r'\$[^\s]*', r'•[^\s]*', r'\s+.*'
    ]
    url = raw_url.strip()
    for pat in patterns:
        url = re.sub(pat, '', url)
    return url.rstrip('/?&')

def is_valid_url(url: str) -> bool:
    """验证URL格式有效性"""
    try:
        result = urlparse(url)
        return all([result.scheme in ("http", "https"), result.netloc])
    except Exception:
        return False

def get_host_key(url: str) -> str | None:
    """提取host:port作为唯一标识"""
    try:
        parsed = urlparse(url)
        if not parsed.hostname:
            return None
        port = parsed.port or (443 if parsed.scheme == "https" else 80)
        return f"{parsed.hostname}:{port}"
    except Exception:
        return None

def normalize_channel_name(name: str) -> str:
    """标准化频道名：去空格、去冗余标识"""
    name = re.sub(r'\s+', '', name)
    name = re.sub(r'[高清HD标清]+', '', name)
    return name.strip()

def guess_group(title: str) -> str:
    """根据标题匹配分组"""
    for pattern, group in GROUP_RULES:
        if re.search(pattern, title, re.IGNORECASE):
            return group
    return "📺 其他频道"

def extract_logo(channel: str) -> str:
    """生成logo URL（兼容特殊字符）"""
    safe_name = re.sub(r'[^\w]', '', channel).lower()
    return f"{LOGO_BASE}{safe_name}.png"

def is_valid_hls_content(content: str) -> bool:
    """验证HLS内容有效性（核心：必须含M3U8标识+流信息）"""
    content = content.strip()
    if not content.startswith("#EXTM3U"):
        return False
    return any(kw in content for kw in ["#EXTINF", "#EXT-X-STREAM-INF", "#EXT-X-TARGETDURATION"])

def is_valid_hls_stream(url: str, timeout: int = TIMEOUT) -> dict:
    """
    HLS流有效性验证（轻量+精准）
    返回: {"alive": bool, "latency": float, "type": str}
    """
    headers = {
        "User-Agent": "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Safari/537.36",
        "Accept": "*/*",
        "Connection": "close"
    }
    
    start_time = time.time()
    try:
        # Step 1: HEAD快速探测（节省带宽）
        try:
            head_resp = requests.head(url, timeout=timeout//2, headers=headers, allow_redirects=True)
            if head_resp.status_code not in (200, 206, 301, 302):
                return {"alive": False, "latency": time.time()-start_time, "type": "dead"}
        except:
            pass  # HEAD失败继续GET
        
        # Step 2: GET内容验证（关键！）
        get_resp = requests.get(url, timeout=timeout, headers=headers, stream=True, allow_redirects=True)
        if get_resp.status_code != 200:
            return {"alive": False, "latency": time.time()-start_time, "type": "dead"}
        
        # 读取前2KB内容
        content = b""
        for chunk in get_resp.iter_content(chunk_size=512):
            content += chunk
            if len(content) > 2048:
                break
        
        text = content.decode('utf-8', errors='ignore')
        latency = time.time() - start_time
        
        # 验证HLS内容
        if not is_valid_hls_content(text):
            return {"alive": False, "latency": latency, "type": "not_hls"}
        
        # 识别流类型
        if "#EXT-X-STREAM-INF" in text:
            stream_type = "master"   # 多码率主列表
        elif "#EXTINF" in text and ".ts" in text.lower():
            stream_type = "media"    # 直接TS流
        else:
            stream_type = "hls_partial"
        
        return {"alive": True, "latency": latency, "type": stream_type}
    
    except Exception as e:
        return {"alive": False, "latency": time.time()-start_time, "type": "error", "error": str(e)}

def parse_m3u(content: str) -> list[dict]:
    """解析M3U内容为频道列表"""
    channels = []
    lines = [line.strip() for line in content.splitlines() if line.strip()]
    
    i = 0
    while i < len(lines):
        if lines[i].upper().startswith("#EXTINF:"):
            # 提取频道名
            name = lines[i].split(",", 1)[1] if "," in lines[i] else "Unknown"
            # 下一行应为URL
            if i + 1 < len(lines) and lines[i+1] and not lines[i+1].startswith("#"):
                raw_url = lines[i+1].strip()
                clean_url_str = clean_url(raw_url)
                if is_valid_url(clean_url_str):
                    channels.append({"name": name, "url": clean_url_str})
                i += 2
                continue
        i += 1
    return channels

def load_input_urls(file_path: str) -> list[str]:
    """加载baseURL.txt中的源列表"""
    if not os.path.exists(file_path):
        raise FileNotFoundError(f"配置文件未找到: {file_path}")
    
    urls = []
    with open(file_path, "r", encoding="utf-8") as f:
        for line_num, line in enumerate(f, 1):
            raw = line.strip()
            if raw and not raw.startswith("#") and raw.startswith(("http://", "https://")):
                urls.append(raw)
            elif raw and not raw.startswith("#"):
                logging.warning(f"⚠️ 忽略无效URL (第{line_num}行): {raw}")
    
    if not urls:
        raise ValueError("baseURL.txt中无有效源URL")
    return urls

def fetch_and_merge_m3u_sources(url_list: list[str]) -> str:
    """并发拉取并合并所有M3U源"""
    merged_lines = ["#EXTM3U"]
    session = requests.Session()
    session.headers.update({"User-Agent": "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36"})
    
    def fetch_one(url):
        try:
            resp = session.get(url, timeout=10)
            if resp.status_code == 200:
                lines = resp.text.splitlines()
                # 过滤掉其他#EXTM3U行
                return [line for line in lines if not line.strip().upper().startswith("#EXTM3U")]
        except Exception as e:
            logging.warning(f"⚠️ 源加载失败: {url[:50]}... ({type(e).__name__})")
        return []
    
    with ThreadPoolExecutor(max_workers=min(10, len(url_list))) as executor:
        futures = [executor.submit(fetch_one, url) for url in url_list]
        for future in as_completed(futures):
            merged_lines.extend(future.result())
    
    return "\n".join(merged_lines)

def send_bark_notification(title: str, body: str, device_key: str, is_archive: bool = True):
    """发送Bark通知（自动URL编码）"""
    try:
        from urllib.parse import quote
        url = (
            f"https://api.day.app/{quote(device_key, safe='')}/"
            f"{quote(title, safe='')}/{quote(body, safe='')}"
            f"?group=iptv{'&isArchive=1' if is_archive else ''}"
        )
        resp = requests.get(url, timeout=10)
        if resp.status_code == 200:
            logging.info("✅ Bark通知发送成功")
        else:
            logging.warning(f"⚠️ Bark通知失败 (HTTP {resp.status_code})")
    except Exception as e:
        logging.error(f"❌ Bark发送异常: {e}")

# ================== 主流程 ==================
def main():
    setup_logger()
    logger = logging.getLogger()
    
    # Step 1: 加载源列表
    try:
        input_urls = load_input_urls(BASE_URL_FILE)
        logger.info(f"📥 将从 {len(input_urls)} 个源合并M3U")
    except Exception as e:
        logger.error(f"❌ 源加载失败: {e}")
        return
    
    # Step 2: 合并M3U内容
    raw_content = fetch_and_merge_m3u_sources(input_urls)
    if not raw_content.strip():
        logger.error("❌ 所有源均为空或加载失败")
        return
    
    # Step 3: 解析频道
    raw_channels = parse_m3u(raw_content)
    logger.info(f"🧹 解析到 {len(raw_channels)} 条原始频道记录")
    
    # Step 4: 按频道分组 + 全局URL去重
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
    
    # Step 5: 构建Host映射 (host:port → [urls])
    host_to_urls = defaultdict(list)
    url_to_host = {}
    for items in grouped.values():
        for item in items:
            url = item["url"]
            host = get_host_key(url)
            if host:
                host_to_urls[host].append(url)
                url_to_host[url] = host
    logger.info(f"🌐 发现 {len(host_to_urls)} 个唯一主机（host:port）")
    
    # Step 6: 为每个Host选择代表URL（优先.m3u8/.m3u）
    representative_urls = []
    for host, urls in host_to_urls.items():
        m3u_urls = [u for u in urls if u.endswith(('.m3u8', '.m3u'))]
        rep_url = m3u_urls[0] if m3u_urls else urls[0]
        representative_urls.append(rep_url)
    
    # Step 7: Host级HLS验证（每个Host仅测1次代表URL）
    logger.info(f"⚡ 对 {len(representative_urls)} 个主机进行HLS有效性测速...")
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
    
    logger.info(f"✅ {alive_hosts}/{len(representative_urls)} 个Host通过HLS验证")
    
    # Step 8: 为每个频道选择最佳URL（按Host延迟排序）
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
            valid_items.sort(key=lambda x: x[0])  # 按延迟升序
            best_item = valid_items[0][1]
            final_channels.append({
                "channel": channel,
                "original_name": best_item["original_name"],
                "url": best_item["url"]
            })
    
    logger.info(f"🎯 最终保留 {len(final_channels)} 个高质量频道")
    
    # Step 9: 生成M3U输出文件
    try:
        with open(OUTPUT_FILE, "w", encoding="utf-8") as f:
            f.write('#EXTM3U x-tvg-url="https://live.fanmingming.com/europe.xml.gz"\n')
            for ch in final_channels:
                group = guess_group(ch["original_name"])
                logo = extract_logo(ch["channel"])
                extinf = (
                    f'#EXTINF:-1 tvg-id="{ch["channel"]}" '
                    f'tvg-name="{ch["channel"]}" '
                    f'tvg-logo="{logo}" '
                    f'group-title="{group}",{ch["channel"]}'
                )
                f.write(extinf + '\n')
                f.write(ch["url"] + '\n')
        logger.info(f"🎉 高质量M3U已生成: {OUTPUT_FILE}")
    except Exception as e:
        logger.error(f"❌ 生成M3U失败: {e}")
        return
    
    # Step 10: 生成统计报告
    report_lines = [
        "✅ IPTV直播源智能清洗完成",
        "=" * 40,
        f"原始频道数: {len(grouped)}",
        f"唯一主机数: {len(host_to_urls)}",
        f"存活主机数: {alive_hosts} ({alive_hosts/len(host_to_urls)*100:.1f}%)",
        f"最终频道数: {len(final_channels)}",
        "",
        "📊 分组统计:"
    ]
    
    group_count = defaultdict(int)
    for ch in final_channels:
        group = guess_group(ch["original_name"])
        group_count[group] += 1
    
    for group, count in sorted(group_count.items(), key=lambda x: x[1], reverse=True):
        report_lines.append(f"  • {group:<15} : {count:3d} 个")
    
    report_text = "\n".join(report_lines)
    with open(REPORT_FILE, "w", encoding="utf-8") as f:
        f.write("```\n" + report_text + "\n```\n")
    logger.info(f"📝 详细报告已保存: {REPORT_FILE}")
    
    # Step 11: Bark通知（如配置）
    bark_key = os.getenv("BARK_DEVICE_KEY", "").strip()
    if bark_key:
        send_bark_notification(
            title="📺 IPTV_API源 更新成功",
            body=report_text.replace("\n", "%0A"),
            device_key=bark_key,
            is_archive=True
        )
    else:
        logger.info("ℹ️ 未设置BARK_DEVICE_KEY，跳过通知")

if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        logging.info("\n⚠️ 用户中断执行")
        exit(1)
    except Exception as e:
        logging.exception(f"❌ 脚本执行异常: {e}")
        exit(1)
