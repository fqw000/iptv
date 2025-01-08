from selenium import webdriver
from selenium.webdriver.common.by import By
from selenium.webdriver.chrome.service import Service
from selenium.webdriver.support.ui import WebDriverWait
from selenium.webdriver.support import expected_conditions as EC
import time
import os

# IP 列表
ip_list = [
    "39.134.159.108", "39.134.91.90", "39.134.70.115", "39.135.122.254",
    "39.136.71.25", "39.135.122.253", "39.136.71.22", "39.134.91.91",
    "39.134.91.238", "39.134.70.118", "39.136.198.120"
]

# 配置 Chrome 无头模式
options = webdriver.ChromeOptions()
options.add_argument('--headless')
options.add_argument('--disable-gpu')

# 设置 ChromeDriver 路径
service = Service('/usr/local/bin/chromedriver')
driver = webdriver.Chrome(service=service, options=options)

# 文件保存路径
output_file = "ping_results.txt"

# 遍历 IP 列表
with open(output_file, "w") as f:
    for ip in ip_list:
        url = f"https://ping.pe/{ip}"
        print(f"Processing IP: {ip}...")
        f.write(f"Processing IP: {ip}...\n")

        try:
            # 加载页面
            driver.get(url)
            # 等待 <table> 元素加载
            WebDriverWait(driver, 20).until(
                EC.presence_of_element_located((By.CSS_SELECTOR, "table.pingtable"))
            )

            # 提取 <table> 元素
            ping_table = driver.find_element(By.CSS_SELECTOR, "table.pingtable")

            # 查找所有符合条件的 <tr>
            rows = ping_table.find_elements(By.CSS_SELECTOR, "tr[id$='-tr']")

            # 提取数据
            for row in rows:
                location = row.find_element(By.XPATH, "./td[1]").text.strip()
                latency = row.find_element(By.XPATH, "./td[2]").text.strip()
                print(f"Location: {location}, Latency: {latency}")
                f.write(f"Location: {location}, Latency: {latency}\n")

        except Exception as e:
            print(f"Error processing IP {ip}: {e}")
            f.write(f"Error processing IP {ip}: {e}\n")

        print("-" * 50)
        f.write("-" * 50 + "\n")

# 关闭浏览器
driver.quit()
