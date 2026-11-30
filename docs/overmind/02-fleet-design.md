# Fleet 视图设计：一个客户端看所有设备

- 状态：Design / Phase 0 验证中
- 目标：在同一个 Overmind 客户端里，同时看到 3 台设备的状态、任务、待处理事项，并能指定设备发起/继续执行。
- 约束：个人/小团队；Android + Web/Desktop；3 台 Windows；先 LAN，后 HTTPS。

## 1. 先说结论

**最佳方案是客户端聚合（client-side fan-in），不是中心 Hub。**

T3 的 `client-runtime` 已经能同时维护多个 environment 连接，每个环境有自己的 shell 快照与订阅。Overmind 只需要在客户端新增一层 `fleet` 状态，把各环境的 shell/attention 合并成一个设备视角的读模型；不引入中心数据库，也不需要服务器改造。

只有在手机连接数/耗电成为问题时，才考虑加一个 Hub 环境（peer link 聚合），Fleet 的数据契约可以保持不变。

## 1.5 T3 已经原生支持什么（先别重写）

| 能力                   | T3 原生      | 证据/入口                                                                 | 结论       |
| ---------------------- | ------------ | ------------------------------------------------------------------------- | ---------- |
| 一个客户端连多台机器   | 是           | Settings → Environments；client-runtime 环境注册表                        | 不重写     |
| 手机 Home 聚合所有环境 | 是           | Home 筛选菜单 `All environments`（`Show threads from every environment`） | 不重写     |
| 跨环境项目合并         | 是           | 侧边栏 `EnvironmentPresence` / `projectGroupsSpanEnvironments`            | 不重写     |
| 跨环境搜索             | 是（待实测） | Home 的 `searchEnvironmentIds` 在未选环境时为全部已连接环境               | 不重写     |
| 草稿自动/手动选机器    | 是           | `useDraftEnvironmentRouting`                                              | 只做显式化 |
| 负载均衡               | 是           | `load-balancing.ts`                                                       | 只做展示   |
| 设备配置/路由          | 是           | Environments Map、Add environment、Routes                                 | 复用       |
| 跨机链接/委派          | 是（beta）   | Linked environments / peer links                                          | 复用       |

**所以 Overmind 的立项理由不能是“支持多设备”**——这部分 T3 已经做了。真正的增量只有：

1. 设备视角的 Fleet 首页（在线/版本/负载/Provider/待办计数）
2. 跨设备统一收件箱（审批/提问/失败/完成）
3. 显式“在哪台设备跑”的发起选择（项目/Provider 可用性）
4. 自有连接与推送（办公网不能用 Tailscale；自建服务器没有 T3 Connect 推送）
5. 品牌与发布自主（Overmind 名称、图标、更新通道、移动端）
6. 跨设备 handoff（v2）与 Fleet 运维（版本/重连/撤销）

如果 1–3 在试用后并不痛，Overmind 可以缩成“品牌 + 连接 + 推送 + 设备徽章”的薄层，不必做完整 Fleet。

## 1.6 代码审计（2026-11-30）

| 能力                  | 代码证据                                                                                                         | 结论                        |
| --------------------- | ---------------------------------------------------------------------------------------------------------------- | --------------------------- |
| Home 聚合所有环境     | `threadShell.ts` 的 `navigationThreadShellsAtom` 遍历 `enabledEnvironmentIds`，合并每个环境的线程                | 原生                        |
| All environments 筛选 | `home-list-filter-menu.ts` 的 `All environments` / `Show threads from every environment`                         | 原生                        |
| 跨环境搜索            | `HomeScreen.tsx` 的 `searchEnvironmentIds` 在未选环境时为全部已连接环境；`useThreadListSearchMatches` 跨环境排序 | 原生                        |
| 新建任务选机器        | `DraftEnvironmentControl.tsx`：`on <label>` + 机器图标 + 连接状态点 + chevron；`switchEnvironment` 支持切机      | 原生                        |
| 草稿跟随/保留         | `new-task-flow-provider.tsx` 按 `environmentId:projectId` stamp；切机时 `retargetSavedNewTaskDraft`              | 原生                        |
| 跨环境桌面通知        | `ThreadNotificationCoordinator.tsx` 监听每个已连接环境，聚合 toast/桌面通知/角标                                 | 原生（Web/Desktop）         |
| 行级待办状态          | `threadListV2.ts` 的 `ThreadListV2Status` 含 approval/input/failed/working                                       | 原生（行内徽章）            |
| 统一“Needs you”收件箱 | `ThreadListFilters.tsx` 只有 environment/project 两个筛选；没有按 attention 过滤的列表                           | **缺**                      |
| 设备态势面板          | 在线/版本/负载只在 Settings → Environments（`SettingsEnvironmentsRouteScreen` / `EnvironmentsMap`）              | **缺**（日常视角）          |
| 目标设备可用性矩阵    | 选机器 chip 只显示连接状态；项目/Provider 是否就绪要进选择页看                                                   | **弱**                      |
| 自建服务器推送        | `docs/user/mobile-notifications.md` 要求 T3 Connect                                                              | **缺**（Overmind 要做 FCM） |

