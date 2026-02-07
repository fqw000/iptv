#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
IPTV直播源清洗脚本（终极排查版 v6 - 带注释 + 分组排序 + 源加载报告）
✅ 两阶段主机测速 | ✅ 频道级回退验证 | ✅ 完整URL输出 | ✅ PEP8 + 类型安全 + 可维护性增强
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
from typing import List, Dict, Any, Optional, Tuple, Set, DefaultDict

# ================== 配置与常量 ==================
class Config:
    """全局配置类，集中管理所有可调参数"""
    BASE_URL_FILE: str = "baseURL.txt"
    OUTPUT_FILE: str = "live_clean.m3u"
    REPORT_FILE: str = "report.md"

    # 调试中间文件（用于排查问题）
    DEBUG_FILES: List[str] = [
        "debug_1_merged_raw.m3u",
        "debug_2_grouped_channels.json",
        "debug_3_host_mapping.json",
        "debug_4_host_quality.json",
        "debug_5_host_ranking.md"
    ]

    TIMEOUT: int = 8
    MAX_WORKERS: int = 15
    HTTP_OK: int = 200
    M3U_HEADER: str = '#EXTM3U'
    HLS_EXTENSIONS: Tuple[str, ...] = ('.m3u8', '.m3u')
    LOGO_BASE_URL: str = "https://raw.githubusercontent.com/alantang1977/iptv_api/main/pic/logos/"

    # 频道分组规则（正则匹配 -> 分组名）
    GROUP_RULES: List[Tuple[str, str]] = [
        (r'(CCTV[-]?14|哈哈炫动|金鹰卡通|卡酷|宝宝|幼教|贝瓦|巧虎|新科动漫|小猪佩奇|汪汪队|海底小纵队|米老鼠|迪士尼|熊出没|喜羊羊)', "🧸 儿童动画"),
        (r'(央视|CCTV[0-9]*[高清]?|CGTN)', "🇨🇳 央视频道"),
        (r'(卫视|湖南|浙江|江苏|北京|广东|深圳|东方|安徽|山东|河南|湖北|四川|辽宁|东南|天津)', "📺 卫视频道"),
        (r'(翡翠|明珠|凤凰|TVB|华语|中天|东森|年代|民视|三立)', "🇭🇰 港澳台频道"),
        (r'(体育|CCTV5|高尔夫|足球|NBA|英超|西甲|欧冠)', "⚽ 体育频道"),
        (r'(电影|影院|CHC|HBO|星空|AXN|TCM|佳片)', "🎬 影视频道"),
        (r'(Discovery|国家地理|Animal Planet|BBC|NHK|DW|France24|CNN|Al Jazeera)', "🌍 国际频道"),
        (r'(教育|课堂|空中|大学|学习|国学|书画|考试)', "🎓 教育频道"),
    ]

    # 最终播放列表的分组输出顺序（重要！）
    GROUP_OUTPUT_ORDER: List[str] = [
        "🇨🇳 央视频道",
        "📺 卫视频道",
        "📺 其他频道",      # 注意：guess_group 默认返回此值
        "🎬 影视频道",
        "⚽ 体育频道",
        "🧸 儿童动画",
        "🌍 国际频道",
        "🎓 教育频道",
        "🇭🇰 港澳台频道"     # 若未特别要求，放在后面
    ]

