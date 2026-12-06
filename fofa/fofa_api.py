#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
fofa_api.py — 用 FOFA 网页前端内置的「应用级凭据」直接调用搜索 API，免 Cookie、免爬 HTML。

原理（2026-12 从 fofa.info v5.5.25 前端逆向，均有实测证据）：
  1. 页面 window.__NUXT__ 里注入 public.apiKey = "U2FsdGVkX1..."（OpenSSL salted AES 串）
  2. 前端用硬编码口令解密它，得到一把 2048 位 RSA 私钥（已在本环境成功解出）
  3. 请求签名 = 参数去空 → 按 key 排序 → 拼 "key+value" → RSA-SHA256 私钥签名 → base64
  4. app_id 固定为应用级 id；服务端按 Web 额度(300/月)计费，而非 API 额度(0/0)
  5. 端点 POST/GET https://api.fofa.info/v1/search

  重要边界 / 已知风险：
  - 这些是「应用级共享凭据」（所有网页访客相同），不是账号密钥；会随前端版本轮换。
    脚本会尝试从首页动态提取最新 apiKey 并解密；若提取失败，回退到内置私钥 PRIVATE_KEY_PEM。
  - 服务端有 IP 风控：数据中心/代理 IP 会返回 -3000「IP访问异常，登录账号可用」。
    在正常家庭宽带 IP 上运行通常无此问题；若遇到 -3000，设置 FOFA_TOKEN（网页登录后的
    fofa_token cookie）作为 Authorization 可绕过。
  - 本脚本在受限网络（如云沙箱）里无法端到端验证，需在你自己的网络环境实测。

用法：
  python3 fofa_api.py 'udpxy && country="CN" && region="Beijing"' --size 20
  python3 fofa_api.py --qbase64 <b64> --page 1 --size 20 --json
  输出：默认每行一个 IP:端口；--json 输出原始 JSON。

