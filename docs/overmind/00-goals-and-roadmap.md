# Overmind：目标与路线图

> 代码基线：`fc1f1bafde`（fork 当前 main；架构分析基于 `852d86ee`）
> Overmind 仓库：`leonSGF/Overmind`（GitHub fork，保留上游历史）
> 本地路径：`G:\MessiahDocs\t3code`（`origin` = Overmind，`upstream` = t3code）
> 状态：目标拆解，尚未开始改业务代码
> 假定：**个人/小团队自用优先**；3 台主机（2 台办公 Windows + 1 台家用 Windows）+ **Android 手机**；办公电脑**禁用 Tailscale**、可用 UU 远程；手机**不装 VPN**；品牌先用给定图标，不做商标检索

---

## 0. 结论先行

1. **T3 已经完成了跨设备能力的 60–70%**：多环境连接、跨环境项目聚合、新任务自动选机器、负载均衡、手机端、后台服务、跨机链接（beta）、审批与推送（依赖 T3 Connect）。
2. 所以 Overmind 不需要重写"同步层"。真正的增量是：**品牌自主、连接自主（不依赖 T3 的云）、设备视角的 Fleet UX、自有推送、自有发布体系**。
3. 最大的风险不是功能，而是**"像 T3 一样跑起来"**：数据目录、更新源、遥测、深链、包名只要有一个没改，就可能与已安装的 T3 抢数据库、被 T3 的更新覆盖，或把数据发到 T3 的端点。
4. 建议顺序：**先做隔离（数据/更新/遥测）→ 再做品牌 → 用 3 台真机验证现有能力 → 再做 Fleet 视图与推送 → 最后才做隧道固化**。

预计投入（1 人，熟悉 TS/React/Effect）：

| 阶段  | 内容                         | 全职     | 业余     |
| ----- | ---------------------------- | -------- | -------- |
| M0–M1 | 仓库 + 隔离 + 品牌 MVP       | 1–1.5 周 | 2–3 周   |
| M2    | 内网验证 + 隧道 spike        | 3–4 天   | 1–1.5 周 |
| M3    | Fleet 视图 + 统一收件箱      | 1.5–2 周 | 3–4 周   |
| M4    | 显式选设备发起 + 推送        | 1–1.5 周 | 2–3 周   |
| M5+   | 连接固化/跨设备 handoff/发布 | 按需     | 按需     |

> 不熟悉 Effect 的话，读代码和改服务层的成本 ×1.5–2。

---

## 1. 目标

### 1.1 一句话

**Overmind 是一个跨设备的个人 Agent 控制平面：每台电脑跑一个执行环境，任何一端都能看到所有设备上的任务、接管交互，并在指定设备上发起执行。**

### 1.2 核心场景

**场景 A：早上在家，接管办公室**

- 手机打开 Overmind，看到 `office-1` 正在跑、`office-2` 等待审批、`home` 空闲。
- 点开 `office-2` 的审批卡片，批准。
- 在 `home` 上发起一个新任务，指定仓库与模型。

**场景 B：办公室，统一视图**

- 桌面 App 显示同一份 Fleet：三台设备的在线状态、版本、当前负载、待处理事项。
- 点开任一任务直接交互；切换设备不需要重新配对。

**场景 C：离线与恢复**

- 家里电脑关机：列表仍显示缓存任务，但标灰"离线"；不能向它发命令。
- 回家开机后自动重连，补齐增量，不丢草稿与未读。

### 1.3 验收标准

- **S1**：手机上能同时看到 3 台设备，状态（在线/离线/版本/负载）准确。
- **S2**：一台设备上的所有线程都能在统一列表中看到，并能按设备/项目/状态筛选。
- **S3**：待审批、待回答、失败、完成四类事项进入统一收件箱，点开即达对应线程。
- **S4**：新建任务时可显式选择目标设备；目标设备缺项目/缺 Provider 时给出可操作的原因。
- **S5**：手机锁屏时收到审批/完成推送，点击深链打开正确线程。
- **S6**：撤销一台设备后，其会话与推送立即失效。
- **S7**：安装包、窗口标题、通知、图标、深链全部为 Overmind；仓库保留 MIT LICENSE 与上游归属声明。

### 1.4 非目标（v1）

