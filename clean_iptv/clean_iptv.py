#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
IPTV直播源清洗脚本（排查优化终极版）
✅ 所有文件使用当前工作目录（纯文件名） | ✅ 写入后强制验证（绝对路径+大小） 
✅ 中间文件全链路保存 | ✅ Bark通知结构化优化 | ✅ 目录可写预检
"""

import os
import re
import time
import json
import logging
import requests
from urllib.parse import quote
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor, as_completed

# ================== 配置区（仅文件名，无路径拼接） ==================
BASE_URL_FILE = "baseURL.txt"          # 源列表（必须放在当前工作目录）
OUTPUT_FILE = "live_clean.m3u"         # 最终输出
REPORT_FILE = "report.md"              # 详细报告

# 📁 中间调试文件（排查专用）
DEBUG_FILES = [
    "debug_1_merged_raw.m3u",
    "debug_2_grouped_channels.json",
    "debug_3_host_mapping.json",
    "debug_4_host_quality.json"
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

# ================== 核心工具函数 ==================
def setup_logger():
    logging.basicConfig(
        level=logging.INFO,
        format='%(asctime)s | %(levelname)-8s | %(message)s',
        datefmt='%Y-%m-%d %H:%M:%S'
    )

def verify_and_log(filepath, desc):
    """✅ 强制验证：存在+非空+打印绝对路径（排查核心！）"""
    abs_path = os.path.abspath(filepath)
    if os.path.exists(filepath) and os.path.getsize(filepath) > 0:
        logging.info(f"✅ {desc} | 路径: {abs_path} | 大小: {os.path.getsize(filepath):,} bytes")
        return True
    else:
        status = "不存在" if not os.path.exists(filepath) else "为空(0 bytes)"
        logging.error(f"❌ {desc} 失败! 状态: {status} | 路径: {abs_path}")
        return False

def save_debug(content, filepath, desc):
    """保存中间文件 + 立即验证"""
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
    """
    🔒 仅删除中间调试文件（debug_*），绝不触碰最终输出！
    💡 排查时：注释 main() 末尾的 cleanup_debug_files() 调用
    """
    cleaned = []
    for f in DEBUG_FILES:
        if os.path.exists(f):
            try:
                os.remove(f)
                cleaned.append(f)
                logging.debug(f"🗑️  清理: {f}")
            except Exception as e:
                logging.warning(f"⚠️ 无法删除 {f}: {e}")
    if cleaned:
        logging.info(f"🧹 已清理 {len(cleaned)} 个中间文件: {', '.join(cleaned)}")
    else:
        logging.info("ℹ️  无中间文件需清理")

# ================== 业务工具函数（精简版） ==================
def clean_url(raw): return re.sub(r'[\$•].*|\s+.*', '', raw.strip()).rstrip('/?&')
def is_valid_url(u): 
    try: 
        r = urlparse(u); 
        return r.scheme in ("http", "https") and bool(r.netloc)
    except: 
        return False
def get_host_key(u): 
    try: 
        p = urlparse(u); 
        port = p.port or (443 if p.scheme == "https" else 80)
        return f"{p.hostname}:{port}" if p.hostname else None
    except: 
        return None
def normalize_channel_name(n): return re.sub(r'[高清HD标清\s]+', '', n).strip()
def guess_group(t): 
    for pat, grp in GROUP_RULES:
        if re.search(pat, t, re.IGNORECASE): return grp
    return "📺 其他频道"
def extract_logo(c):
"""生成频道Logo URL（安全处理特殊字符）"""
# 先清理频道名：移除非字母数字字符 → 转小写
clean_name = re.sub(r'[^\w]', '', c).lower()
return f"{LOGO_BASE}{clean_name}.png"
        
def is_valid_hls_content(txt): 
    txt = txt.strip()
    return txt.startswith("#EXTM3U") and any(k in txt for k in ["#EXTINF", "#EXT-X-STREAM-INF"])

def is_valid_hls_stream(url, timeout=TIMEOUT):
    headers = {"User-Agent": "Mozilla/5.0", "Accept": "*/*"}
    start = time.time()
    try:
        # HEAD快速探测
        try:
            h = requests.head(url, timeout=timeout//2, headers=headers, allow_redirects=True)
            if h.status_code not in (200, 206, 301, 302): 
                return {"alive": False, "latency": time.time()-start, "type": "dead"}
        except: pass
        
        # GET内容验证
        r = requests.get(url, timeout=timeout, headers=headers, stream=True, allow_redirects=True)
        if r.status_code != 200: 
            return {"alive": False, "latency": time.time()-start, "type": "dead"}
        
        content = b""
        for chunk in r.iter_content(512):
            content += chunk
            if len(content) > 2048: break
        text = content.decode('utf-8', errors='ignore')
        latency = time.time() - start
        
        if not is_valid_hls_content(text): 
            return {"alive": False, "latency": latency, "type": "not_hls"}
        
        t = "master" if "#EXT-X-STREAM-INF" in text else ("media" if ".ts" in text.lower() else "hls")
        return {"alive": True, "latency": latency, "type": t}
    except Exception as e:
        return {"alive": False, "latency": time.time()-start, "type": "error", "error": str(e)}

def parse_m3u(content):
    chs, lines = [], [l.strip() for l in content.splitlines() if l.strip()]
    i = 0
    while i < len(lines):
        if lines[i].upper().startswith("#EXTINF:"):
            name = lines[i].split(",",1)[1] if "," in lines[i] else "Unknown"
            if i+1 < len(lines) and lines[i+1] and not lines[i+1].startswith("#"):
                url = clean_url(lines[i+1])
                if is_valid_url(url):
                    chs.append({"name": name, "url": url})
                i += 2
                continue
        i += 1
    return chs

def load_input_urls():
    if not os.path.exists(BASE_URL_FILE):
        raise FileNotFoundError(f"❌ 配置文件未找到: {os.path.abspath(BASE_URL_FILE)}\n💡 请将 baseURL.txt 放在当前工作目录: {os.getcwd()}")
    urls = []
    with open(BASE_URL_FILE, "r", encoding="utf-8") as f:
        for i, line in enumerate(f,1):
            raw = line.strip()
            if raw and not raw.startswith("#") and raw.startswith(("http://","https://")):
                urls.append(raw)
            elif raw and not raw.startswith("#"):
                logging.warning(f"⚠️  忽略无效URL (第{i}行): {raw}")
    if not urls: raise ValueError("baseURL.txt中无有效源URL")
    return urls

def fetch_and_merge_m3u_sources(urls):
    merged = ["#EXTM3U"]
    s = requests.Session(); s.headers.update({"User-Agent": "Mozilla/5.0"})
    def fetch(u):
        try:
            r = s.get(u, timeout=10)
            if r.status_code == 200:
                return [l for l in r.text.splitlines() if not l.strip().upper().startswith("#EXTM3U")]
        except Exception as e:
            logging.warning(f"⚠️  源加载失败: {u[:40]}... ({type(e).__name__})")
        return []
    with ThreadPoolExecutor(max_workers=min(10, len(urls))) as e:
        for f in as_completed([e.submit(fetch, u) for u in urls]):
            merged.extend(f.result())
    return "\n".join(merged)

def send_bark_notification(title, stats, key):
    """✨ Bark通知：结构化分段 + 关键数据突出 + 手机端完美适配"""
    # 构建分组摘要（Top 8）
    top_groups = sorted(stats['groups'].items(), key=lambda x: x[1], reverse=True)[:8]
    group_lines = [f"• {g}: {c}个" for g, c in top_groups]
    if len(stats['groups']) > 8:
        group_lines.append(f"• ...（共{len(stats['groups'])}组）")
    
    # 精心设计通知体（每行≤35字符，符号引导，关键数据突出）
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
        safe_body = quote(body, safe='')  # \n → %0A，Bark端完美换行
        url = f"https://api.day.app/{key}/{safe_title}/{safe_body}?group=iptv&icon=📺&level=active"
        resp = requests.get(url, timeout=10)
        logging.info("✅ Bark通知发送成功" if resp.status_code == 200 else f"⚠️ Bark失败 (HTTP {resp.status_code})")
    except Exception as e:
        logging.error(f"❌ Bark异常: {e}")

# ================== 主流程 ==================
def main():
    setup_logger()
    logger = logging.getLogger()
    
    # 🔒 Step 0: 验证当前工作目录可写（关键排查点！）
    try:
        test_file = ".write_check.tmp"
        with open(test_file, 'w') as f:
            f.write("dir_check")
        os.remove(test_file)
        logger.info(f"✅ 工作目录可写: {os.getcwd()}")
    except Exception as e:
        logger.critical(f"❌ 工作目录不可写! 请检查权限: {e}\n💡 当前目录: {os.getcwd()}")
        return
    
    # --- Step 1-2: 加载源 + 合并M3U ---
    try:
        input_urls = load_input_urls()
        logger.info(f"📥 将从 {len(input_urls)} 个源合并M3U")
    except Exception as e:
        logger.error(f"❌ 源加载失败: {e}")
        return
    
    raw_content = fetch_and_merge_m3u_sources(input_urls)
    save_debug(raw_content, DEBUG_FILES[0], "合并原始M3U")
    if not raw_content.strip():
        logger.error("❌ 所有源均为空或加载失败")
        return
    
    # --- Step 3-4: 解析 + 分组 ---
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
    
    # --- Step 5: Host映射 ---
    host_to_urls, url_to_host = defaultdict(list), {}
    for items in grouped.values():
        for item in items:
            if (host := get_host_key(item["url"])):
                host_to_urls[host].append(item["url"])
                url_to_host[item["url"]] = host
    logger.info(f"🌐 唯一主机数: {len(host_to_urls)}")
    save_debug(dict(host_to_urls), DEBUG_FILES[2], "Host映射数据")
    
    # --- Step 6-7: Host测速 ---
    rep_urls = [([u for u in urls if u.endswith(('.m3u8','.m3u'))] or urls)[0] for urls in host_to_urls.values()]
    logger.info(f"⚡ HLS测速中... (共 {len(rep_urls)} 个主机)")
    
    host_quality, alive = {}, 0
    with ThreadPoolExecutor(max_workers=MAX_WORKERS) as executor:
        futures = {executor.submit(is_valid_hls_stream, url): url_to_host[url] for url in rep_urls}
        for future in as_completed(futures):
            host = futures[future]
            res = future.result()
            host_quality[host] = res
            if res["alive"]: alive += 1
    
    save_debug(host_quality, DEBUG_FILES[3], "Host测速结果")
    survival_rate = alive / len(rep_urls) * 100 if rep_urls else 0
    logger.info(f"✅ 存活主机: {alive}/{len(rep_urls)} ({survival_rate:.1f}%)")
    
    # --- Step 8: 频道优选 ---
    final_channels = []
    for ch, items in grouped.items():
        valid = [(host_quality[h]["latency"], i) 
                for i in items if (h := url_to_host.get(i["url"])) and host_quality.get(h, {}).get("alive")]
        if valid:
            valid.sort(key=lambda x: x[0])
            final_channels.append({"channel": ch, "original_name": valid[0][1]["original_name"], "url": valid[0][1]["url"]})
    logger.info(f"🎯 最终保留频道: {len(final_channels)}")
    
    # --- Step 9: 生成M3U（双重验证）---
    try:
        with open(OUTPUT_FILE, "w", encoding="utf-8") as f:
            f.write('#EXTM3U x-tvg-url="https://live.fanmingming.com/europe.xml.gz"\n')
            for item in final_channels:
                g = guess_group(item["original_name"])
                logo = extract_logo(item["channel"])
                f.write(f'#EXTINF:-1 tvg-id="{item["channel"]}" tvg-name="{item["channel"]}" '
                       f'tvg-logo="{logo}" group-title="{g}",{item["channel"]}\n{item["url"]}\n')
        if not verify_and_log(OUTPUT_FILE, "[输出] 直播源M3U"):
            raise Exception("M3U验证失败")
    except Exception as e:
        logger.error(f"❌ 生成M3U失败: {e}")
        return
    
    # --- Step 10: 生成报告 ---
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
    
    with open(REPORT_FILE, "w", encoding="utf-8") as f:
        f.write(report)
    verify_and_log(REPORT_FILE, "[输出] 清洗报告")
    
    # --- Step 11: Bark通知 ---
    stats = {
        "raw_channels": len(grouped),
        "unique_hosts": len(host_to_urls),
        "alive_hosts": alive,
        "survival_rate": survival_rate,
        "final_channels": len(final_channels),
        "groups": dict(group_count)
    }
    
    if (key := os.getenv("BARK_DEVICE_KEY", "").strip()):
        send_bark_notification("📺 IPTV_API源更新成功", stats, key)
    else:
        logger.info("ℹ️  未设置 BARK_DEVICE_KEY，跳过通知")
    
    # ================== 🔑 关键：清理中间文件 ==================
    # 💡 排查问题时：注释掉下一行 → 所有 debug_* 文件将保留供分析
    cleanup_debug_files()

if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        logging.info("\n⚠️  用户中断执行")
        exit(1)
    except Exception as e:
        logging.exception(f"❌ 脚本执行异常: {e}")
        logging.info("💡 异常发生！中间文件已保留（清理函数未执行）")
        exit(1)