**代码结论**：T3 的 Level 0 已经覆盖“一个列表看所有环境 + 搜索 + 选机器 + 草稿 + 桌面通知”。Overmind 不需要重写这些；优先补的是设备面板、统一待办入口、Provider 可用性和自有推送。

## 2. “同时看到”的两个层次

### Level 0：T3 已有，先验证

一个客户端可以添加多个 environment：

- Settings → Environments → Add environment
- 侧边栏按项目跨环境合并（`EnvironmentPresence`、`projectGroupsSpanEnvironments`）
- 移动端 Home 也有跨环境的项目/线程列表

**如果 Level 0 已经满足 80% 的日常使用，就只做设备徽章和收件箱，不重写列表。**

### Level 1：Overmind Fleet（要开发）

T3 的日常界面是“项目/线程”视角，不是“设备”视角。Fleet 补的是：

- 设备卡片：在线、版本、负载、Provider 就绪、运行/待办计数
- 统一收件箱：审批、提问、失败、完成
- 跨设备任务列表：按设备/项目筛选
- 新建任务：显式选目标设备（Auto / 上次 / 指定）
- 线程页：设备徽章 + 命令路由到所属环境

## 3. 架构

```
env-1 ── subscribeShell ──┐
env-2 ── subscribeShell ──┼──▶ FleetStore（client-runtime atoms）──▶ Fleet UI
env-3 ── subscribeShell ──┘            ▲
                              attention atoms
```

### 数据模型（客户端本地）

```ts
FleetDevice {
  environmentId;
  label;              // GIH-D-30382
  online;
  lastSeenAt;
  version;
  resources?: { cpuUtilization; availableMemoryBytes; totalMemoryBytes; cpuCount };
  providers: Array<{ driver; ready; models? }>;
  counts: { running; attention; unread };
}

FleetThread {
  environmentId;
  threadId;
  projectKey;         // 跨环境的逻辑项目 key
  title;
  status;             // running/waiting/completed/failed/...
  updatedAt;
  attention?: "approval" | "question" | "failure" | "completion";
  unread;
}

FleetAttention {
  environmentId;
  threadId;
  kind;
  createdAt;
  summary;
}
```

### 关键规则

1. **统一 key 必须是 `environmentId:threadId`**，不同环境的 threadId 不保证全局唯一。
2. **订阅分层**：始终订阅 shell（轻量）；线程详情只订阅当前打开的；不要把 detail 拉到 Fleet 列表。
3. **失败隔离**：一个环境离线/认证失败，不能影响其他环境；每个环境独立状态机。
4. **离线缓存**：保留上次 shell，标 `stale`，绝不把缓存显示成“在线”。
5. **命令路由**：所有操作带 environmentId；UI 先乐观标记，失败按环境回滚。
6. **性能**：合并排序一次遍历；列表虚拟化；N=3 不做复杂增量协议。

## 4. UX

### 侧边栏

```
All devices            (Fleet 入口)
  ● GIH-D-30382   2 running · 1 needs you
  ● GIH-D-27302   idle
  ● HOME-PC       offline
Projects...
```

### Fleet 首页

1. 顶部设备条（横向卡片）：在线点、名称、延迟、版本、运行/待办。
2. `Needs you`：跨设备审批/提问/失败/完成，按时间排序。
3. `All tasks`：合并线程列表，按 `updatedAt`；支持设备/项目/状态筛选。
4. 点击任务：打开所属环境的线程详情（现有 thread route + env 前缀）。

### 新建任务