- 不做多租户 SaaS、团队权限、计费。
- 不做"运行中的进程跨机迁移"；跨设备 handoff 放到 v2（见 §5-M6）。
- 不重写 T3 的编排内核、Provider 适配器、工作流引擎。
- 不追求 App Store / Google Play 上架；先 TestFlight / APK / 桌面自签名。
- 不依赖 Tailscale；v1 用**出站隧道**（Cloudflare Tunnel 优先），手机不装 VPN。详见 §4-D2 与 `adr/001-connectivity.md`。

---

## 2. 现状盘点：T3 已经给了什么

| 能力            | 现状与证据                                                                                                                                                  | 对 Overmind 的含义                                               |
| --------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------- |
| 多环境连接      | `packages/client-runtime/src/connection/registry.ts`、`catalog.ts`；路由支持直连 / LAN / Tailscale / SSH / Relay                                            | 客户端已能同时连多台机器，不用新造连接层；Tailscale 仅家用机可用 |
| 跨环境项目聚合  | `apps/web/src/sidebarProjectGrouping.ts` 的 `EnvironmentPresence`、`projectGroupsSpanEnvironments`；`packages/client-runtime/src/state/project-grouping.ts` | 侧边栏已能按"同一仓库"合并多台机器的项目                         |
| 跨环境任务列表  | 移动端 `apps/mobile/src/features/home/homeThreadList.ts` 从各环境 shell 构建项目组，可按环境过滤                                                            | "看到所有设备任务"已有基础，差的是设备视角与收件箱               |
| 新任务选机器    | `apps/web/src/components/chat/useDraftEnvironmentRouting.ts`：自动负载均衡或手动切换，切机时可自动开 scratch 项目                                           | "发起执行到指定设备"已有内核，差的是显式、可见的 UI              |
| 负载均衡        | `packages/client-runtime/src/load-balancing.ts`；按 CPU/内存/权重/新鲜度打分；设置里可设 Prefer/Normal/Less often/Manual                                    | 可直接复用，Fleet 视图只需展示与覆盖                             |
| 多机管理 UI     | `EnvironmentsMap.tsx`（2,243 行）、`AddEnvironmentDialog.tsx`、`SavedEnvironmentRows.tsx`、`EnvironmentRoutesList.tsx`                                      | 设备管理已有，但偏"连接配置"，不是"运行态势"                     |
| 手机端          | Expo 58 / RN 0.88；`features/home`、`features/threads`、`features/devices`                                                                                  | 可直接改造成 Fleet 首页                                          |
| 推送/实时活动   | `docs/user/mobile-notifications.md`：iOS Live Activity、Android Live Update、Widget                                                                         | 能力已有，但**依赖 T3 Connect**；fork 必须自建发送端             |
| 后台服务/自更新 | `serviceLauncher.ts` + systemd/launchd/Task Scheduler；`docs/user/background-service.md`                                                                    | 主机侧"常驻"已解决                                               |
| 跨机链接/委派   | `docs/user/remote-access.md#link-another-environment`（beta）；`PeerLinks`、`PeerThreadRelay`                                                               | 可作为 v2 跨设备 handoff 的基础                                  |
| 安全模型        | pairing + scoped session + DPoP + 每 RPC scope + guest/MCP 独立 audience                                                                                    | 设备撤销、最小权限已有；推送 token 需要纳入同一套撤销            |
| 可移植上下文    | `docs/user/portable-handoffs.md`、`ContextHandoffService`                                                                                                   | 跨 Provider/跨线程交接已有，可扩展为跨设备                       |

**结论**：Overmind 的核心工作不是"从零做多设备"，而是"把已有能力产品化、品牌化，并补上设备视角与自主连接"。

---

## 3. 差距清单

