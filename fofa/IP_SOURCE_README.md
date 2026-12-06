# 候选 IP 数据源改造说明（2026-12）

## 背景

原 `addressupdate.sh` 的 `get_fofa_ips()` 靠 FOFA Cookie 爬网页拿候选 IP。当前遇到问题：

- FOFA Web 额度 `0/300`、API `0/0`，额度耗尽；网页改为"登录可看"，免登录失效
- 提供的 ZoomEye API key 实测返回 `401 API key not recognized`（失效）
- ZoomEye 匿名接口 `title:udpxy` 误命中严重、不返回端口、不支持省份过滤，质量不可用

结论：**外部引擎当前都不可靠，改为"本地存活池 + 低频补种"自治方案**。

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
- **补种**：默认 `auto`，每月 1 次用 FOFA Web 免费额度（300 次/月，37 城远用不完）
  - 补种失败不影响主流程，且不会写时间戳，下次运行继续重试
  - 月初额度恢复后会自动补种成功

## 运行模式（环境变量 `SOURCE_MODE`）

| 模式 | 说明 |
|---|---|
| `auto`（默认） | 本地池 + 每月 FOFA 补种；FOFA 失效自动回退 |
| `pool` | 纯本地池，完全不联网查引擎（最省心） |
| `fofa` | 强制 FOFA 补种 |
| `zoomeye` | ZoomEye 匿名补种（实测质量差，不推荐） |

其他可调：`FOFA_REFRESH_DAYS`（默认 30）、`POOL_MAX_IPS`（默认 80）、`IPOOL_DIR`。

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