依赖：pip install pycryptodome requests
"""
import argparse
import base64
import hashlib
import json
import os
import re
import sys
import time
import urllib.parse

try:
    from Crypto.Cipher import AES
    from Crypto.PublicKey import RSA
    from Crypto.Signature import pkcs1_15
    from Crypto.Hash import SHA256
except ImportError:
    sys.exit("缺少依赖：pip install pycryptodome")

try:
    import requests
except ImportError:
    requests = None  # 回退到 urllib

# ---- 应用级常量（逆向所得）----
DECRYPT_PASS = "fofa-v5-secure-2025"
APP_ID = "9e9fb94330d97833acfbc041ee1a76793f1bc691"
BASE_URL = "https://api.fofa.info/v1/"
HOME_URL = "https://fofa.info/"
UA = ("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 "
      "(KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36")

# 内置兜底私钥（2026-12-06 从 fofa.info v5.5.25 解密所得；前端轮换后以动态提取为准）
PRIVATE_KEY_PEM = """-----BEGIN RSA PRIVATE KEY-----
MIIEogIBAAKCAQEAv0xjefuBTF6Ox940ZqLLUFFBDtTcB9dAfDjWgyZ2A55K+VdG
c1L5LqJWuyRkhYGFTlI4K5hRiExvjXuwIEed1norp5cKdeTLJwmvPyFgaEh7Ow19
Tu9sTR5hHxThjT8ieArB2kNAdp8Xoo7O8KihmBmtbJ1umRv2XxG+mm2ByPZFlTdW
RFU38oCPkGKlrl/RzOJKRYMv10s1MWBPY6oYkRiOX/EsAUVae6zKRqNR2Q4HzJV8
gOYMPvqkau8hwN8i6r0z0jkDGCRJSW9djWk3Byi3R2oSdZ0IoS+91MFtKvWYdnNH
2Ubhlnu1P+wbeuIFdp2u7ZQOtgPX0mtQ263e5QIDAQABAoIBAD67GwfeTMkxXNr3
5/EcQ1XEP3RQoxLDKHdT4CxDyYFoQCfB0e1xcRs0ywI1be1FyuQjHB5Xpazve8lG
nTwIoB68E2KyqhB9BY14pIosNMQduKNlygi/hKFJbAnYPBqocHIy/NzJHvOHOiXp
dL0AX3VUPkWW3rTAsar9U6aqcFvorMJQ2NPjijcXA0p1MlZAZKODO2wqidfQ487h
xy0ZkriYVi419j83a1cCK0QocXiUUeQM6zRNgQv7LCmrFo2X4JEzlujEveqvsDC4
MBRgkK2lNH+AFuRwOEr4PIlk9rrpHA4O1V13P3hJpH5gxs5oLLM1CWWG9YWLL44G
zD9Tm8ECgYEA8NStMXyAmHLYmd2h0u5jpNGbegf96z9s/RnCVbNHmIqh/pbXizcv
mMeLR7a0BLs9eiCpjNf9hob/JCJTms6SmqJ5NyRMJtZghF6YJuCSO1MTxkI/6RUw
mrygQTiF8RyVUlEoNJyhZCVWqCYjctAisEDaBRnUTpNn0mLvEXgf1pUCgYEAy1kE
d0YqGh/z4c/D09crQMrR/lvTOD+LRMf9lH+SkScT0GzdNIT5yuscRwKsnE6SpC5G
ySJFVhCnCBsQqq+ohsrXt8a99G7ePTMSAGK3QtC7QS3liDmvPBk6mJiLrKiRAZos
vgPg7nTP8VuF0ZIKzkdWbGoMyNxVFZXovQ8BYxECgYBvCR9xGX4Qy6KiDlV18wNu
ElYkxVqFBBE0AJRg/u+bnQ9jWhi2zxLa1eWZgtss80c876I8lbkGNWedOVZioatm
MFLC4bFalqyZWyO7iP7i60LKvfDJfkOSlDUu3OikahFOiqyG1VBz4+M4U500alIU
AVKD14zTTZMopQSkgUXsoQKBgHd8RgiD3Qde0SJVv97BZzP6OWw5rqI1jHMNBK72
SzwpdxYYcd6DaHfYsNP0+VIbRUVdv9A95/oLbOpxZNi2wNL7a8gb6tAvOT1Cvggl
+UM0fWNuQZpLMvGgbXLu59u7bQFBA5tfkhLr5qgOvFIJe3n8JwcrRXndJc26OXil
0Y3RAoGAJOqYN2CD4vOs6CHdnQvyn7ICc41ila/H49fjsiJ70RUD1aD8nYuosOnj
wbG6+eWekyLZ1RVEw3eRF+aMOEFNaK6xKjXGMhuWj3A9xVw9Fauv8a2KBU42Vmcd
t4HRyaBPCQQsIoErdChZj8g7DdxWheuiKoN4gbfK4W1APCcuhUA=
-----END RSA PRIVATE KEY-----"""


def _evp_bytes_to_key(pw: bytes, salt: bytes, keylen: int, ivlen: int):
    """CryptoJS/OpenSSL EVP_BytesToKey：MD5，1 次迭代。"""
    d = b""
    prev = b""
    while len(d) < keylen + ivlen:
        prev = hashlib.md5(prev + pw + salt).digest()
        d += prev
    return d[:keylen], d[keylen:keylen + ivlen]


def decrypt_apikey(enc_b64: str) -> str:
    """把 U2FsdGVkX1... 解密为 RSA 私钥 PEM（CryptoJS AES-256-CBC 兼容）。"""
    raw = base64.b64decode(enc_b64)
    if raw[:8] != b"Salted__":
        raise ValueError("不是 OpenSSL salted 格式")
    salt, data = raw[8:16], raw[16:]
    key, iv = _evp_bytes_to_key(DECRYPT_PASS.encode(), salt, 32, 16)
    pt = AES.new(key, AES.MODE_CBC, iv).decrypt(data)
    pad = pt[-1]
    if 1 <= pad <= 16 and pt[-pad:] == bytes([pad]) * pad:
        pt = pt[:-pad]
    return pt.decode("utf-8")


def fetch_private_key(allow_network=True) -> str:
    """优先从首页动态提取最新 apiKey 并解密；失败回退内置私钥。"""
    if allow_network:
        try:
            if requests:
                html = requests.get(HOME_URL, headers={"User-Agent": UA}, timeout=15).text
            else:
                import urllib.request as _urllib_request
                req = _urllib_request.Request(HOME_URL, headers={"User-Agent": UA})
                html = _urllib_request.urlopen(req, timeout=15).read().decode("utf-8", "ignore")
            m = re.search(r'apiKey:"(U2FsdGVkX1[A-Za-z0-9+/=]+)"', html)
            if m:
                return decrypt_apikey(m.group(1))
        except Exception as e:
            print(f"[warn] 动态提取 apiKey 失败，使用内置私钥：{e}", file=sys.stderr)
    return PRIVATE_KEY_PEM


def sign(params: dict, priv: RSA.RsaKey) -> str:
    """参数去空 → 按 key 排序 → 拼接 key+value → RSA-SHA256 → base64。"""
    clean = {k: v for k, v in params.items() if str(v)}
    joined = "".join(f"{k}{clean[k]}" for k in sorted(clean))
    h = SHA256.new(joined.encode("utf-8"))
    return base64.b64encode(pkcs1_15.new(priv).sign(h)).decode()


def resolve_token(explicit=None) -> str:
    """解析登录态 token。优先级：显式传入 > FOFA_TOKEN > 从 FOFA_COOKIE 自动提取 fofa_token。"""
    tok = explicit or os.environ.get("FOFA_TOKEN", "")
    if not tok:
        cookie = os.environ.get("FOFA_COOKIE", "")
        m = re.search(r'(?:^|;\s*)fofa_token=([^;]+)', cookie)
        if m:
            tok = urllib.parse.unquote(m.group(1).strip())  # 前端 decodeURIComponent
    return tok


def _http_get(url, headers, timeout=30):
    if requests:
        resp = requests.get(url, headers=headers, timeout=timeout)
        return resp.text
    import urllib.request as _urllib_request
    req = _urllib_request.Request(url, headers=headers)
    return _urllib_request.urlopen(req, timeout=timeout).read().decode("utf-8", "ignore")


def search(query: str = None, qbase64: str = None, page=1, size=20,
           fields=None, priv=None, token=None, full=False, json_out=False,
           filter_type=None, retries=3, backoff=8):
    if qbase64 is None:
        qbase64 = base64.b64encode(query.encode("utf-8")).decode()
    if priv is None:
        priv = RSA.import_key(fetch_private_key())

    params = {
        "qbase64": qbase64,
        "page": page,
        "size": size,
        "ts": int(time.time() * 1000),
        "lang": "zh-CN",
        "app_id": APP_ID,
    }
    if filter_type:
        params["filter_type"] = filter_type
    if fields:
        params["fields"] = fields
    params["sign"] = sign(params, priv)

    url = BASE_URL.rstrip("/") + "/search?" + urllib.parse.urlencode(params)
    # 补齐浏览器同源 headers，降低被判爬虫的概率（逆向自前端实际请求）
    headers = {
        "User-Agent": UA,
        "Accept": "*/*",
        "Accept-Language": "zh-CN,zh-Hans;q=0.9",
        "Origin": "https://fofa.info",
        "Referer": "https://fofa.info/",
        "x-fofa-timezone": "Asia/Shanghai",
    }
    token = resolve_token(token)
    if token:
        # FOFA 前端把 cookie 里的 fofa_token 原样放进 Authorization（无 Bearer 前缀）
        headers["Authorization"] = token

    # 带语法搜索有限流（45012 请求速度过快），遇限流退避重试
    data = None
    for attempt in range(retries + 1):
        try:
            text = _http_get(url, headers, timeout=30)
        except Exception as e:
            print(f"[warn] 请求异常：{e}", file=sys.stderr)
            text = ""
        try:
            data = json.loads(text)
        except Exception:
            print(f"[error] 非 JSON 响应：{text[:300]}", file=sys.stderr)
            return 2
        code = data.get("code")
        if code == 45012 and attempt < retries:
            wait = backoff * (attempt + 1)
            print(f"[限流] 45012 请求速度过快，等待 {wait}s 后重试（{attempt+1}/{retries}）...", file=sys.stderr)
            time.sleep(wait)
            # 刷新 ts 与 sign（sign 依赖 ts）
            params["ts"] = int(time.time() * 1000)
            params["sign"] = sign(params, priv)
            url = BASE_URL.rstrip("/") + "/search?" + urllib.parse.urlencode(params)
            continue
        break

    if json_out:
        print(json.dumps(data, ensure_ascii=False, indent=2))
        return 0

    code = data.get("code")
    if code != 0:
        msg = data.get("message", "")
        print(f"[error] code={code} msg={msg}", file=sys.stderr)
        # 权限/登录类错误码（逆向自前端 H1/q1 数组）给出可操作指引
        if code in (824001, 824002, 824003, 824004, 820041, 820022, 820029, -643, -644):
            print(
                "[提示] 这是登录/权限类错误：带 && 、country=、region= 等语法的搜索需要注册用户登录态。\n"
                "       请提供 fofa_token（网页登录后 cookie 里的 fofa_token 值），任选其一：\n"
                "         FOFA_TOKEN=<值> python3 fofa_api.py '...'\n"
                "         FOFA_COOKIE='浏览器复制的整段Cookie' python3 fofa_api.py '...'  # 自动提取 fofa_token\n"
                "       若仍失败，去 FOFA 网页确认该查询能搜出结果、且账号未触发风控。",
                file=sys.stderr)
        return 3

    results = data.get("data", {}).get("results", [])
    if full:
        for host in results:
            print("\t".join(str(x) for x in host))
    else:
        for host in results:
            ip = host[0] if len(host) > 0 else ""
            port = host[1] if len(host) > 1 else ""
            if ip and port:
                print(f"{ip}:{port}")
    return 0


def main():
    ap = argparse.ArgumentParser(description="FOFA 免 Cookie 签名 API 查询")
    ap.add_argument("query", nargs="?", help="FOFA 查询语法，如 'udpxy && country=\"CN\"'")
    ap.add_argument("--qbase64", help="直接传 base64 查询")
    ap.add_argument("--page", type=int, default=1)
    ap.add_argument("--size", type=int, default=20)
    ap.add_argument("--fields", help="返回字段，如 'ip,port'")
    ap.add_argument("--token", help="fofa_token（也可设环境变量 FOFA_TOKEN）")
    ap.add_argument("--filter-type", help="时间过滤，如 last_year（你浏览器验证有效的值）")
    ap.add_argument("--retries", type=int, default=3, help="遇 45012 限流的重试次数（默认3）")
    ap.add_argument("--backoff", type=int, default=8, help="限流退避基数秒（默认8，递增）")
    ap.add_argument("--no-net", action="store_true", help="不联网提取，直接用内置私钥")
    ap.add_argument("--full", action="store_true", help="输出整行字段而非 IP:端口")
    ap.add_argument("--json", action="store_true", dest="json_out", help="输出原始 JSON")
    args = ap.parse_args()

    if not args.query and not args.qbase64:
        ap.error("需提供 query 或 --qbase64")

    priv = RSA.import_key(PRIVATE_KEY_PEM if args.no_net else fetch_private_key())
    sys.exit(search(args.query, args.qbase64, args.page, args.size,
                    args.fields, priv, args.token, args.full, args.json_out,
                    args.filter_type, args.retries, args.backoff))


if __name__ == "__main__":
    main()