| #   | 能力           | 现状                                                                          | Overmind 需要                                                    | 规模              | 优先级 |
| --- | -------------- | ----------------------------------------------------------------------------- | ---------------------------------------------------------------- | ----------------- | ------ |
| G1  | 品牌           | 全部是 T3 Code / `com.t3tools.t3code` / `t3code://`                           | Overmind 名称、图标、包名、深链、CLI、安装器、官网文案           | L                 | P0     |
| G2  | 运行隔离       | 默认数据目录 `~/.t3`（`os-jank.ts:279`）；更新源指向 T3 releases；遥测指向 T3 | 独立 home、独立更新源、独立遥测/关闭遥测                         | S（但必须最先做） | P0     |
| G3  | 连接自主       | T3 Connect 是 T3 的托管服务（免费 3 台，付费 10/100）                         | 每台主机一条出站隧道（Cloudflare Tunnel / frp），手机不装 VPN    | M                 | P0     |
| G4  | 设备态势       | Environments 是"连接配置"视角                                                 | Fleet 首页：在线、版本、CPU/内存、Provider 就绪、运行/待处理计数 | M                 | P1     |
| G5  | 统一收件箱     | 线程列表按项目分组；审批分散在会话内                                          | 跨设备"待我处理"聚合：审批、提问、失败、完成、提及               | M                 | P1     |
| G6  | 显式选设备     | 草稿可自动/手动选机器，但入口隐蔽                                             | 新建任务第一步"在哪台设备跑"，含项目/Provider 可用性矩阵         | S–M               | P1     |
| G7  | 自有推送       | 依赖 T3 Connect 的 agent activity                                             | 每环境注册 push token，服务端直接发 Expo Push，深链回线程        | M                 | P1     |
| G8  | 跨设备搜索     | 每环境 `searchThread`                                                         | Fleet 级 fan-out 搜索（有界、可取消、按设备分组）                | S                 | P2     |
| G9  | 跨设备 handoff | 链接环境只读 + 可移植上下文                                                   | "移到另一台设备"：导出上下文/checkpoint → 目标设备新建 → 归档源  | L                 | P3     |
| G10 | 发布体系       | T3 的 GitHub releases / npm `t3` / EAS                                        | 自有 desktop 产物、CLI 包、mobile 内部分发、更新通道             | M                 | P1     |
| G11 | 上游同步       | 无                                                                            | 只 cherry-pick 安全/关键修复；品牌与 Fleet 代码模块化以降低冲突  | S（持续）         | P2     |
| G12 | 合规           | MIT + T3 商标政策                                                             | 保留 LICENSE/NOTICE；移除 T3 商标；声明非官方                    | S                 | P0     |

---

## 4. 关键决策（ADR 草案）

> 每个里程碑启动前把对应决策写成 `docs/overmind/adr/NNN-*.md`，这里先给推荐值。

### D1. Fork 模型：长期分叉，不持续 merge

- **决策**：`origin` = `leonSGF/Overmind`，`upstream` = `pingdotgg/t3code`；`main` 作为产品分支。上游只按需 `fetch` + `cherry-pick` 安全/关键修复，不做定期整树 merge。
- **理由**：品牌替换会碰上千处字符串，整树 merge 必然冲突；T3 迭代极快（单日仍有合入），追平不现实。
- **代价**：会落后于上游；需要每月一次"上游变更扫描"（release notes + 安全公告）。
- **替代**：薄品牌层 + 尽量少改上游文件（见 D6），可降低未来 merge 成本。

### D2. 连接：出站隧道优先，不再假设 Tailscale

- **决策**：分两步。**P0 先在内网验证**（办公室 2 台 + 手机同 Wi-Fi，直连配对，不装隧道）；**P1 再做 Cloudflare Tunnel**（命名隧道 + 自有域名）让手机蜂窝可用；备选 VPS + frp；UU 端口映射只作演示/应急。家用机 7×24，可做 Hub 备选。**当前只做 P0，P1 暂缓。**
- **理由**：办公电脑禁 Tailscale；UU 端口映射受限于 Windows 主控、仅 TCP、依赖活跃连接/面板，不能承载 7×24。Cloudflare Tunnel 出站即可、无需公网入站、原生支持 WebSocket。
- **代价**：需要一个域名与 Cloudflare 账号；办公网可能封 `cloudflared`；必须先在办公机做真机 spike。
- **触发条件**：M2b 先测 A；A 不通再上 B；C 不进入产品路径。
- **明确不做**：继续使用 T3 的托管 T3 Connect；不把 UU 远程桌面当作数据面。

### D3. 推送：每环境直发 Expo Push，不依赖 relay

- **决策**：手机把 Expo push token 注册到每台已配对主机；主机在 run 完成/失败/待审批时直接调用 Expo Push API；深链 `overmind://thread/<env>/<thread>`。
- **理由**：T3 的推送依赖 relay 是因为它要跨环境聚合；我们有 3 台固定主机，完全可以各自发送。省掉一整套云服务。
- **代价**：token 要注册到 3 个环境；环境撤销时要同步失效；v1 只做 Android，需要 FCM + `google-services.json`。
- **替代**：以后有 relay 时，改为 relay 统一发送（手机只注册一次）。

