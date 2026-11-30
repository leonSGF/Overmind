# Overmind 剩余工作清单（在 T3 原生多设备之后）

## 0. 结论

T3 已经原生支持：一个客户端连多台机器、Home 的 `All environments`、跨环境项目合并、草稿选机器、跨环境搜索。

所以 Overmind 剩下的是三件事：

1. **产品化**：品牌、隔离、发布、移动端 APK
2. **自主连接与推送**：不依赖 Tailscale / T3 Connect
3. **可选的 Fleet UX**：设备视角、统一收件箱、显式目标选择

**最小可用 Overmind（MVO）可以不做 Fleet 页面**，先用 T3 的 Home + All environments。

## 1. 必须做（不做不能日用，或不能叫 Overmind）

| #   | 工作                                                                                       | 为什么                                  | 估算          |
| --- | ------------------------------------------------------------------------------------------ | --------------------------------------- | ------------- |
| 1   | **运行隔离**：`~/.overmind`、更新源指向 `leonSGF/Overmind`、关闭/替换遥测、关闭 T3 Connect | 否则和已装 T3 抢数据、被 T3 更新覆盖    | 1–2 天        |
| 2   | **品牌**：Web/Desktop/Mobile/CLI 名称、图标、bundle ID、`overmind://` scheme、安装器       | 用户可见身份；T3 商标不能带走           | 3–5 天        |
| 3   | **稳定 HTTPS**：命名 Cloudflare Tunnel + 域名，或 DNS-01 + Caddy                           | quick tunnel URL 会变，且明文不可长期用 | 0.5–2 天      |
| 4   | **常驻**：office-1/office-2 的 server + 隧道注册计划任务/服务                              | 现在 office-2 已做，office-1 和隧道还没 | 0.5 天        |
| 5   | **Android APK**：Overmind 自己的 bundle ID、图标、签名                                     | 官方 T3 App 只是验证工具                | 1–2 天（EAS） |
| 6   | **推送**（如果要后台提醒）：FCM + 服务端发送                                               | 自建服务器没有 T3 Connect 推送          | 3–5 天        |
| 7   | **备份/升级/上游同步**：SQLite 备份、版本一致性、cherry-pick 流程                          | 长期可维护                              | 持续          |

## 2. 应该做（明显改善日常）

- **Devices 小面板**：在线、版本、CPU/内存、Provider 就绪、运行/待办计数。
- **显式目标设备选择**：新建任务第一步选机器，显示项目/Provider 可用性。
- **手机端品牌与通知**：图标、启动图、FCM、深链。
- **版本一致性提示**：三台 server 版本不一致时提示升级。

这些是在 T3 之上加“设备视角”，不改协议、不改编排。

## 3. 可选/后做

- **完整 Fleet 页面**：统一任务列表 + 收件箱 + 设备卡片。只有 5 项测试显示“All environments 不够用”时才做。
- **跨设备 handoff**：把运行中的任务迁到另一台；工作量大，v2。
- **Hub / 自建 relay**：手机只连一条、推送集中；3 台设备暂时不需要。
- **多用户/团队权限**：个人使用不需要。

## 4. 不该做

- 重写多环境连接、配对、路由、项目合并、Home 搜索。
- 重写编排内核 / Provider 适配器 / 事件溯源。
- 引入中心数据库。
- 为了“架构完整”而做 Hub。

## 5. 决策树

用 5 项测试（All environments、跨环境搜索、草稿选机器、待办提示、设备状态）判断：

- **A. T3 原生够用** → 做薄层：隔离 + 品牌 + 稳定 HTTPS + APK +（可选）推送 + 设备徽章。**1–2 周业余**。
- **B. 设备视角不够** → 薄层 + Fleet Phase 1（设备卡片 + 收件箱 + 目标选择）。**再加 1–2 周**。
- **C. 只需要多设备** → 直接用 T3，不维护 fork。合理，不丢人。

## 6. 当前状态

已完成：

- fork `leonSGF/Overmind`、upstream、Node 26、依赖、构建
- office-1 `13773`、office-2 `9876` 两台 server
- office-2 计划任务 `Overmind Server 9876`
- office-2 仅密钥 SSH（密码登录已关闭）
- 两条 Cloudflare quick tunnel（HTTPS，临时）
- 手机已能扫描两台环境
- Fleet / HTTPS 设计文档

未完成：

- office-1 server 还没有计划任务
- quick tunnel 还没换成命名隧道
- 品牌/隔离（M1a/M1b）未开始
- Overmind APK 未构建
- 推送未实现
- 5 项测试未记录结论

## 7. 接下来 7 天

1. 完成 5 项测试，记录到 `m2-validation.md`。
2. 选 A / B / C。
3. 若 A：
   - M1a 隔离（home/update/telemetry/connect）
   - M1b 品牌（web/desktop/mobile/CLI + 图标）
   - 稳定 HTTPS（命名隧道或 DNS-01）
   - 构建 Overmind APK
4. 若 B：在 A 之后加 Fleet Phase 1。
5. 若 C：停止 fork 维护，保留文档与两台环境作为 T3 使用。
