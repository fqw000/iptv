import os
import requests
import re
import pandas as pd
from urllib.parse import urlparse, quote
import subprocess
import time
import random
import concurrent.futures
import numpy as np
import socket

# ------------------ 配置区 ------------------
MAX_WORKERS = 12          # 并行线程数，根据 Actions runner 调整（ubuntu-latest 建议 8-16）
SAMPLE_SIZE_PER_HOST = 2  # 每个主机随机采样几个 URL 测平均延迟
CONNECT_TIMEOUT = 3       # 连接超时秒（借鉴 bash 的 --connect-timeout 3）
MAX_TIME = 10             # 总超时秒（借鉴 bash 的 --max-time 10）
MAX_RETRIES = 1           # 每个测速尝试重试次数

BARK_TITLE = "IPTV 更新报告"
DEFAULT_HEADERS = {
    'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36'
}


# ------------------ 工具函数 ------------------
def cleanup_intermediates(files):
    """删除中间文件，调试时注释掉调用"""
    for file in files:
        if os.path.exists(file):
            os.remove(file)


def read_base_urls(file_path='baseURL.txt'):
    if not os.path.exists(file_path):
        raise FileNotFoundError(f"{file_path} not found.")
    
    valid_urls = []
    with open(file_path, 'r', encoding='utf-8') as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith('#'):
                continue
            if re.match(r'^https?://', line):
                valid_urls.append(line)
    
    if not valid_urls:
        raise ValueError("baseURL.txt 中没有找到任何有效的 http/https URL")
    
    print(f"读取到 {len(valid_urls)} 个有效源地址")
    return valid_urls


def download_and_merge(urls, output_file='merged.m3u'):
    with open(output_file, 'w', encoding='utf-8') as outfile:
        outfile.write('#EXTM3U\n')
        for url in urls:
            try:
                resp = requests.get(url, timeout=15, headers=DEFAULT_HEADERS)
                resp.raise_for_status()
                content = resp.text
                lines = content.splitlines()
                if lines and lines[0].startswith('#EXTM3U'):
                    lines = lines[1:]
                outfile.write('\n'.join(lines) + '\n\n')
                print(f"成功下载: {url}")
            except Exception as e:
                print(f"下载失败 {url} → {e}")
    return output_file


def parse_m3u(m3u_file):
    channels = []
    with open(m3u_file, 'r', encoding='utf-8') as f:
        lines = f.readlines()
    
    i = 0
    while i < len(lines):
        if lines[i].startswith('#EXTINF:'):
            extinf = lines[i].strip()
            url_line = lines[i + 1].strip() if i + 1 < len(lines) else ''
            if not url_line:
                i += 1
                continue
            
            tvg_id = re.search(r'tvg-id="([^"]*)"', extinf)
            tvg_name = re.search(r'tvg-name="([^"]*)"', extinf)
            tvg_logo = re.search(r'tvg-logo="([^"]*)"', extinf)
            group_title = re.search(r'group-title="([^"]*)"', extinf)
            channel_name = extinf.split(',')[-1].strip() if ',' in extinf else ''
            
            channels.append({
                'tvg_id': tvg_id.group(1) if tvg_id else '',
                'tvg_name': tvg_name.group(1) if tvg_name else channel_name,
                'tvg_logo': tvg_logo.group(1) if tvg_logo else '',
                'group_title': group_title.group(1) if group_title else '未分组',
                'channel_name': channel_name,
                'url': url_line
            })
            i += 2
        else:
            i += 1
    
    df = pd.DataFrame(channels)
    df.to_csv('parsed_channels.csv', index=False, encoding='utf-8')
    return df


def clean_channel_names(df):
    def normalize_name(name):
        name = re.sub(r'\s+', ' ', name.strip())
        name = name.replace('HD', '高清').replace('SD', '标清').replace('PLUS', '+')
        return name
    
    df['clean_name'] = df['channel_name'].apply(normalize_name)
    df.to_csv('cleaned_channels.csv', index=False, encoding='utf-8')
    return df


def deduplicate(df):
    df = df.drop_duplicates(subset=['clean_name', 'group_title', 'url'])
    df.to_csv('deduped_channels.csv', index=False, encoding='utf-8')
    return df


