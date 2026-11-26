# ADR 001：跨设备连接方案（公司电脑禁 Tailscale）

- 状态：Proposed（待真机 spike 验证）
- 日期：2026-11-26
- 背景约束：
  - 3 台主机：2 台办公 Windows + 1 台家用 Windows。
  - 办公电脑可常驻后台服务，但**不能安装 Tailscale**；可使用网易 UU 远程。
  - 手机暂定 Android，**不装 VPN**。
  - 仅自己/小团队使用，不发布。

## 问题

Overmind 的客户端（手机/另一台电脑）必须能通过 HTTPS/WSS 到达每台主机的 Overmind server。办公电脑没有公网入口，也不能加入 tailnet，因此必须有一条**出站即可建立**的隧道，或者一个双方都能到达的会合点。

## 候选方案

| 方案 | 形态 | 手机是否需要 VPN | 稳定性 | 前置条件 | 风险 |
| --- | --- | --- | --- | --- | --- |
| A. Cloudflare Tunnel | 每台主机跑 `cloudflared`，出站连接到 Cloudflare，得到 `https://<name>.<domain>` | 否 | 高（命名隧道 + 自有域名） | Cloudflare 账号 + 一个域名；办公网允许出站 443/QUIC | 公司安全策略可能封禁 cloudflared；需要域名 |
| B. VPS + frp | 一台公网 VPS 跑 `frps`，各主机 `frpc` 出站注册子域名 | 否 | 高 | VPS + 域名；办公网允许出站到 VPS | 运维成本；公司可能封非白名单 |
| C. UU 远程端口映射 + 家用 Hub | 家用 Windows 跑 UU 主控端，把办公机端口映射到 `127.0.0.1:<port>`；家用 Overmind 作为 Hub 连接 | 否（但手机只能连 Hub） | 低–中 | UU 客户端保持连接/面板；仅 Windows 主控、仅 TCP | 不是常驻隧道；手机无法直连办公机；单点 Hub |
| D. fork T3 Connect relay | 部署 `infra/relay`（Cloudflare + Clerk + Postgres） | 否 | 高 | Cloudflare + Clerk + 域名；工作量 L | 对 3 台设备过重 |
| E. 仅 LAN | 各站点内直连 | 是（跨站不可用） | — | 无 | 不满足"任意设备" |

## 决策

**先做 A 的真机 spike；A 不通则做 B；C 只作为演示/应急，不作为产品方案；D 暂不启动。**

理由：

1. A 是唯一同时满足"出站即可、无需 VPN、稳定 HTTPS、WebSocket 可用、运维最小"的方案。
2. 公司禁 Tailscale 通常针对"网络层 VPN"，`cloudflared` 是应用层出站隧道，性质不同，值得先测。
3. UU 端口映射的限制（Windows 主控、仅 TCP、依赖活跃连接/面板）决定了它不能承载 7×24 的 Fleet。
4. relay fork 对 3 台设备不划算；如果 A/B 都失败再考虑。

## Spike（M2 之前完成，半天）

在**办公电脑**上：

1. 起一个本地 HTTP 服务（例如 `python -m http.server 8080`，或 Overmind server 的 HTTP 端口）。
2. 安装 `cloudflared`，运行 `cloudflared tunnel --url http://127.0.0.1:8080`（quick tunnel）。
3. 用手机**蜂窝网络**打开打印出来的 `https://*.trycloudflare.com`。
4. 再测 WebSocket（可用 Overmind 的 `/ws` 或一个 echo 服务）。

**通过标准**：手机蜂窝网络能打开页面并保持 WebSocket 30 分钟不断；办公电脑重启后能自动重连。

若 quick tunnel 通过，再决定是否买域名做命名隧道（稳定子域名、`cloudflared service install`）。

## 影响

- T3/Overmind 的认证仍由 server 自己负责（pairing + scoped session）；隧道只做传输，不引入新的身份层。
- 推送不经过隧道：每台主机直接调用 FCM（Android）发送，隧道只承载客户端 RPC。
- 如果 A 通过，D2 从"Tailscale"改为"Cloudflare Tunnel"；M5 中继工作取消。
- 如果 A/B 都失败，产品退化为"各站点 LAN + UU 远程桌面"，Fleet 只能在同一 LAN 内成立，需要重新评估目标。

## 待确认

- 是否有一个可用的域名/Cloudflare 账号？
- 办公网是否允许 `cloudflared` 常驻并出站 443？
- 手机"暂定不装"是指不装 VPN，还是暂不需要蜂窝访问？