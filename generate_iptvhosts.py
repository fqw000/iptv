import requests
from bs4 import BeautifulSoup
import re

# 从 bs4_ip138.py 中复制的函数
def getip138(url, url_type):
    headers = {
        'Accept': '*/*',
        'Accept-Language': 'en-US,en;q=0.8',
        'Cache-Control': 'max-age=0',
        'User-Agent': 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/48.0.2564.116 Safari/537.36',
        'Connection': 'keep-alive',
        'Referer': 'http://www.baidu.com/'
    }
    ip138_url = "https://site.ip138.com/"
    re_pattern_ip = re.compile(r'<li><span class="date">.*</span><a href=.* target="_blank">(.*)</a></li>')
    re_pattern_domain = re.compile(r'<p>.<span class="date">.*</span>.<a href=.* target="_blank">(.*)</a>.</p>', re.DOTALL)
    req_count = 0
    while True: 
        r = requests.get(ip138_url + url, headers=headers)
        req_count += 1
        if r.status_code == 200:
            break
        if req_count > 5:
            print("未能成功请求:" + url)
            return []
    
    r.encoding = r.apparent_encoding
    soup = BeautifulSoup(r.text, "html.parser")

    if url_type == "ip":
        org_links = soup.find_all('li')
    elif url_type == "domain":
        org_links = soup.find_all('p')
    
    links = []
    for org_link in org_links:
        org_link = str(org_link)
        if url_type == "ip":
            if len(re_pattern_ip.findall(org_link)):
                links.append(re_pattern_ip.findall(org_link)[0])
        elif url_type == "domain":
            if len(re_pattern_domain.findall(org_link)):
                links.append(re_pattern_domain.findall(org_link)[0])
    return links

# 解析 DNS 并生成 hosts 文件
def resolve_dns_and_generate_hosts(domains):
    hosts_content = ""
    for domain in domains:
        print(f"Resolving DNS for: {domain}")
        ip_addresses = getip138(domain, "domain")
        for ip in ip_addresses:
            if not ip.startswith("1.1."):
                hosts_content += f"{ip} {domain}\n"
    return hosts_content

# 保存 hosts 文件
def save_hosts_file(content, filename="iptvhosts"):
    with open(filename, "w") as f:
        f.write(content)

if __name__ == "__main__":
    domains = [
        "cache.ott.ystenlive.itv.cmvideo.cn",
        "cache.ott.bestlive.itv.cmvideo.cn",
        "cache.ott.wasulive.itv.cmvideo.cn",
        "cache.ott.fifalive.itv.cmvideo.cn"，
        "cache.ott.hnbblive.itv.cmvideo.cn"
    ]
    hosts_content = resolve_dns_and_generate_hosts(domains)
    save_hosts_file(hosts_content)
    print("Hosts file generated successfully.")