def assign_groups(df):
    group_keywords = {
        '央视频道': ['央视', 'CCTV'],
        '卫视频道': ['卫视'],
        '新闻': ['新闻', '资讯', '凤凰资讯'],
        '体育': ['体育', '运动'],
        '影视': ['电影', '电视剧', '影视频道'],
        '少儿': ['少儿', '儿童', '卡通', '动漫', '动画', 'CCTV-14'],
        '教育': ['教育', 'CETV'],
    }
    
    def get_group(row):
        name_lower = row['clean_name'].lower()
        group_lower = row['group_title'].lower()
        
        for g, kws in group_keywords.items():
            if any(kw.lower() in name_lower or kw.lower() in group_lower for kw in kws):
                return g
        
        return '其他'
    
    df['new_group'] = df.apply(get_group, axis=1)
    
    # 儿童/动画频道复制一份到“动画”组
    children = df[df['new_group'].str.contains('少儿|儿童|动画|动漫|卡通|CCTV-14', case=False, na=False)].copy()
    children['new_group'] = '动画'
    df = pd.concat([df, children], ignore_index=True)
    
    df.to_csv('grouped_channels.csv', index=False, encoding='utf-8')
    return df


def extract_hosts(df):
    def get_host(url):
        parsed = urlparse(url)
        if parsed.hostname:
            return f"{parsed.hostname}:{parsed.port}" if parsed.port else parsed.hostname
        return None
    
    df['host'] = df['url'].apply(get_host)
    df = df[df['host'].notna()]
    unique_hosts = df['host'].unique()
    pd.Series(unique_hosts).to_csv('unique_hosts.csv', index=False, header=['host'])
    return df, unique_hosts


def is_valid_hls_content(content):
    """检查是否包含 HLS 关键标识，放宽条件"""
    has_extm3u = bool(re.search(r'#EXTM3U', content, re.I))
    return has_extm3u  # 临时放宽，只检查 #EXTM3U


def check_port_connectivity(host, port=80, timeout=1):
    """借鉴 bash nc -w 1 检查端口连通性"""
    try:
        with socket.create_connection((host, port), timeout=timeout):
            return True
    except:
        return False


def test_single_host(host, host_urls):
    latencies = []
    host_name, port_str = host.rsplit(':', 1) if ':' in host else (host, '80')
    port = int(port_str)
    
    # 步骤1: 连通性检测 (借鉴 nc)
    if not check_port_connectivity(host_name, port, timeout=1):
        return {'valid': False, 'latency': float('inf')}
    
    for _ in range(SAMPLE_SIZE_PER_HOST):
        for attempt in range(MAX_RETRIES + 1):
            try:
                url = random.choice(host_urls)
                # 步骤2: 用 curl 测速和有效性 (借鉴 bash curl --connect-timeout 3 --max-time 10 -w %{speed_download})
                # 但这里用 %{time_total} 作为 latency, 并获取内容检查
                curl_cmd = [
                    'curl', '-s', '--connect-timeout', str(CONNECT_TIMEOUT), '--max-time', str(MAX_TIME),
                    '-w', '%{time_total}\n%{http_code}\n%{speed_download}', url
                ]
                proc = subprocess.run(curl_cmd, capture_output=True, text=True)
                
                output = proc.stdout.splitlines()
                if len(output) < 3:
                    continue
                
                time_total = float(output[0])
                http_code = int(output[1])
                speed_download = float(output[2])
                
                if http_code != 200 or speed_download == 0:
                    continue
                
                # 获取内容检查 HLS (需单独 curl -s URL)
                content_proc = subprocess.run(['curl', '-s', '--connect-timeout', str(CONNECT_TIMEOUT), '--max-time', str(MAX_TIME), url], capture_output=True, text=True)
                content = content_proc.stdout
                if not is_valid_hls_content(content):
                    continue
                
                latencies.append(time_total)  # 用 time_total 作为 latency
                break
            
            except Exception as e:
                print(f"测试 {url} 异常 (尝试 {attempt}): {e}")
                if attempt == MAX_RETRIES:
                    pass
                time.sleep(0.5)
    
    if latencies:
        return {'valid': True, 'latency': sum(latencies) / len(latencies)}
    return {'valid': False, 'latency': float('inf')}


