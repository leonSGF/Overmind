# HTTPS 访问设计（去明文）

- 状态：已采用方案 B（DNS-01 + Caddy）部署，见 `05-local-https.md`；quick tunnel 已停
- 背景：T3 的 pairing token 在 URL fragment 里，HTTP 下局域网可被嗅探；需要 TLS。
- 约束：办公机不能装 Tailscale；手机不装 VPN；先 LAN，后蜂窝。

## 当前验证形态

两台各跑一条 Cloudflare **quick tunnel**：

| 主机     | quick tunnel 地址                    | 说明                        |
| -------- | ------------------------------------ | --------------------------- |
| office-1 | `https://<random>.trycloudflare.com` | 进程在 DSH 会话内，重启即变 |
| office-2 | `https://<random>.trycloudflare.com` | 同上                        |

特点：

- 手机/电脑走标准 HTTPS，**不需要装 VPN**。
- pairing token 在 TLS 内传输，不再明文。
- URL 每次重启变化，**只适合验证**；Cloudflare 不在数据面长期承诺（quick tunnel 无 uptime 保证）。
- TLS 在 Cloudflare 边缘终止，Cloudflare 可见内容；个人验证可接受。

## 方案对比

| 方案                                | 稳定性 | 数据路径      | 手机                       | 前置条件                   | 结论                     |
| ----------------------------------- | ------ | ------------- | -------------------------- | -------------------------- | ------------------------ |
| A. 命名 Cloudflare Tunnel           | 高     | 经 Cloudflare | 可用                       | 域名接入 Cloudflare + 账号 | **推荐（若接受云边缘）** |
| B. DNS-01 证书 + Caddy              | 高     | 纯 LAN        | 可用                       | 域名 DNS API；反向代理     | **推荐（数据必须本地）** |
| C. 本地 CA（mkcert/Caddy internal） | 中     | 纯 LAN        | 浏览器可用，App 可能不信任 | 手机安装 CA                | 不推荐                   |
| D. SSH 端口转发                     | 高     | 加密隧道      | 仅桌面                     | 客户端会 SSH               | 桌面临时方案             |

## A. 命名 Cloudflare Tunnel（推荐先做）

目标：

- `https://office1.example.com` → `127.0.0.1:13773`
- `https://office2.example.com` → `127.0.0.1:9876`

步骤：

1. 域名接入 Cloudflare（改 NS 或托管子域）。
2. `cloudflared tunnel login`（浏览器授权）。
3. `cloudflared tunnel create office1` / `office2`。
4. `cloudflared tunnel route dns office1 office1.example.com`。
5. 每台写 `config.yml`：
   ```yaml
   tunnel: <uuid>
   credentials-file: C:\Users\<user>\.cloudflared\<uuid>.json
   ingress:
     - hostname: office1.example.com
       service: http://127.0.0.1:13773
     - service: http_status:404
   ```
6. `cloudflared service install` 注册 Windows 服务（或计划任务）。
7. 客户端用两个 HTTPS 地址作为 environment。

优点：证书由 Cloudflare 管理、手机 App 信任、无需开入站端口、蜂窝也能用。
缺点：流量经 Cloudflare；需要域名在 Cloudflare。

## B. DNS-01 + Caddy（数据不出 LAN）

目标：`https://office2.lan.example.com` 解析到 `10.226.100.119`，证书由 Let's Encrypt DNS-01 签发。

- DNS A 记录指向内网 IP（只在内网可解析/可达）。
- Caddy/nginx 监听 443/9443，反代 `127.0.0.1:9876`。
- 证书用 DNS-01（Caddy 需 DNS provider 插件，或 acme.sh 签好给 Caddy）。
- 手机信任公共 CA，无需装根证书；数据不出 LAN。

缺点：需要域名 DNS API；办公室 DNS 可能不允许私有 IP 记录；配置比 A 多。

## 安全注意

- 无论 A/B，pairing token 仍是一次性凭据；用完即失效，TTL 尽量短。
- 不要在文档、脚本、聊天里长期保存 token；用 `t3 pair --ttl 5m` 按需生成。
- Cloudflare 方案建议开 Access 或设备审批，防止域名被扫描。
- 关闭 SSH 密码登录（已完成），只保留密钥。
- 服务器绑定 `127.0.0.1` 时，隧道是唯一入口；绑定 `0.0.0.0` 时仍暴露 LAN，需防火墙限制。

## 下一步

1. 确认域名 DNS 提供商 / 是否有 Cloudflare 账号。
2. 选 A 或 B，部署命名隧道/证书。
3. 把 quick tunnel 替换为稳定域名，客户端只保留 HTTPS environment。
4. 两台都注册为 Windows 服务/计划任务（server + tunnel）。