# 频道别名字典（标准化名称）
CHANNEL_ALIAS_MAP: Dict[str, str] = {
    "CCTV1综合": "CCTV1", "CCTV-1": "CCTV1", "CCTV1高清": "CCTV1", "CCTV1HD": "CCTV1",
    "CCTV-2财经": "CCTV2", "CCTV2财经": "CCTV2", "CCTV2高清": "CCTV2",
    "CCTV-3综艺": "CCTV3", "CCTV3综艺": "CCTV3",
    "CCTV-5体育": "CCTV5", "CCTV5体育": "CCTV5",
    "CCTV5+体育赛事": "CCTV5+", "CCTV5加": "CCTV5+",
    "CCTV-13新闻": "CCTV13", "CCTV13新闻": "CCTV13",
    "CGTN纪录": "CGTN Documentary", "CGTN英语": "CGTN",
    "湖南卫视高清": "湖南卫视", "浙江卫视高清": "浙江卫视", "江苏卫视超清": "江苏卫视",
    "东方卫视高清": "东方卫视", "北京卫视高清": "北京卫视", "广东卫视高清": "广东卫视", "深圳卫视高清": "深圳卫视",
    "翡翠台": "TVB Jade", "明珠台": "TVB Pearl",
    "凤凰中文台": "Phoenix Chinese Channel", "凤凰资讯台": "Phoenix InfoNews Channel",
    "中天综合台": "CTi Variety", "中天新闻台": "CTi News",
    "东森新闻台": "ETTV News", "东森洋片台": "ETTV Foreign Movies",
    "金鹰卡通高清": "金鹰卡通", "卡酷少儿": "卡酷动画", "哈哈炫动卫视": "哈哈炫动", "新科动漫": "New Tang Dynasty TV",
}

# ================== 工具函数 ==================

def setup_logger() -> None:
    """初始化日志系统，支持 DEBUG 环境变量控制日志级别"""
    log_level = logging.DEBUG if os.getenv("DEBUG") else logging.INFO
    logging.basicConfig(
        level=log_level,
        format='%(asctime)s | %(levelname)-8s | %(message)s',
        datefmt='%Y-%m-%d %H:%M:%S'
    )

def verify_and_log(filepath: str, desc: str, critical: bool = False) -> bool:
    """验证文件是否存在、非空、可读，并记录日志"""
    abs_path = os.path.abspath(filepath)
    exists = os.path.exists(filepath)
    size = os.path.getsize(filepath) if exists else 0
    readable = False
    if exists and size > 0:
        try:
            with open(filepath, 'r', encoding='utf-8') as f:
                _ = f.read(100)
            readable = True
        except Exception:
            pass

    if exists and size > 0 and readable:
        logging.info(f"✅ {desc} | 路径: {abs_path} | 大小: {size:,} bytes")
        return True
    else:
        status = []
        if not exists:
            status.append("不存在")
        elif size == 0:
            status.append("为空(0 bytes)")
        else:
            status.append("不可读")
        msg = f"❌ {desc} 失败! 状态: {' + '.join(status)} | 路径: {abs_path}"
        if critical:
            raise RuntimeError(msg)
        logging.error(msg)
        return False

def save_debug(content: Any, filepath: str, desc: str) -> None:
    """保存调试中间文件（JSON 或文本），并验证"""
    try:
        with open(filepath, 'w', encoding='utf-8') as f:
            if isinstance(content, str):
                f.write(content)
            else:
                json.dump(content, f, ensure_ascii=False, indent=2)
        verify_and_log(filepath, f"[中间] {desc}")
    except Exception as e:
        logging.error(f"⚠️ 保存 {desc} 失败: {e}")

def clean_url(raw: str) -> str:
    """清理 URL，移除 $ 后参数及多余空格"""
    return re.sub(r'[\$•].*|\s+.*', '', raw.strip()).rstrip('/?&')

def is_valid_url(u: str) -> bool:
    """判断是否为有效 HTTP/HTTPS URL"""
    try:
        r = urlparse(u)
        return r.scheme in ("http", "https") and bool(r.netloc)
    except Exception:
        return False

def get_host_key(u: str) -> Optional[str]:
    """从 URL 提取 host:port 作为主机唯一标识"""
    try:
        p = urlparse(u)
        port = p.port or (443 if p.scheme == "https" else 80)
        return f"{p.hostname}:{port}" if p.hostname else None
    except Exception:
        return None