### D4. Fleet 聚合：客户端侧，先不做 Hub

- **决策**：复用现有"一个客户端连多环境"的能力，在 `client-runtime` 新增 `fleet` 状态，合并各环境的 shell/attention；不引入中心服务器。
- **理由**：T3 客户端已经持有 N 条连接与各自投影；Hub 会引入单点、额外认证和隐私问题。
- **代价**：手机维持 3 条 WS（现有 App 已支持多环境，需实测耗电/内存）；离线设备各自缓存。
- **演进**：若连接数/耗电不可接受，再做"Hub 环境"（peer link 聚合），Fleet contract 不变。

### D5. 身份：先 pairing，不上云账号

- **决策**：v1 沿用每环境 pairing + scoped session；Fleet 只是"本机保存的多环境目录"。不引入 Clerk/自有账号体系。
- **理由**：3 台设备、个人使用，pairing 足够；云账号只在需要 relay/多用户/跨设备 SSO 时才有价值。
- **代价**：换手机要重新配对 3 次；设备撤销要逐环境操作（可在 Fleet UI 里批量做）。

### D6. 品牌深度：用户可见 + ID + CLI；内部包名先不动

- **决策**：
  - 必改：应用名、图标、窗口标题、通知、安装器、`productName`、`appId`/bundle ID、深链 scheme、CLI 二进制、默认数据目录、更新源、遥测端点、文档/README。
  - 暂不改：`@t3tools/*` 包作用域、内部类型名、`T3CODE_*` 环境变量（增加 `OVERMIND_*` 别名）、`refs/t3/*` Git ref 前缀。
- **理由**：33 个包、上千处 import 的全量重命名对用户零价值，却会制造巨大 diff 与上游冲突。
- **代价**：代码里仍有 "t3" 字样；对 fork 可接受，但发布前要做一次"用户可见字符串"扫描。

### D7. 移动端：Android 优先，自有 Expo 项目

- **决策**：v1 只做 Android；新建 Overmind 的 Expo 项目与 bundle ID（如 `com.overmind.app`），先 APK/内部分发；推送用 FCM。
- **理由**：当前只需要 Android；跳过 iOS 可省掉 Apple Developer、APNs、TestFlight 与审核。
- **代价**：iOS 以后要补；Android 需要 FCM 项目与 `google-services.json`。

### D8. 上游贡献：Fleet 功能放独立模块

- **决策**：新功能放 `packages/fleet-*`、`apps/*/src/fleet/`，尽量不改 `Orchestrator`/`EventSink`/`contracts` 的核心文件；必须改契约时新增文件而非改旧文件。
- **理由**：降低未来 cherry-pick 的冲突面；也便于把通用能力反哺上游。
- **代价**：少量重复代码/适配层。

---

## 5. 里程碑

### M0 — 仓库与基线（0.5–1 天）

**目标**：能在本机完整跑起来，并确认 fork 关系。

- [x] 创建 fork `leonSGF/Overmind`
- [x] `origin` 指向 fork，`upstream` 指向 t3code
- [x] `git fetch --unshallow` 完成，`main` 跟踪 `origin/main`
- [x] Node 26.13.1 便携版（`G:\MessiahDocs\tools\node-v26.13.1-win-x64`）+ pnpm 12.14；`pnpm i` 通过
- [x] `pnpm exec vp run dev` 基线通过（server 13773 / web 5733）；尚未跑通真实 provider 线程
- [ ] 记录 Windows 构建坑（node-pty 预编译通过；resource monitor 因无 Rust 跳过）
- [ ] dev home 移到仓库外（`.dev-home` 在仓库内会禁用"无项目线程"）

**验收**：本机能启动 server + web + desktop（至少 web），能创建一个线程并收到流式输出。

**风险**：Windows 原生依赖；仓库 1 GB+、构建慢。必要时用 WSL2 作为开发环境。

### M1 — 隔离 + 品牌 MVP（3–5 天）

**目标**：Overmind 能与 T3 共存，且不会被 T3 的更新/遥测/数据目录污染。

**M1a 隔离（先做，1–2 天）**

