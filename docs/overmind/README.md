# Overmind 文档索引

- [目标与路线图](./00-goals-and-roadmap.md)
- [ADR 001：跨设备连接方案](./adr/001-connectivity.md)
- [M2 验证记录（模板）](./m2-validation.md)\n- [M2a 纯内网 Runbook](./m2-lan-runbook.md)
- [Fleet 视图设计](./02-fleet-design.md)
- [HTTPS 访问设计](./03-https-design.md)
- [剩余工作清单](./04-remaining-scope.md)
- [本地 HTTPS 部署（ydsgf.top）](./05-local-https.md)

## 当前状态

| 阶段               | 状态   | 说明                                                                                                              |
| ------------------ | ------ | ----------------------------------------------------------------------------------------------------------------- |
| M0 仓库与基线      | 完成   | fork/upstream、Node 26.13.1、`pnpm i`、dev server 基线均通过                                                      |
| M1 隔离 + 品牌     | 未开始 | 图标资产已生成，尚未接入构建                                                                                      |
| M2 内网验证 + 隧道 | 进行中 | 两台已用 `office1/office2.ydsgf.top` + Caddy + DNS-01 证书；T3 仅 loopback；Cloudflare 已停；等待客户端双环境验证 |
| M3 Fleet 视图      | 未开始 | 依赖 M2 结论                                                                                                      |

## 约束（已确认）

- 个人/小团队自用，不发布。
- 3 台 Windows：2 台办公 + 1 台家用（家用可 7×24）。
- Android 手机；不装 VPN，但需要蜂窝访问。
- 办公电脑不能装 Tailscale；可用 UU 远程。
- 有域名；先内网验证，再考虑 Cloudflare Tunnel。
- 品牌先用给定图标，不做商标检索。

## 关键原则

1. 不重写 T3 的编排内核；复用多环境连接、编排、Provider、工作流。
2. 先验证、后开发：M2 的能力清单决定 M3/M4 的范围。
3. 首次上真机前，先完成 §7 的 7 项隔离（数据目录、更新源、遥测、包名、深链、CLI、商标归属）。
