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

## 4. 第二台办公机（office-2）

二选一：

**A. 官方 T3（最快，用于能力验证）**

1. 安装官方 T3 桌面 App。
2. Settings → Sharing & access → 打开 Network access。
3. 生成 pairing link，手机在同一 Wi-Fi 下配对。
4. 手机环境目录里应同时出现 office-1 与 office-2。

**B. 同一份源码（更接近最终形态，但重）**

1. 在 office-2 克隆 `leonSGF/Overmind`（或拷贝本仓库）。
2. 安装 Node 26.13.1 + `pnpm i`。
3. 用不同 `--base-dir`（如 `G:\MessiahDocs\overmind-lan-home-2`）和不同端口（如 `13774`）启动。
4. 手机配对第二台。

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

- 在启动终端 `Ctrl+C`，或结束对应 node 进程。
- 重置数据：删除 `G:\MessiahDocs\overmind-lan-home`（会清空环境 ID、项目、线程、凭据）。
- 手机端可在 Settings → Sharing & access 撤销 session。

## 7. 已知限制（内网阶段）

- 没有后台推送（T3 的推送依赖 T3 Connect）；手机端只能前台刷新。
- 跨站（家里 ↔ 办公室）不可用；需要 M2b 隧道。
- 纯 HTTP，不适合不可信网络。
- 本机防火墙若拦截，手机打不开页面；先确认同一 Wi-Fi、AP 隔离关闭、13773 入站允许。