- 第一步选设备：`Auto`（负载均衡）/ `上次使用` / 显式设备。
- 设备卡片显示：项目是否存在、Provider 是否就绪、是否在线。
- 缺项目：`在目标设备克隆` / `换设备`。
- 复用现有 `useDraftEnvironmentRouting` 与 `projectClone` 能力。

### 线程页

- 标题旁显示设备徽章 `GIH-D-27302`。
- 所有命令走该线程的 environment；不提供“在另一台继续”直到 v2 handoff。
- “Open on device” 仅桌面/浏览器有意义。

## 5. 与 T3 现有能力的关系

| 能力       | 复用方式                                                 |
| ---------- | -------------------------------------------------------- |
| 多环境连接 | `connection/registry.ts`、`catalog.ts`                   |
| Shell 快照 | `subscribeShell`（每环境一条）                           |
| 跨项目合并 | `project-grouping.ts` / `sidebarProjectGrouping.ts`      |
| 草稿选机器 | `useDraftEnvironmentRouting.ts`                          |
| 负载均衡   | `load-balancing.ts`                                      |
| 审批/提问  | pending runtime requests atoms                           |
| 设备管理   | `EnvironmentsMap` / `AddEnvironmentDialog`（设置页复用） |

## 6. 实施阶段

### Phase 0（0.5 天，先做）

用现有 T3 把 office-1 / office-2 加到**同一个客户端**，记录：

- 侧边栏是否已经按项目合并
- 切换环境是否保留草稿
- 移动端 Home 是否能看到两台的线程
- 哪些动作必须切环境才能做

**产出：Level 0 是否够用的结论。**

**Go / No-Go（必须做）**

- **A. T3 原生够用**：All environments + 项目合并 + 草稿选机器已经满足日常 → Overmind 只做薄层（品牌、连接、推送、设备徽章），**不重写 Fleet 列表**。
- **B. 设备视角不够**：看不到哪台在线/忙、待办散落、发起选机器很隐蔽 → 加 **Devices 面板 + Needs-you 过滤**（复用现有线程数据），不做完整列表重写。
- **C. 只需要多设备**：如果品牌/自主可控也不重要 → 直接用 T3，不维护 fork。这是完全合理的结论。

代码审计后，**A 是默认路径**；B 只是两个增量视图，不是重写。

先测，再决定；不要因为“想做 Overmind”而重写 T3 已经做好的部分。

### Phase 1（3–5 天）

- 新增 `packages/client-runtime/src/state/fleet.ts`
- Web `/fleet`：设备卡片 + 合并任务列表 + Needs you
- 只读，先不做发起
- 验收：手机一屏看到 3 台设备与所有任务；离线灰显；不阻塞其他设备

### Phase 2（3–4 天）

- 新建任务目标选择器
- 项目/Provider 可用性矩阵
- 发起路由 + 失败回滚
- 验收：手机上指定 office-2 发起，任务出现在该设备

### Phase 3（2–3 天）

- 移动端 Fleet 首页
- 推送聚合（每环境 FCM → 统一收件箱）
- 设备详情/重连/撤销

## 7. 备选方案与取舍

| 方案                  | 优点                                   | 缺点                                | 结论     |
| --------------------- | -------------------------------------- | ----------------------------------- | -------- |
| 客户端聚合            | 无中心、隐私好、离线可用、复用现有连接 | 手机 N 条 WS、每环境认证            | **采用** |
| Hub 环境（peer link） | 手机只连一条、推送集中                 | 单点、认证/fencing 复杂、服务器工作 | 后续可选 |
| 中心云 DB             | 跨设备搜索/历史最强                    | 隐私、成本、多租户                  | 不做     |

## 8. 风险

- 手机维持 3 条 WS 的耗电/内存：先实测；必要时降级为 Hub。
- 环境撤销/过期：Fleet 要显示“需要重新配对”，不能静默失败。
- 离线缓存误导：必须标 stale/offline。
- 跨环境 threadId 冲突：统一 scoped key。
- 多端漂移：Fleet 逻辑放 `client-runtime`，Web/Mobile 只做展示。

## 9. 验收标准

- S1：一个客户端同时显示 3 台设备，在线/离线/版本准确。
- S2：一个列表看到所有设备的线程，能按设备/项目筛选。
- S3：审批/提问/失败/完成进入统一收件箱，点开直达。
- S4：新建任务可显式选设备，缺项目/Provider 有可操作提示。
- S5：任一环境断线不影响其他环境；缓存不冒充在线。