def test_hosts(df, unique_hosts):
    host_to_urls = df.groupby('host')['url'].apply(list).to_dict()
    host_quality = {}
    
    with concurrent.futures.ThreadPoolExecutor(max_workers=MAX_WORKERS) as executor:
        futures = {
            executor.submit(test_single_host, host, host_to_urls.get(host, [])): host
            for host in unique_hosts
        }
        
        for future in concurrent.futures.as_completed(futures):
            host = futures[future]
            try:
                result = future.result()
                host_quality[host] = result
                print(f"{host} → {result}")
            except Exception as e:
                host_quality[host] = {'valid': False, 'latency': float('inf')}
                print(f"{host} 异常: {e}")
    
    # 动态分类
    valid_lats = [q['latency'] for q in host_quality.values() if q['valid'] and q['latency'] < 30]
    if valid_lats:
        p25, p75 = np.percentile(valid_lats, [25, 75])
        def classify(lat):
            if lat <= p25: return 'good'
            if lat <= p75: return 'medium'
            return 'bad'
    else:
        classify = lambda lat: 'bad' if lat > 5 else 'medium'
    
    for h, q in host_quality.items():
        if q['valid']:
            q['class'] = classify(q['latency'])
    
    pd.DataFrame.from_dict(host_quality, orient='index').to_csv('host_quality.csv', encoding='utf-8')
    return host_quality


def filter_and_select_best(df, host_quality):
    df = df[df['host'].isin([h for h, q in host_quality.items() if q['valid']])]
    
    def select_best(group):
        group = group.copy()
        group['host_class'] = group['host'].map(lambda h: host_quality.get(h, {}).get('class', 'bad'))
        good = group[group['host_class'] == 'good']
        if not good.empty:
            return good.sample(min(5, len(good)))
        medium = group[group['host_class'] == 'medium']
        if not medium.empty:
            return medium.sample(min(5, len(medium)))
        return group.sample(min(5, len(group)))
    
    df = df.groupby('clean_name', group_keys=False).apply(select_best).reset_index(drop=True)
    df.to_csv('filtered_channels.csv', index=False, encoding='utf-8')
    return df


def generate_m3u(df, output_file='final_live.m3u'):
    with open(output_file, 'w', encoding='utf-8') as f:
        f.write('#EXTM3U\n')
        for _, row in df.iterrows():
            extinf = f'#EXTINF:-1 tvg-id="{row["tvg_id"]}" tvg-name="{row["tvg_name"]}" tvg-logo="{row["tvg_logo"]}" group-title="{row["new_group"]}",{row["channel_name"]}\n'
            f.write(extinf)
            f.write(row['url'] + '\n')
    print(f"生成最终 M3U: {output_file}，共 {len(df)} 条")
    return output_file


def send_bark_notification(df):
    bark_key = os.environ.get('BARK_DEVICE_KEY')
    if not bark_key:
        print("未设置 BARK_DEVICE_KEY，跳过通知")
        return
    
    total = len(df)
    live = total  # 已过滤
    groups = df['new_group'].value_counts().to_dict()
    clean_name_count = df['clean_name'].nunique() if 'clean_name' in df.columns and not df.empty else 0
    msg = f"存活源: {live}\n总频道数: {clean_name_count}\n分组统计: {groups}"
    msg_enc = quote(msg)
    title_enc = quote(BARK_TITLE)
    
    cmd = f'curl -s "https://api.day.app/{bark_key}/{title_enc}/{msg_enc}?isArchive=1" || echo "Bark 发送失败"'
    os.system(cmd)


# ------------------ 主流程 ------------------
def main():
    intermediates = [
        'merged.m3u', 'parsed_channels.csv', 'cleaned_channels.csv',
        'deduped_channels.csv', 'grouped_channels.csv', 'unique_hosts.csv',
        'host_quality.csv', 'filtered_channels.csv'
    ]
    
    try:
        urls = read_base_urls()
        merged_file = download_and_merge(urls)
        df = parse_m3u(merged_file)
        df = clean_channel_names(df)
        df = deduplicate(df)
        df = assign_groups(df)
        df, hosts = extract_hosts(df)
        quality = test_hosts(df, hosts)
        df = filter_and_select_best(df, quality)
        final_file = generate_m3u(df)
        send_bark_notification(df)
        
        # cleanup_intermediates(intermediates)  # 调试时注释此行
    except Exception as e:
        print(f"主流程异常: {e}")
        raise


if __name__ == '__main__':
    main()
