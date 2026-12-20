# 待接入的 API 功能

核对范围为 Dashboard HarmonyOS 3.3.0（5 个活跃主标签：首页、收藏、发现、详情、我的；S站保持隐藏归档）与 `harmony_markget_get` 0.12.48（提交 `825827c`）。

## 已完成代码接入的功能

### 邀请测试与妙妙工具（`/api/v0/miaomiao/*`）

以下 9 个接口已完成模型（`models/miaomiaoTypes.ets`）、纯业务解析（`domain/miaomiao/InviteInput.ets`）、服务层（`services/api/MiaomiaoApi.ets`）与原生页面接入（`DiscoveryPage` 的邀请测试版块与底部应用查询工具、`InviteRecordsPage`、`InviteDetailPage`、`PrivacyQueryPage`、`WearableQueryPage`、`LiveAppInfoPage`、`AppDetailPage`、`SearchPage`）：

| 功能 | 方法及路径 | 接入位置 |
| --- | --- | --- |
| AppTest 短链解析 | `GET /apptest` | `InviteRecordsPage` 解析预览 |
| 邀测任务解析 | `GET /invite-test` | `InviteRecordsPage` 解析预览、`InviteDetailPage` 实时刷新 |
| 邀测列表 | `GET /invite-records` | `InviteRecordsPage`（由发现页「邀请测试」版块进入） |
| 邀测任务详情 | `GET /invite-records/{task_id}` | `InviteDetailPage` |
| 邀测投稿 | `POST /invite-submit` | `InviteRecordsPage`、`SearchPage`（自动识别邀测链接与系统分享） |
| 应用隐私查询 | `GET /privacy` | `PrivacyQueryPage`、`AppDetailPage` 快捷入口 |
| 穿戴应用查询 | `GET /wearable` | `WearableQueryPage` |
| 实时应用元数据 | `GET /appinfo` | `LiveAppInfoPage`、`AppDetailPage` 快捷入口 |
| 图标代理 | `GET /icon` | `AppIcon`（`proxyViaMiaomiao`） |

`WarningContent.ets`、`updateLogs.ets` 与 `TutorialPage.ets` 已同步更新收录范围说明与功能介绍。

### 原先已支持请求层的 6 个页面功能

| 功能 | 方法及完整路径 | App 请求方法 | 接入位置 |
| --- | --- | --- | --- |
| 下载增长榜高级筛选 | `POST /api/v0/rankings/download_increase` | `fetchDownloadGrowth` | `RankingPage`（`growth` 模式，支持 `download_increment` 且约束仅限 AND） |
| 评分分布条件筛选 | `POST /api/v0/charts/rating` | `fetchRatingDistribution` | `OverviewSection` 分布图条件筛选 |
| 最低 SDK 分布条件筛选 | `POST /api/v0/charts/min_sdk` | `fetchSdkDistribution` | `OverviewSection` 分布图条件筛选 |
| 目标 SDK 分布条件筛选 | `POST /api/v0/charts/target_sdk` | `fetchSdkDistribution` | `OverviewSection` 分布图条件筛选 |
| 累计评分排行榜 | `GET /api/v0/rankings/ratings` | `fetchRatingRanking` | `RankingPage`（`ratings` 模式）、`DiscoveryShortcuts` |
| 专题投稿 | `POST /api/v0/submit_substance/{substance_id}` | `submitTopic` | `TopicsPage` 投稿半模态弹窗 |

## 待真机验证项

- `GET /api/v0/sync_status/stream` 空闲状态下的「下次同步倒计时」仍需在后端非全量同步窗口于真机确认。
- 新增「发现」主标签页（5 Tab 底栏、发现应用快捷入口、口碑/每日/邀请测试/开发者四个版块及应用查询工具）、累计评分榜、专题投稿、下载增长榜与分布图条件筛选、邀测列表/详情/投稿、系统分享邀测链接分流，以及隐私/穿戴/实时元数据工具需在 phone、tablet、2in1（600vp 与 840vp 断点）完成深浅色、弱网回退、无障碍与外部应用市场深链跳转验收。