def normalize_channel_name(name: str) -> str:
    """标准化频道名称：去别名、去括号、去后缀"""
    if not name or not isinstance(name, str):
        return "Unknown"
    original = name.strip()
    if not original:
        return "Unknown"

    # 应用别名映射
    for alias, standard in CHANNEL_ALIAS_MAP.items():
        if alias in original:
            return standard

    # 移除括号内容
    name = re.sub(r'\s*[\(（【[].*?[\)）】\]]\s*', '', original)
    # 移除连接符
    name = re.sub(r'[\s\-·•_\|]+', '', name)
    # 移除常见后缀
    name = re.sub(
        r'(HD|FHD|UHD|4K|高清|超清|蓝光|标清|综合|频道|直播|电视|TV|台|官方|正版|流畅|Ch|CH|Channel|频道)*$',
        '', name, flags=re.IGNORECASE
    )
    # 标准化 CCTV 编号
    name = re.sub(r'^CCTV[-]?([0-9]+(?:\+|\s*[Kk])?)', r'CCTV\1', name, flags=re.IGNORECASE)
    name = re.sub(r'^CGTN[-\s]*', 'CGTN', name, flags=re.IGNORECASE)

    cleaned = name.strip()
    return cleaned if cleaned else original

def guess_group(title: str) -> str:
    """根据频道标题猜测所属分组"""
    for pat, grp in Config.GROUP_RULES:
        if re.search(pat, title, re.IGNORECASE):
            return grp
    return "📺 其他频道"  # 默认分组

def extract_logo(channel: str) -> str:
    """生成 logo URL（基于频道名）"""
    clean_name = re.sub(r'[^\w]', '', channel).lower()
    return f"{Config.LOGO_BASE_URL}{clean_name}.png"

def is_valid_hls_content(text: str) -> bool:
    """判断文本是否为有效的 M3U/M3U8 内容"""
    txt = text.strip()
    return txt.startswith(Config.M3U_HEADER) and any(k in txt for k in ["#EXTINF", "#EXT-X-STREAM-INF"])

