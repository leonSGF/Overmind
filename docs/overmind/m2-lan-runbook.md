# M2a 纯内网验证 Runbook

> 目标：不涉及域名、Cloudflare、蜂窝网络，只在同一 Wi-Fi/LAN 内验证 T3/Overmind 的多设备体验。
> 注意：本文不记录真实 pairing token；token 只在启动终端的输出里。

## 1. 本机（office-1）启动 LAN server

```powershell
cd G:\MessiahDocs\t3code
$env:PATH="G:\MessiahDocs\tools\node-v26.13.1-win-x64;$env:PATH"
node apps/server/src/bin.ts serve --lan --base-dir G:\MessiahDocs\overmind-lan-home --port 13773 --no-browser
```

启动后终端会打印：

```
Connection string: http://<LAN-IP>:13773
Token: <一次性 token>
Pairing URL: http://<LAN-IP>:13773/pair#token=<token>
App link: t3code://pair?pairingUrl=...
```

- `<LAN-IP>` 是本机在办公网的地址（例如 `10.x.x.x`）。
- `--base-dir` 指向仓库外，避免与真实 `~/.t3` 混用。
- `--lan` 会绑定 `0.0.0.0`，并自动放行本机 LAN 访问（Windows 防火墙首次可能弹窗，选“专用网络”允许）。

## 2. 手机配对（同一 Wi-Fi）

1. 手机连办公室 Wi-Fi（不要用蜂窝）。
2. 用 Chrome 打开 `Pairing URL`。
3. 如果安装了官方 T3 Android App，也可以打开 `App link` 直接跳转。
4. 配对成功后应进入 Web/App 界面，能看到环境 `GIH-D-30382`（或对应主机名）。

> 纯 HTTP 下 token 在局域网内是明文；只用于内网验证，验证完停掉 server 或撤销 session。

## 3. 建项目与线程

1. 新建项目，选择本机一个仓库目录（例如 `G:\MessiahDocs\MyKanban`）。
2. 新建线程，选 Claude Code 或 Codex（本机已安装）。
3. 发一条消息，确认流式输出、审批、diff、终端可用。
4. 手机锁屏/切后台 5 分钟，回来确认能继续。

## 4. 第二台办公机（GIH-D-27302 / 10.226.100.119）

已配置完成：

| 项       | 值                                             |
| -------- | ---------------------------------------------- |
| SSH 别名 | `overmind-2`（密钥 `~/.ssh/overmind_ed25519`） |
| 代码     | `D:\MessiahDocs\Overmind`                      |
| Node 26  | `D:\MessiahDocs\tools\node-v26.13.1-win-x64`   |
| 数据目录 | `D:\MessiahDocs\overmind-lan-home-2`           |
| 端口     | `9876`（防火墙规则 `Overmind 9876`）           |
| 环境 ID  | `320cfaa3-8251-4df2-91e2-e67fc1a6caa6`         |

启动（前台，SSH 会话内）：

```powershell
ssh overmind-2
cd /d D:\MessiahDocs\Overmind
D:\MessiahDocs\tools\node-v26.13.1-win-x64\node.exe apps\server\src\bin.ts serve --lan --base-dir D:\MessiahDocs\overmind-lan-home-2 --port 9876 --no-browser
```

生成配对链接：

```powershell
D:\MessiahDocs\tools\node-v26.13.1-win-x64\node.exe apps\server\src\bin.ts pair --base-dir D:\MessiahDocs\overmind-lan-home-2 --ttl 12h --label office-2
```

已知限制：

- server 已注册计划任务 `Overmind Server 9876`（登录时启动，wrapper `D:\MessiahDocs\start-overmind-2.ps1`）。
- 纯 HTTP，仅限内网；防火墙只应对可信 LAN 开放。
- 远端没有 iOS/移动端构建需求，Android/Web 直接连。

## 5. 验证清单（LAN）

- [ ] 手机能同时看到 office-1 / office-2
- [ ] 切换环境不丢失草稿
- [ ] 同一仓库在两台机器上的项目是否合并
- [ ] 任务列表是否跨环境可见
- [ ] 新建任务时自动/手动选机器
- [ ] 审批 / 提问 / 终端 / diff
- [ ] 断 Wi-Fi、锁屏 5 分钟后的重连
- [ ] 撤销一台设备后立即失效
- [ ] 两台电脑同时看同一线程

## 6. 停止与清理

- 停止计划任务：`Stop-ScheduledTask -TaskName 'Overmind Server 9876'`（或 `schtasks /End /TN "Overmind Server 9876"`）。
- 重置数据：删除 `G:\MessiahDocs\overmind-lan-home` 或 `D:\MessiahDocs\overmind-lan-home-2`（会清空环境 ID、项目、线程、凭据）。
- 手机端可在 Settings → Sharing & access 撤销 session。

## 7. 已知限制（内网阶段）

- 没有后台推送（T3 的推送依赖 T3 Connect）；手机端只能前台刷新。
- 跨站（家里 ↔ 办公室）不可用；需要 M2b 隧道。
- 默认 HTTP 仅用于内网；正式使用请走 HTTPS（见 `03-https-design.md`）。
- 本机防火墙若拦截，手机打不开页面；先确认同一 Wi-Fi、AP 隔离关闭、13773 入站允许。

## 8. HTTPS 临时验证（Cloudflare quick tunnel）

两台各跑一条 quick tunnel，手机/客户端用 HTTPS 地址，避免明文 token：

| 主机     | 本地服务          | quick tunnel                         |
| -------- | ----------------- | ------------------------------------ |
| office-1 | `127.0.0.1:13773` | `https://<random>.trycloudflare.com` |
| office-2 | `127.0.0.1:9876`  | `https://<random>.trycloudflare.com` |

启动方式：

```powershell
cloudflared.exe tunnel --url http://127.0.0.1:13773 --no-autoupdate
cloudflared.exe tunnel --url http://127.0.0.1:9876 --no-autoupdate
```

注意：

- quick tunnel 每次重启 URL 变化，只用于验证；长期用命名隧道（见 `03-https-design.md`）。
- 隧道进程目前跑在会话里；正式部署应注册成 Windows 服务/计划任务。
- TLS 在 Cloudflare 边缘终止；数据经 Cloudflare。若要求数据不出 LAN，用 DNS-01 + Caddy。