- 默认 home：`~/.t3` → `~/.overmind`（保留 `OVERMIND_HOME` / `T3CODE_HOME` 覆盖；不做自动导入，避免两套 DB 混淆）。
- 更新源：desktop 的 GitHub feed / `RELEASES_URL` / server self-update 全部指向 `leonSGF/Overmind`；关掉 nightly 通道或改名为 `overmind-nightly`。
- 遥测：关闭或指向自有端点；确认匿名 ID、analytics key 不落到 T3。
- T3 Connect / Clerk / relay 配置：默认关闭，UI 隐藏或标注"未配置"。
- 端口/单实例锁：确认与已安装 T3 不冲突（数据目录不同后通常自然隔离）。

**M1b 品牌（2–3 天）**

- 品牌配置集中到一处（扩展 `scripts/lib/brand-assets.ts`，新增 `packages/shared/src/brand.ts`）：产品名、短名、域名、支持邮箱、颜色、图标路径。
- 图标源与生成脚本已就绪：`assets/overmind/`（1024/512/192/180/32/16、透明前景、单色、通知图标、ICO）、`scripts/overmind/generate-icons.ps1`。
- Web：`index.html`、manifest、favicon、登录/欢迎页、关于页。
- Desktop：`productName`、`appId`（`build-desktop-artifact.ts` 的 `DESKTOP_APP_ID`）、安装器名、托盘/菜单、深链 scheme。
- Mobile：`app.config.ts` 的 name/slug/scheme/bundle ID/图标/启动图/通知图标。
- CLI：`overmind` 二进制 + `t3` 兼容别名；install.sh/ps1；帮助文案。
- i18n：至少 en/zh 全量替换；其余语言先替换产品名（`vp run i18n:generate` / `i18n:check`）。
- 文档：README、LICENSE 保留、新增 NOTICE/上游归属、"非官方 fork"声明。

**验收**：

- 同机可同时安装 T3 与 Overmind，数据目录、端口、更新互不影响。
- 安装包/标题/通知/图标/深链全部为 Overmind；UI 中无 "T3 Code"。
- `overmind --version` 可用；`t3` 不再被误用。

### M2 — 内网验证 + 隧道 spike（3–4 天）

**目标**：先在不依赖任何隧道的情况下验证 T3 现有能力，再证明"手机不装 VPN 能到达办公电脑"。

**M2a 内网验证（先做，0.5–1 天）**

- 办公室：2 台办公机装 server（后台服务），手机连办公室 Wi-Fi，配对两台。
- 家里：家用机装 server，手机连家里 Wi-Fi，配对。
- 逐项验证（同一 LAN 内）：
  - [ ] 手机能同时连 2 台办公机并切换
  - [ ] 跨环境项目是否合并、线程是否都能看到
  - [ ] 草稿自动选机器 / 手动切机器
  - [ ] 审批、提问、终端、diff
  - [ ] 睡眠/断网/换 Wi-Fi 后的重连
  - [ ] 设备撤销、session 过期
- 产出：`docs/overmind/m2-validation.md` 的 LAN 部分。

**M2b Cloudflare Tunnel spike（暂缓；M2a 通过后再做，1 天）**

- 先在家用机（有域名）：`cloudflared tunnel create` → DNS route → `cloudflared tunnel run`；手机**蜂窝**打开。
- 办公机：先 `cloudflared tunnel --url http://127.0.0.1:<port>`（quick tunnel，不改 DNS）；若被拦截，记录错误。
- [ ] HTTP + WebSocket 30 分钟不断
- [ ] 主机重启后隧道能自启（命名隧道）
- [ ] T3 pairing / scoped session 在隧道域名下正常
- 失败 → 试 VPS + frp；再失败 → 家用 Hub + UU 端口映射（仅应急）。

**M2c 跨站三机验证**

- 三台主机同时在线（办公走隧道，家用走 LAN/隧道），手机蜂窝查看三台。
- 复跑 M2a 的清单，补跨站场景：离线设备灰显、跨站审批、跨站发起。
- 产出：`docs/overmind/m2-validation.md` 最终版（截图 + 结论 + 差距）。

**验收**：LAN 能力清单明确；隧道 spike 通过（或明确被拦截）；知道哪些不用做、哪些必须做。

**注意**：验证用官方 App 时不要与 Overmind 混用同一数据目录；验证完卸载/停用。

### M3 — Fleet 视图 + 统一收件箱（1.5–2 周）

**目标**：手机/任意电脑一打开就看到"所有设备 + 所有任务 + 待我处理"。

