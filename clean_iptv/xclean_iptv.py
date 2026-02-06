import os
import requests
import re
import pandas as pd
from urllib.parse import urlparse, quote
import subprocess
import time
import random
import shutil

# Function to clean up intermediate files (comment out calls to this if needed for debugging)
def cleanup_intermediates(files):
    for file in files:
        if os.path.exists(file):
            os.remove(file)

# Read base URLs from baseURL.txt
def read_base_urls(file_path='baseURL.txt'):
    if not os.path.exists(file_path):
        raise FileNotFoundError(f"{file_path} not found.")
    
    valid_urls = []
    with open(file_path, 'r', encoding='utf-8') as f:
        for line in f:
            line = line.strip()
            if not line:
                continue
            # 跳过注释（# 开头）、非URL行
            if line.startswith('#') or not re.match(r'^https?://', line):
                # print(f"忽略: {line}")  # 调试时打开
                continue
            valid_urls.append(line)
    
    print(f"读取到 {len(valid_urls)} 个有效源地址")
    return valid_urls

# Download and merge M3U content
def download_and_merge(urls, output_file='merged.m3u'):
    with open(output_file, 'w', encoding='utf-8') as outfile:
        outfile.write('#EXTM3U\n')
        for url in urls:
            try:
                response = requests.get(url, timeout=15)
                response.raise_for_status()  # 非200抛异常
                content = response.text
                lines = content.splitlines()
                if lines and lines[0].startswith('#EXTM3U'):
                    lines = lines[1:]
                outfile.write('\n'.join(lines) + '\n\n')  # 加空行分隔不同源
                print(f"成功下载: {url}")
            except Exception as e:
                print(f"下载失败 {url} → {e}")
    return output_file

# Parse M3U to DataFrame
def parse_m3u(m3u_file):
    channels = []
    with open(m3u_file, 'r', encoding='utf-8') as f:
        lines = f.readlines()
    i = 0
    while i < len(lines):
        if lines[i].startswith('#EXTINF:'):
            extinf = lines[i].strip()
            url = lines[i+1].strip() if i+1 < len(lines) else ''
            # Extract attributes
            tvg_id = re.search(r'tvg-id="([^"]*)"', extinf)
            tvg_name = re.search(r'tvg-name="([^"]*)"', extinf)
            tvg_logo = re.search(r'tvg-logo="([^"]*)"', extinf)
            group_title = re.search(r'group-title="([^"]*)"', extinf)
            channel_name = extinf.split(',')[-1].strip() if ',' in extinf else ''
            
            channels.append({
                'tvg_id': tvg_id.group(1) if tvg_id else '',
                'tvg_name': tvg_name.group(1) if tvg_name else channel_name,
                'tvg_logo': tvg_logo.group(1) if tvg_logo else '',
                'group_title': group_title.group(1) if group_title else '',
                'channel_name': channel_name,
                'url': url
            })
            i += 2
        else:
            i += 1
    df = pd.DataFrame(channels)
    df.to_csv('parsed_channels.csv', index=False, encoding='utf-8')  # Intermediate file
    return df

# Clean channel names
def clean_channel_names(df):
    def normalize_name(name):
        name = re.sub(r'\s+', ' ', name.strip())  # Remove extra spaces
        name = re.sub(r'[\u4e00-\u9fa5]+', lambda m: m.group(0).upper() if len(m.group(0)) < 3 else m.group(0), name)  # Example normalization, adjust as needed
        name = name.replace('HD', '高清').replace('SD', '标清')  # Standardize terms
        return name
    df['clean_name'] = df['channel_name'].apply(normalize_name)
    df.to_csv('cleaned_channels.csv', index=False, encoding='utf-8')  # Intermediate
    return df

# Deduplicate based on clean_name and group_title
def deduplicate(df):
    df = df.drop_duplicates(subset=['clean_name', 'group_title', 'url'])
    df.to_csv('deduped_channels.csv', index=False, encoding='utf-8')  # Intermediate
    return df

# Assign groups, including special handling for children/animation
def assign_groups(df):
    # Define group mappings (expand as needed)
    group_map = {
        '新闻': ['新闻', '资讯', 'CCTV13', '凤凰'],
        '体育': ['体育', 'CCTV5', '广东体育'],
        '影视': ['电影', '电视剧', 'CCTV6', '翡翠台'],
        '教育': ['教育', 'CETV'],
        '其他': []  # Catch-all
    }
    
    # Children/Animation keywords
    children_keywords = ['儿童', '少儿', '动漫', '动画', '卡通', 'CCTV-14']
    
    def get_group(row):
        name = row['clean_name'].lower()
        original_group = row['group_title']
        for g, keywords in group_map.items():
            if any(k.lower() in name or k.lower() in original_group for k in keywords):
                return g
        if any(k.lower() in name for k in children_keywords):
            return '儿童/动画'
        return '其他'
    
    df['new_group'] = df.apply(get_group, axis=1)
    
    # Duplicate children channels to '动画' group
    children_df = df[df['new_group'] == '儿童/动画'].copy()
    children_df['new_group'] = '动画'
    df = pd.concat([df, children_df], ignore_index=True)
    
    df.to_csv('grouped_channels.csv', index=False, encoding='utf-8')  # Intermediate
    return df

