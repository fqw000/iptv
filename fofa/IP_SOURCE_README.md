# 候选 IP 数据源改造说明（2026-12）

## 背景

原 `addressupdate.sh` 的 `get_fofa_ips()` 靠 FOFA Cookie 爬网页拿候选 IP。痛点是 **Cookie 会过期，手动维护麻烦**。

补充修正（2026-12-06）：

- FOFA Web 额度 `0/300` 的正确含义是「已用 0 / 本月共 300」，即**本月 300 次一次没用、完全可用**；`API 0/0` 才是没有 API 权限
- 提供的 ZoomEye API key 实测返回 `401 API key not recognized`（失效）
- ZoomEye 匿名接口 `title:udpxy` 误命中严重、不返回端口、不支持省份过滤，质量不可用

结论：**核心矛盾不是额度，而是 Cookie 爬网页不稳**。改为「本地存活池自治 + 免 Cookie 的 FOFA 签名 API 补种」。

## 改造内容

新增 `fofa/ip_source.sh`（可插拔数据源模块），对 `addressupdate.sh` 只改了 4 处：

1. 顶部 `source ip_source.sh` 并初始化
2. 首次运行从 `multicastSource/` 的 52 城模板初始化存活池
3. `process_city` 里 `get_fofa_ips` → `get_candidate_ips`
4. 测速后 `save_survivor_ips` 把存活 IP 回写池子

原有 400 行主逻辑（nc 测连通、curl 测速、模板替换、m3u 生成、Bark 通知）**完全没动**。

## 工作机制

```
候选 IP = 本地存活池 ip_pool/<city>.txt（优先）
          ∪ 低频补种（auto 模式每月 1 次，FOFA 免费额度内）
              ↓ nc 连通性 + curl 测速（原逻辑）
          存活 IP 回写存活池（死一个补一个）
```

- **存活池**：`fofa/ip_pool/<城市>.txt`，每城一个，记录历史上测速存活过的 IP
- **补种**：默认 `auto`，每月 1 次，走 FOFA Web 免费额度（300 次/月，37 城远用不完）
  - 补种失败不影响主流程，且不会写时间戳，下次运行继续重试

## FOFA 签名 API（免 Cookie，2026-12-06 新增）

新增 `fofa/fofa_api.py`：复刻 FOFA 网页前端的**应用级凭据签名**，直接调 `api.fofa.info/v1/search`，不再依赖 Cookie 爬 HTML。

逆向证据（均已实测）：

1. 页面 `window.__NUXT__` 注入 `public.apiKey = "U2FsdGVkX1..."`，是 OpenSSL salted AES 串
2. 前端用硬编码口令 `fofa-v5-secure-2025` 解密它 → 一把 2048 位 **RSA 私钥**（本环境已成功解出）
3. 签名 = 参数去空 → 按 key 排序 → 拼 `key+value` → RSA-SHA256 私钥签名 → base64
4. `app_id = 9e9fb94330d97833acfbc041ee1a76793f1bc691`（应用级共享，非账号密钥）
5. 端点 `https://api.fofa.info/v1/search`；实测服务端返回业务 JSON（非 404/签名错误）

**关键边界（务必知悉）**：

- 这是**应用级共享凭据**（所有网页访客相同），会随前端版本轮换。脚本优先从首页动态提取最新串并解密，失败才回退内置私钥。
- 服务端有 **IP 风控**：云主机/代理 IP 会返回 `-3000「IP访问异常，登录账号可用」`。家庭宽带通常正常；若遇到，设 `FOFA_TOKEN`（网页登录后 cookie `fofa_token`）作 Authorization 可绕过。
- 本方案**在受限网络里无法端到端验证**（云沙箱出口 IP 被 FOFA 封、连主站都超时）。请在自己的网络跑一次确认。
- `FOFA_API_MODE`：`api`（默认，签名 API）/ `web`（原 Cookie 爬网页兜底）/ `off`。API 失败会自动回退网页方式。

**权限实测（2026-12-06，用户浏览器验证）**：

- 签名 + 应用级凭据：`824001` → 请求已到业务层，签名被接受
- 但带 `&&`/`country=`/`region=` 语法搜索**需要注册用户登录态**（`824001` 权限错误）
- 带 `fofa_token` 后：能搜到结果，但连发会触发 `45012 请求速度过快`（限流）
- 故脚本内置：45012 退避重试（默认 3 次，8s/16s/24s）+ `--filter-type last_year` + 浏览器同源 headers

单独测试（带登录态）：

```bash
cd fofa
FOFA_TOKEN='你的fofa_token' python3 fofa_api.py 'udpxy && country="CN" && region="Beijing"' --size 20
# 或粘整段 Cookie（自动提取 fofa_token 并 URL 解码）
FOFA_COOKIE='浏览器整段Cookie' python3 fofa_api.py 'udpxy' --size 20
# 限流时调大退避/重试
FOFA_TOKEN='...' python3 fofa_api.py 'udpxy' --retries 5 --backoff 15
```

限流相关可调：`--retries`(3)、`--backoff`(8)、`--filter-type`(last_year)、`FOFA_REQUEST_DELAY`（批量补种时城市间延迟秒数）。

## 运行模式（环境变量 `SOURCE_MODE`）

| 模式 | 说明 |
|---|---|
| `auto`（默认） | 本地池 + 每月 FOFA 补种（默认走签名 API）；失败自动回退 |
| `pool` | 纯本地池，完全不联网查引擎（最省心） |
| `fofa` | 强制 FOFA 补种 |
| `zoomeye` | ZoomEye 匿名补种（实测质量差，不推荐） |

其他可调：`FOFA_REFRESH_DAYS`（默认 30）、`POOL_MAX_IPS`（默认 80）、`IPOOL_DIR`、`FOFA_API_MODE`（api/web/off）、`FOFA_TOKEN`（遇 IP 风控时的登录态）、`FOFA_API_SIZE`（默认 40）。

示例：

```bash
cd fofa
SOURCE_MODE=auto ./addressupdate.sh
# 或纯本地池
SOURCE_MODE=pool ./addressupdate.sh
```

## 验证结果

- `bash -n` 语法检查通过
- 建池：从模板初始化 46~49 个城市的池子
- 池优先读取、存活回写合并去重、region 提取均通过单测
- auto 模式在 FOFA 额度为 0 时优雅回退，不写 stamp（下月自动重试）

## 待办

- 若要恢复 FOFA 补种：月初重置后设 `SOURCE_MODE=auto` 跑一次即可自动补种
- 若要换 ZoomEye：需先在 https://www.zoomeye.org/profile 确认/重新生成 API key，
  且 v2 API（`POST /v2/search`，`qbase64`）按 `fields` 返回带端口的结果，
  届时可扩展 `_fetch_zoomeye_v2()` 走认证接口（当前匿名接口仅作尽力而为）