- 数据层（`packages/client-runtime/src/state/fleet.ts`，新）：
  - `FleetDevice`：environmentId、名称、在线、版本、最后见到、CPU/内存、provider 就绪、运行中/待处理计数。
  - `FleetThread`：environmentId + threadId + 项目 + 标题 + 状态 + 更新时间 + 未读/待审批。
  - 合并各环境 `environmentShell` / `threadFamilies`；离线保留缓存；按 `updatedAt` 排序。
  - 注意：**不要**把不同环境的 threadId 当全局唯一；统一 key = `environmentId:threadId`。
- Web：新增 `/fleet` 路由与侧边栏入口；设备卡片 + 收件箱 + 合并列表；筛选（设备/项目/状态）。
- Mobile：Home 顶部设备切换条 + "All devices" 聚合列表；下拉刷新；离线灰显。
- 收件箱来源：pending runtime requests（审批/提问）、失败的 run、刚完成未读、被提及。
- 性能：列表虚拟化；只订阅可见环境的 detail；N=3 时不做花哨的增量协议。

**验收**：S1/S2/S3；手机冷启动 2 秒内出现缓存列表；离线设备不阻塞其他设备。

### M4 — 显式选设备发起 + 推送（1–1.5 周）

**M4a 发起（3–4 天）**

- 新建任务第一步：设备选择器（自动 / 上次使用 / 显式），展示"项目是否存在、Provider 是否就绪、是否在线"。
- 复用 `useDraftEnvironmentRouting` 的手动切换与 `projectClone`/scratch 能力；缺项目时给"在目标设备克隆"或"换设备"。
- 记住每个项目的默认设备；Fleet 里可设"Prefer/Normal/Manual"（复用现有权重）。

**M4b 推送（4–6 天）**

- 契约：`packages/contracts/src/push.ts`（注册、撤销、事件类型）。
- 服务端：`apps/server/src/notifications/PushService.ts`，存 token（绑定 session/device），在 run 完成/失败/待审批时发送；重试、去重、静音。
- 移动端：`expo-notifications` 获取 token → 配对后逐环境注册；点击深链；前台抑制；每设备静音。
- 安全：session 撤销 → token 失效；token 不写日志；Expo push 失败不阻塞 run。

**验收**：S4/S5/S6；锁屏推送 5 秒内到达；点开进对线程。

### M5 — 连接固化（0.5–1 周，替代原"中继"）

**触发条件**：M2b 的 quick tunnel 通过，需要稳定子域名/开机自启。

- 命名隧道（Cloudflare）或 frp 服务化；每台主机一个稳定 hostname。
- 隧道只暴露 Overmind 端口；保留 pairing + scoped session；不引入 Clerk。
- 手机端把 3 个 hostname 作为环境目录；断线重连、路由优先级。
- 验收：主机重启后自动上线；手机蜂窝无 VPN 可用；没有公网入站端口。

### M6 — 跨设备 handoff（v2，2–4 周）

**目标**：把"在 A 上跑到一半的任务"迁到 B，而不是重新开始。

- 首选"可移植上下文"：导出 transcript 摘要 + 当前 diff/checkpoint + 计划 → 目标设备新建线程 → 归档源线程。
- 不做"运行中进程迁移"；迁移前必须等 run settle，或显式中断。
- 复用 `ContextHandoffService`、`CheckpointService`、`ThreadForkService`；跨环境需要新的导出/导入端点。
- 验收：源线程可追溯；目标线程能继续工作；checkpoint/diff 一致。

### M7 — 发布与运维（持续）

- Desktop：Windows NSIS、macOS dmg（签名/公证可选）、Linux AppImage/deb。
- CLI：npm 包（先查 `overmind` 名称是否可用；否则 `@overmind/cli`）+ install 脚本。
- Mobile：EAS 项目、TestFlight/APK、推送证书。
- 更新：自有 GitHub releases + `app-update.yml`；server self-update 通道 `overmind-latest`/`overmind-nightly`。
- 备份：SQLite 快照、附件目录、迁移前快照；三台机器的恢复演练。
- 监控：本地日志 + 可选 OTLP；不做强制遥测。

---

## 6. 模块级拆解（文件地图）