# Extract unique hosts with ports
def extract_hosts(df):
    def get_host(url):
        parsed = urlparse(url)
        host = parsed.hostname
        port = parsed.port
        return f"{host}:{port}" if port else host
    df['host'] = df['url'].apply(get_host)
    unique_hosts = df['host'].unique()
    pd.Series(unique_hosts).to_csv('unique_hosts.csv', index=False, header=['host'])  # Intermediate
    return df, unique_hosts

# Test host quality: random URL per host, check validity and speed
def test_hosts(df, unique_hosts):
    host_quality = {}
    for host in unique_hosts:
        host_urls = df[df['host'] == host]['url'].tolist()
        if host_urls:
            test_url = random.choice(host_urls)
            # Test validity with ffprobe (assume ffmpeg installed)
            start_time = time.time()
            try:
                result = subprocess.run(['ffprobe', '-v', 'error', '-select_streams', 'v:0', '-show_entries', 'stream=width,height', '-of', 'default=noprint_wrappers=1:nokey=1', test_url], timeout=10, capture_output=True)
                valid = result.returncode == 0
                latency = time.time() - start_time
            except:
                valid = False
                latency = float('inf')
            host_quality[host] = {'valid': valid, 'latency': latency}
    quality_df = pd.DataFrame.from_dict(host_quality, orient='index')
    quality_df.to_csv('host_quality.csv', index=False)  # Intermediate
    return host_quality

# Filter invalid hosts and retain best per channel
def filter_and_select_best(df, host_quality):
    # Remove invalid
    df = df[df['host'].apply(lambda h: host_quality.get(h, {'valid': False})['valid'])]
    
    # Classify hosts by latency: good (<5s), medium (5-10s), bad (>10s)
    def classify_latency(lat):
        if lat < 5: return 'good'
        elif lat < 10: return 'medium'
        else: return 'bad'
    
    df['host_class'] = df['host'].apply(lambda h: classify_latency(host_quality[h]['latency']))
    
    # Per channel (clean_name), retain only 'good' hosts, fallback to 'medium', limit to 3-5
    def select_best(group):
        good = group[group['host_class'] == 'good']
        if not good.empty:
            return good.head(5)
        medium = group[group['host_class'] == 'medium']
        if not medium.empty:
            return medium.head(5)
        return group.head(5)  # Fallback
    
    df = df.groupby('clean_name').apply(select_best).reset_index(drop=True)
    df.to_csv('filtered_channels.csv', index=False, encoding='utf-8')  # Intermediate
    return df

# Generate final M3U
def generate_m3u(df, output_file='final.m3u'):
    with open(output_file, 'w', encoding='utf-8') as f:
        f.write('#EXTM3U\n')
        for _, row in df.iterrows():
            extinf = f'#EXTINF:-1 tvg-id="{row["tvg_id"]}" tvg-name="{row["tvg_name"]}" tvg-logo="{row["tvg_logo"]}" group-title="{row["new_group"]}",{row["channel_name"]}\n'
            f.write(extinf + row['url'] + '\n')
    return output_file

# Send Bark notification
def send_bark_notification(df, final_file):
    bark_key = os.environ.get('BARK_DEVICE_KEY')
    if not bark_key:
        print("BARK_DEVICE_KEY not set.")
        return
    
    total_sources = len(df)
    live_sources = len(df)  # Assuming all filtered are live
    group_stats = df['new_group'].value_counts().to_dict()
    msg = f"存活源: {live_sources}/{total_sources}\n分组统计: {group_stats}"
    msg_encoded = quote(msg, safe='')
    title = "IPTV 更新报告"
    title_encoded = quote(title, safe='')
    
    curl_cmd = f'curl -s "https://api.day.app/{bark_key}/{title_encoded}/{msg_encoded}?isArchive=1"'
    result = os.system(curl_cmd)
    if result != 0:
        print("错误: Bark 通知发送失败。")

# Main function
def main():
    intermediates = ['merged.m3u', 'parsed_channels.csv', 'cleaned_channels.csv', 'deduped_channels.csv',
                     'grouped_channels.csv', 'unique_hosts.csv', 'host_quality.csv', 'filtered_channels.csv']
    
    urls = read_base_urls()
    merged = download_and_merge(urls)
    df = parse_m3u(merged)
    df = clean_channel_names(df)
    df = deduplicate(df)
    df = assign_groups(df)
    df, unique_hosts = extract_hosts(df)
    host_quality = test_hosts(df, unique_hosts)
    df = filter_and_select_best(df, host_quality)
    final_m3u = generate_m3u(df)
    send_bark_notification(df, final_m3u)
    
    # cleanup_intermediates(intermediates)  # Comment out for debugging

if __name__ == '__main__':
    main()