def is_valid_hls_stream(url: str, timeout: int = Config.TIMEOUT) -> Dict[str, Any]:
    """测试单个 URL 是否为有效 HLS 流（含 HEAD 预检）"""
    headers = {"User-Agent": "Mozilla/5.0", "Accept": "*/*"}
    start = time.time()
    try:
        # 快速 HEAD 预检（节省带宽）
        try:
            h = requests.head(url, timeout=timeout // 2, headers=headers, allow_redirects=True)
            if h.status_code not in (Config.HTTP_OK, 206, 301, 302):
                return {"alive": False, "latency": time.time() - start, "type": "dead"}
        except Exception:
            pass

        # GET 获取内容片段
        r = requests.get(url, timeout=timeout, headers=headers, stream=True, allow_redirects=True)
        if r.status_code != Config.HTTP_OK:
            return {"alive": False, "latency": time.time() - start, "type": "dead"}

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
        return {"alive": False, "latency": time.time() - start, "type": "error", "error": str(e)}

def test_single_stream(url: str, timeout: int = Config.TIMEOUT) -> bool:
    """轻量级流验证（仅用于最终频道回退）"""
    headers = {"User-Agent": "Mozilla/5.0", "Accept": "*/*"}
    try:
        r = requests.get(url, timeout=timeout, headers=headers, stream=True)
        if r.status_code != Config.HTTP_OK:
            return False
        content = b""
        for chunk in r.iter_content(512):
            content += chunk
            if len(content) > 2048:
                break
        text = content.decode('utf-8', errors='ignore')
        return is_valid_hls_content(text)
    except Exception:
        return False

def parse_m3u(content: str) -> List[Dict[str, str]]:
    """解析 M3U 内容为频道列表"""
    chs: List[Dict[str, str]] = []
    lines = [l.strip() for l in content.splitlines() if l.strip()]
    i = 0
    while i < len(lines):
        if lines[i].upper().startswith("#EXTINF:"):
            name = lines[i].split(",", 1)[1] if "," in lines[i] else "Unknown"
            if i + 1 < len(lines) and lines[i + 1] and not lines[i + 1].startswith("#"):
                url = clean_url(lines[i + 1])
                if is_valid_url(url):
                    chs.append({"name": name, "url": url})
                i += 2
                continue
        i += 1
    return chs

def txt2m3u_content(txt_content: str) -> str:
    """将 TXT 格式转换为标准 M3U"""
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
        elif "," in line and line.count(",") == 1:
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
    """自动识别内容格式并转换为 M3U"""
    stripped = content.strip()
    if not stripped:
        return ""
    upper_head = stripped[:200].upper()
    if Config.M3U_HEADER in upper_head and "#EXTINF" in upper_head:
        lines = [line for line in stripped.splitlines() if not line.strip().upper().startswith(Config.M3U_HEADER)]
        return "\n".join([Config.M3U_HEADER] + lines)
    else:
        return txt2m3u_content(stripped)

# ================== 核心流程函数 ==================

def load_sources() -> Tuple[str, List[Dict[str, Any]]]:
    """
    加载远程 + 本地源，返回合并后的 M3U 内容 和 源加载详情列表
    Returns:
        (merged_m3u_content: str, source_load_details: List[dict])
    """
    source_details: List[Dict[str, Any]] = []

    # --- 远程源 ---
    if not os.path.exists(Config.BASE_URL_FILE):
        raise FileNotFoundError(f"❌ 配置文件未找到: {os.path.abspath(Config.BASE_URL_FILE)}")

    remote_urls: List[str] = []
    with open(Config.BASE_URL_FILE, "r", encoding="utf-8") as f:
        for i, line in enumerate(f, 1):
            raw = line.strip()
            if raw and not raw.startswith("#") and raw.startswith(("http://", "https://")):
                remote_urls.append(raw)
            elif raw and not raw.startswith("#"):
                logging.warning(f"⚠️  忽略无效URL (第{i}行): {raw}")
    if not remote_urls:
        raise ValueError("baseURL.txt中无有效源URL")

    s = requests.Session()
    s.headers.update({"User-Agent": "Mozilla/5.0"})

    def fetch(u: str) -> Tuple[List[str], Dict[str, Any]]:
        """返回 (lines, detail)"""
        detail = {"type": "remote", "url": u, "success": False, "error": "", "line_count": 0}
        try:
            r = s.get(u, timeout=10)
            if r.status_code == Config.HTTP_OK:
                raw_text = r.text
                converted = detect_and_convert_to_m3u(raw_text)
                if not converted.strip():
                    detail["error"] = "内容为空或无法解析"
                    return [], detail
                lines = [line for line in converted.splitlines() if not line.strip().upper().startswith(Config.M3U_HEADER)]
                detail.update({"success": True, "line_count": len(lines)})
                return lines, detail
            else:
                detail["error"] = f"HTTP {r.status_code}"
                return [], detail
        except Exception as e:
            detail["error"] = str(e)
            return [], detail

    merged = [Config.M3U_HEADER]
    with ThreadPoolExecutor(max_workers=min(10, len(remote_urls))) as executor:
        futures = [executor.submit(fetch, u) for u in remote_urls]
        for future in as_completed(futures):
            lines, detail = future.result()
            merged.extend(lines)
            source_details.append(detail)

    remote_content = "\n".join(merged)

    # --- 本地源 ---
    local_dir = "baseM3U"
    local_contents: List[str] = []
    if os.path.exists(local_dir):
        for fname in os.listdir(local_dir):
            if not fname.lower().endswith(('.txt', '.m3u')):
                continue
            fpath = os.path.join(local_dir, fname)
            detail = {"type": "local", "path": fpath, "success": False, "error": "", "line_count": 0}
            try:
                with open(fpath, 'r', encoding='utf-8') as f:
                    raw = f.read()
                if fname.lower().endswith('.txt'):
                    m3u_content = txt2m3u_content(raw)
                    logging.info(f"🔄 已转换本地 TXT 文件: {fpath}")
                else:
                    m3u_content = raw
                    logging.info(f"📥 已加载本地 M3U 文件: {fpath}")
                local_contents.append(m3u_content)
                detail.update({"success": True, "line_count": len(m3u_content.splitlines())})
            except Exception as e:
                detail["error"] = str(e)
                logging.error(f"❌ 加载本地文件失败: {fpath} | {e}")
            source_details.append(detail)
    else:
        logging.info("ℹ️  本地源目录 baseM3U 不存在，跳过本地文件加载")

    all_contents = [remote_content] + local_contents
    raw_content = "\n".join(all_contents).strip()
    if not raw_content:
        raise RuntimeError("所有源（远程+本地）均为空或加载失败")

    logging.info(f"🔗 总共合并了 {len(local_contents) + 1} 份源内容（1远程 + {len(local_contents)}本地）")
    save_debug(raw_content, Config.DEBUG_FILES[0], "合并原始M3U")
    return raw_content, source_details

def parse_and_group_channels(raw_content: str) -> Tuple[DefaultDict[str, List[Dict[str, str]]], Dict[str, str]]:
    """解析并分组频道，返回 (grouped, url_to_host)"""
    raw_channels = parse_m3u(raw_content)
    logging.info(f"🧹 解析到 {len(raw_channels)} 条原始频道记录")

    grouped: DefaultDict[str, List[Dict[str, str]]] = defaultdict(list)
    seen: Set[str] = set()
    for ch in raw_channels:
        clean_name = normalize_channel_name(ch["name"])
        if ch["url"] not in seen:
            seen.add(ch["url"])
            grouped[clean_name].append({"original_name": ch["name"], "url": ch["url"]})
    logging.info(f"📦 分组后共 {len(grouped)} 个独立频道")
    save_debug(dict(grouped), Config.DEBUG_FILES[1], "分组频道数据")

    host_to_urls: DefaultDict[str, List[str]] = defaultdict(list)
    url_to_host: Dict[str, str] = {}
    for items in grouped.values():
        for item in items:
            if (host := get_host_key(item["url"])):
                host_to_urls[host].append(item["url"])
                url_to_host[item["url"]] = host
    logging.info(f"🌐 唯一主机数: {len(host_to_urls)}")
    save_debug(dict(host_to_urls), Config.DEBUG_FILES[2], "Host映射数据")

    return grouped, url_to_host

def get_representative_url(url_list: List[str]) -> Optional[str]:
    """获取代表性 URL（优先 .m3u8/.m3u）"""
    return next((u for u in url_list if u.endswith(Config.HLS_EXTENSIONS)), url_list[0]) if url_list else None

def test_hosts_two_phase(host_to_urls: Dict[str, List[str]]) -> Dict[str, Dict[str, Any]]:
    """两阶段主机测速：初筛 + 失败回查"""
    # 构建主机数据（已去重）
    host_data: Dict[str, Dict[str, Any]] = {}
    for host, urls in host_to_urls.items():
        rep_url = get_representative_url(urls)
        host_data[host] = {"all_urls": urls, "rep_url": rep_url}

    host_quality: Dict[str, Dict[str, Any]] = {}

    # === 第一阶段：初筛 ===
    initial_results: Dict[str, Dict[str, Any]] = {}
    with ThreadPoolExecutor(max_workers=Config.MAX_WORKERS) as executor:
        future_to_host = {
            executor.submit(is_valid_hls_stream, data["rep_url"]): host
            for host, data in host_data.items() if data["rep_url"]
        }
        for future in as_completed(future_to_host):
            host = future_to_host[future]
            result = future.result()
            initial_results[host] = result
            if result["alive"]:
                host_quality[host] = {
                    "alive": True,
                    "latency": result["latency"],
                    "type": result["type"],
                    "representative_url": host_data[host]["rep_url"],
                    "trials": 1
                }

    # === 第二阶段：失败回查 ===
    hosts_to_retry: List[Tuple[str, List[str]]] = []
    for host, data in host_data.items():
        if host not in host_quality:
            candidates = [u for u in data["all_urls"] if u != data["rep_url"]]
            if candidates:
                hosts_to_retry.append((host, candidates[:3]))  # 最多3个
            else:
                host_quality[host] = {
                    "alive": False,
                    "latency": 999,
                    "type": "no_fallback",
                    "representative_url": data["rep_url"],
                    "trials": 1
                }

    logging.info(f"🔄 初筛失败主机数: {len(hosts_to_retry)}，开始二次测速...")

    if hosts_to_retry:
        def fallback_test(args: Tuple[str, List[str]]) -> Tuple[str, bool, Dict[str, Any], int]:
            host, candidates = args
            for i, url in enumerate(candidates):
                res = is_valid_hls_stream(url)
                if res["alive"]:
                    return host, True, {"latency": res["latency"], "type": res["type"], "url": url}, i + 1
            last_res = is_valid_hls_stream(candidates[-1]) if candidates else None
            return host, False, (last_res or {"latency": 999, "type": "all_failed"}), len(candidates)

        with ThreadPoolExecutor(max_workers=Config.MAX_WORKERS) as executor:
            futures = [executor.submit(fallback_test, (host, cands)) for host, cands in hosts_to_retry]
            for future in as_completed(futures):
                host, success, final_result, trials = future.result()
                rep_url = host_data[host]["rep_url"]
                if success:
                    host_quality[host] = {
                        "alive": True,
                        "latency": final_result["latency"],
                        "type": final_result["type"],
                        "representative_url": final_result["url"],
                        "trials": 1 + trials
                    }
                else:
                    host_quality[host] = {
                        "alive": False,
                        "latency": final_result["latency"],
                        "type": final_result["type"],
                        "representative_url": rep_url,
                        "trials": 1 + trials
                    }

    alive = sum(1 for r in host_quality.values() if r["alive"])
    survival_rate = alive / len(host_to_urls) * 100 if host_to_urls else 0
    logging.info(f"✅ 存活主机: {alive}/{len(host_to_urls)} ({survival_rate:.1f}%)")
    save_debug(host_quality, Config.DEBUG_FILES[3], "Host测速结果（两阶段）")
    return host_quality

def save_host_ranking(host_quality: Dict[str, Dict[str, Any]]) -> None:
    """保存主机测速排名（含完整URL）"""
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
        url_display = f"`{item['url']}`"
        lines.append(f"| `{item['host']}` | **{item['latency_ms']}** | `{item['type']}` | {item['trials']} | {url_display} |")

    save_debug("\n".join(lines), Config.DEBUG_FILES[4], "主机测速排名（含完整URL）")

def build_final_playlist(
    grouped: DefaultDict[str, List[Dict[str, str]]],
    url_to_host: Dict[str, str],
    host_quality: Dict[str, Dict[str, Any]]
) -> List[Dict[str, str]]:
    """构建最终播放列表（含频道级回退）"""
    channel_to_candidates: Dict[str, List[Dict[str, Any]]] = {}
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
            candidates.sort(key=lambda x: x["latency"])
            channel_to_candidates[clean_name] = candidates

    final_channels: List[Dict[str, str]] = []
    for clean_name, candidates in channel_to_candidates.items():
        selected = None
        for cand in candidates:
            if test_single_stream(cand["url"]):
                selected = {
                    "channel": clean_name,
                    "original_name": cand["original_name"],
                    "url": cand["url"]
                }
                break
        if selected:
            final_channels.append(selected)
        else:
            logging.warning(f"⚠️  频道 '{clean_name}' 所有候选源均不可用，已跳过")

    logging.info(f"🎯 最终保留频道: {len(final_channels)}")
    return final_channels

def generate_outputs_and_notify(
    final_channels: List[Dict[str, str]],
    stats: Dict[str, Any],
    source_details: List[Dict[str, Any]]
) -> None:
    """
    生成最终输出文件（M3U + Report）并发送 Bark 通知
    新增：按 Config.GROUP_OUTPUT_ORDER 排序频道
    """
    # --- 按指定顺序组织频道 ---
    group_to_channels: DefaultDict[str, List[Dict[str, str]]] = defaultdict(list)
    for item in final_channels:
        g = guess_group(item["original_name"])
        group_to_channels[g].append(item)

    # 按预设顺序排列分组
    ordered_groups: List[Tuple[str, List[Dict[str, str]]]] = []
    for group_name in Config.GROUP_OUTPUT_ORDER:
        if group_name in group_to_channels:
            ordered_groups.append((group_name, group_to_channels[group_name]))
    # 添加未在排序列表中的分组（理论上不会发生）
    for g, chs in group_to_channels.items():
        if g not in Config.GROUP_OUTPUT_ORDER:
            ordered_groups.append((g, chs))

    # --- 生成 M3U ---
    with open(Config.OUTPUT_FILE, "w", encoding="utf-8") as f:
        f.write('#EXTM3U x-tvg-url="https://live.fanmingming.com/europe.xml.gz"\n')
        for group_name, channels in ordered_groups:
            for item in channels:
                logo = extract_logo(item["channel"])
                f.write(
                    f'#EXTINF:-1 tvg-id="{item["channel"]}" tvg-name="{item["channel"]}" '
                    f'tvg-logo="{logo}" group-title="{group_name}",{item["channel"]}\n'
                    f'{item["url"]}\n'
                )
    verify_and_log(Config.OUTPUT_M3U_FILE if hasattr(Config, 'OUTPUT_M3U_FILE') else Config.OUTPUT_FILE, "[输出] 直播源M3U", critical=True)

    # --- 生成报告 ---
    group_count = defaultdict(int)
    for item in final_channels:
        group_count[guess_group(item["original_name"])] += 1

    report = f"""# ✅ IPTV直播源清洗报告
**生成时间**: {time.strftime('%Y-%m-%d %H:%M:%S')}
**存活率**: {stats['survival_rate']:.1f}%

## 📊 核心统计
| 项目 | 数量 |
|------|------|
| 原始频道 | {stats['raw_channels']} |
| 唯一主机 | {stats['unique_hosts']} |
| 存活主机 | {stats['alive_hosts']} |
| 最终频道 | {stats['final_channels']} |

## 🔗 源加载详情
| 类型 | 标识 | 状态 | 行数 | 错误信息 |
|------|------|------|------|----------|
"""

    for detail in source_details:
        if detail["type"] == "remote":
            ident = detail["url"][:60] + "..." if len(detail["url"]) > 60 else detail["url"]
            status = "✅ 成功" if detail["success"] else "❌ 失败"
            error = detail.get("error", "") or "-"
            report += f"| 远程 | `{ident}` | {status} | {detail['line_count']} | {error} |\n"
        else:
            ident = os.path.basename(detail["path"])
            status = "✅ 成功" if detail["success"] else "❌ 失败"
            error = detail.get("error", "") or "-"
            report += f"| 本地 | `{ident}` | {status} | {detail['line_count']} | {error} |\n"

    report += "\n## 📺 分组分布\n"
    for g, c in sorted(group_count.items(), key=lambda x: x[1], reverse=True):
        report += f"- **{g}**: {c} 个\n"

    with open(Config.REPORT_FILE, "w", encoding="utf-8") as f:
        f.write(report)
    verify_and_log(Config.REPORT_FILE, "[输出] 清洗报告")

    # --- Bark 通知 ---
    if (key := os.getenv("BARK_DEVICE_KEY", "").strip()):
        top_groups = sorted(stats['groups'].items(), key=lambda x: x[1], reverse=True)[:8]
        group_lines = [f"• {g}: {c}个" for g, c in top_groups]
        if len(stats['groups']) > 8:
            group_lines.append(f"• ...（共{len(stats['groups'])}组）")

        body = (
            f"⌚️ {time.strftime('%Y-%m-%d %H:%M:%S')}\n"
            "━━━━━━━━━━━━━━━━\n"
            "📊 核心数据\n"
            f"  原始频道: {stats['raw_channels']}\n"
            f"  唯一主机: {stats['unique_hosts']}\n"
            f"  存活主机: {stats['alive_hosts']} ({stats['survival_rate']:.1f}%)\n"
            f"  最终频道: {stats['final_channels']}\n"
            "\n📺 保留频道分组\n" +
            "\n".join(group_lines) +
            "\n\n💡 完整报告: report.md"
        )
        try:
            safe_title = quote("📺 IPTV源更新成功", safe='')
            safe_body = quote(body, safe='')
            url = f"https://api.day.app/{key}/{safe_title}/{safe_body}?group=iptv&icon=📺&level=active"
            resp = requests.get(url, timeout=10)
            logging.info("✅ Bark通知发送成功" if resp.status_code == 200 else f"⚠️ Bark失败 (HTTP {resp.status_code})")
        except Exception as e:
            logging.error(f"❌ Bark异常: {e}")
    else:
        logging.info("ℹ️  未设置 BARK_DEVICE_KEY，跳过通知")

# ================== 主入口 ==================
def main() -> None:
    """主执行流程"""
    setup_logger()
    logger = logging.getLogger()
    cwd = os.getcwd()
    logger.info(f"\n{'='*60}")
    logger.info(f"📍 脚本工作目录: {cwd}")
    logger.info(f"💡 请确认此目录包含: {Config.BASE_URL_FILE}")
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

    # 执行主流程
    raw_content, source_details = load_sources()
    grouped, url_to_host = parse_and_group_channels(raw_content)
    host_to_urls = defaultdict(list)
    for items in grouped.values():
        for item in items:
            if (host := get_host_key(item["url"])):
                host_to_urls[host].append(item["url"])
    host_quality = test_hosts_two_phase(dict(host_to_urls))
    save_host_ranking(host_quality)
    final_channels = build_final_playlist(grouped, url_to_host, host_quality)

    # 统计
    alive_hosts = sum(1 for r in host_quality.values() if r["alive"])
    survival_rate = alive_hosts / len(host_to_urls) * 100 if host_to_urls else 0
    group_count = defaultdict(int)
    for item in final_channels:
        group_count[guess_group(item["original_name"])] += 1

    stats = {
        "raw_channels": len(grouped),
        "unique_hosts": len(host_to_urls),
        "alive_hosts": alive_hosts,
        "survival_rate": survival_rate,
        "final_channels": len(final_channels),
        "groups": dict(group_count)
    }

    generate_outputs_and_notify(final_channels, stats, source_details)

    # 终极确认
    logger.info("\n" + "="*70)
    logger.info("🔍【终极确认】请核对以下文件路径")
    logger.info("="*70)
    for desc, fname in [(" cleaned M3U", Config.OUTPUT_FILE), ("Report", Config.REPORT_FILE)]:
        abs_path = os.path.abspath(fname)
        if os.path.exists(fname) and os.path.getsize(fname) > 0:
            logger.info(f"✅ {desc} | {abs_path}")
        else:
            logger.error(f"❌ {desc} 未找到! | {abs_path}")
    logger.info("="*70)
    logger.info(f"📌 工作目录: {cwd}")
    logger.info("="*70 + "\n")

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