| 工作流             | 主要文件                                                                                              | 说明                                           |
| ------------------ | ----------------------------------------------------------------------------------------------------- | ---------------------------------------------- |
| 品牌配置           | `scripts/lib/brand-assets.ts`、新增 `packages/shared/src/brand.ts`                                    | 名称/图标/颜色/URL 单一来源                    |
| Web 品牌           | `apps/web/index.html`、`public/manifest*`、`src/i18n/translations/*`                                  | 标题、图标、文案                               |
| Desktop 品牌       | `scripts/build-desktop-artifact.ts`（`DESKTOP_APP_ID`）、`apps/desktop/src/app/*`、`updates/*`        | appId、安装器、更新源、深链                    |
| Mobile 品牌        | `apps/mobile/app.config.ts`、`assets/*`、`eas.json`                                                   | name/slug/scheme/bundle ID/推送                |
| CLI 品牌           | `apps/server/src/cli/install.ts`、`apps/desktop/src/app/DesktopCliCommand.ts`                         | `t3` → `overmind` + 别名                       |
| 数据隔离           | `apps/server/src/os-jank.ts`（`~/.t3`）、`apps/server/src/config.ts`（`T3CODE_HOME`）                 | 默认 home、环境变量别名                        |
| 更新/遥测          | `apps/desktop/src/updates/*`、`apps/desktop/src/telemetry/*`、`apps/server/src/observability/*`       | feed、channel、analytics key                   |
| Fleet 状态         | 新增 `packages/client-runtime/src/state/fleet.ts`                                                     | 合并 shell/attention，统一 key                 |
| Fleet UI（Web）    | 新增 `apps/web/src/components/fleet/*`、`apps/web/src/routes/fleet*`                                  | 设备卡片、收件箱、合并列表                     |
| Fleet UI（Mobile） | 新增 `apps/mobile/src/features/fleet/*`，改 `features/home/*`                                         | 设备切换条、聚合列表                           |
| 发起路由           | `apps/web/src/components/chat/useDraftEnvironmentRouting.ts`、`useLoadBalancedEnvironment.ts`         | 显式设备选择 + 可用性矩阵                      |
| 推送               | 新增 `packages/contracts/src/push.ts`、`apps/server/src/notifications/*`；移动端 `expo-notifications` | 注册/发送/深链/撤销                            |
| 隧道（可选）       | `infra/relay/*`、`packages/client-runtime/src/relay/*`                                                | 仅当 Cloudflare Tunnel 失败且要做自建 relay 时 |
| Handoff（v2）      | `ContextHandoffService.ts`、`CheckpointService.ts`、`ThreadForkService.ts`                            | 跨环境导出/导入                                |
| 发布               | `scripts/build-desktop-artifact.ts`、`.github/workflows/release*.yml`、`packaging/*`                  | 产物、签名、更新清单                           |
| 上游同步           | `docs/overmind/upstream.md`（待建）                                                                   | 月度扫描 + cherry-pick 流程                    |

---

## 7. 首次运行前必须改的 7 件事

> 这 7 项没做完，不要把 Overmind 装到真实机器上。

1. **更新源**：desktop 的 GitHub feed、`RELEASES_URL`、server self-update、nightly 通道都必须指向 `leonSGF/Overmind`。否则 Overmind 会被 T3 的 release 覆盖。
2. **数据目录**：默认 `~/.t3` → `~/.overmind`。否则与已安装的 T3 共用 DB/锁，轻则冲突，重则损坏数据。
3. **应用身份**：`com.t3tools.t3code` → 自有 appId；`t3code://` → `overmind://`；否则无法与 T3 并存，深链会互抢。
4. **遥测/分析**：确认 anonymous ID、analytics key、OTLP endpoint 不指向 T3；默认关闭或改自有。
5. **T3 Connect / Clerk**：默认关闭，UI 隐藏；绝不把 Overmind 的流量发到 T3 的 relay/Clerk。
6. **CLI 与安装脚本**：`t3` → `overmind`；安装路径、服务名、Task Scheduler 任务名都要改，避免覆盖 T3 的后台服务。
7. **商标与归属**：保留 MIT LICENSE；新增 NOTICE 写明 fork 自 T3 Code；移除 T3 名称/Logo/图标；README 声明 "not affiliated with T3 Tools, Inc."。

---

## 8. 风险登记

| 风险                                                | 影响                             | 概率           | 缓解                                                             |
| --------------------------------------------------- | -------------------------------- | -------------- | ---------------------------------------------------------------- |
| 品牌替换引发大量上游冲突                            | 无法跟进安全修复                 | 高             | 品牌集中配置；Fleet 独立模块；只 cherry-pick                     |
| Windows 构建/原生依赖（node-pty、长路径、符号链接） | M0 卡住                          | 中             | 先跑基线；必要时 WSL2；记录 setup                                |
| Node 版本                                           | 仓库要求 26.13.1，当前是 24.14.1 | 高             | 装并存版本（fnm/便携版），不要动全局 Node                        |
| 手机维持 3 条 WS 连接                               | 耗电/内存/重连抖动               | 中             | 实测；只订阅可见 detail；必要时做 Hub                            |
| 办公网封禁 cloudflared/出站隧道                     | 手机无法到达办公机               | 中–高          | M2b 先 spike；备选 VPS+frp；再不行用 UU 端口映射做 Hub（仅演示） |
| FCM/Expo 项目配置                                   | Android 推送不可用               | 中             | 先做 FCM 最小验证；保留前台轮询兜底                              |
| 数据目录迁移                                        | 用户数据丢失/双写                | 低–中          | 硬切新目录，不自动导入；文档说明                                 |
| 上游安全修复滞后                                    | 漏洞                             | 中             | 月度扫描；关键 CVE 立即 cherry-pick                              |
| "Overmind" 商标/域名冲突                            | 发布受阻                         | 中             | 发布前做 USPTO/EUIPO/域名检索；备选名                            |
| 桌面签名/公证                                       | 安装被拦                         | 高（公开分发） | 自用先跳过；公开前买证书                                         |
| 公开 fork 暴露个人拓扑                              | 隐私                             | 低             | 文档不写主机名/账号；截图脱敏                                    |

---

## 9. 需要你拍板的问题

已确认：个人/小团队自用；Android；手机不装 VPN 但需要蜂窝访问；办公机可常驻但不能装 Tailscale；家用机可 7×24；有域名；品牌用给定图标、不做商标检索。

仍需确认：

1. **域名 DNS**：域名在哪个注册商/DNS？是否已接入 Cloudflare？不想动主域名的话，能否用子域或另一个域名专门做隧道？
2. **办公网出站**：`cloudflared` 能常驻并出站 443 吗？（M2b 直接实测）
3. **内网验证范围**：办公室 2 台 + 手机同 Wi-Fi 先跑，家里单独跑，可以吗？
4. **内部命名**：`@t3tools/*` 包作用域保留（推荐）？
5. **数据目录**：接受 `~/.overmind` 硬切、不导入旧 T3 数据（推荐）？

---

## 10. 本周可执行清单

- [x] 创建 fork + 配置 `origin`/`upstream`
- [ ] `git fetch --unshallow` 完成，`main` 跟踪 `origin/main`
- [ ] 安装 Node 26.13.1（并存），再 `pnpm i`、`pnpm exec vp run dev:web`、跑通一个线程
- [ ] M2a：办公室 2 台 + 手机同 Wi-Fi，先做内网多环境验证，填 `m2-validation.md`
- [ ] M2b：家用机命名隧道 + 办公机 quick tunnel，手机蜂窝验证
- [ ] 写一个"品牌字符串清单"脚本（扫描 `T3 Code`/`t3code`/`t3.codes`/`com.t3tools`/`~/.t3`）
- [x] 图标源文件与生成脚本（`assets/overmind/`、`scripts/overmind/generate-icons.ps1`）
- [ ] 完成 M1a 隔离（home/update/telemetry/connect）
- [ ] 完成 M1b 品牌 MVP（web/desktop/mobile/CLI）
- [ ] Fleet 数据层 spike：合并 3 个环境的 shell，输出只读列表
- [ ] 推送 spike：一台主机 → Expo Push → 手机

---

## 附录 A：仓库与常用命令

```powershell
# 仓库
cd G:\MessiahDocs\t3code
git remote -v          # origin=Overmind, upstream=t3code
git fetch upstream     # 只取上游
git log --oneline upstream/main -5

# 安装与开发
vp i
vp run dev:web
vp run dev:desktop
vp run dev:server
vp test run <files>
vp run typecheck
```

## 附录 B：参考文档

- `docs/internals/01_architecture.md`（编排与所有权边界）
- `docs/internals/05_remote.md`（远程路由、peer link）
- `docs/internals/06_t3-connect.md`（中继信任模型）
- `docs/internals/09_connection-runtime.md`（多环境连接与重连）
- `docs/user/remote-access.md`（多机、负载均衡、链接环境）
- `docs/user/mobile-notifications.md`（推送现状）
- `docs/user/background-service.md`（主机常驻）
- `docs/user/portable-handoffs.md`（跨 Provider 上下文交接）
