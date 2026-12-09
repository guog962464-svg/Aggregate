# Aggregate Android 移动场景与流程（A7.1）

> 日期：2026-11-14
>
> 状态：A7.1 流程基线，供 A7.2–A7.6 实施与验收使用。
>
> 关联：[Android 适配计划](android-adaptation-plan.md)、[执行目标契约](android-a1-contract.md)、[Host 设计与实现记录](android-a5-host-design.md)。

## 产品任务与能力边界

手机端的首要任务是快速找到一个功能，确认它在哪台设备上执行，再完成输入、授权、运行和结果查看。导航围绕这些任务组织，不把桌面侧栏和宽表格直接压缩到窄屏。

- Android 本机当前可用的是 HTTP MCP；Host CLI、stdio MCP、账号和 PTY 在配对 Mac 上执行，并通过已配对 Host/WSS 路由。
- `ExecutionTarget` 和来源在连接、功能、授权、运行及结果界面保持可辨认。Host 离线时保留 Host 来源并提示恢复连接，绝不改在手机上执行。
- A4 未开放任意本地 npm/CLI 产品能力；A4.6 的 `ncm-cli` 真机动作受非 TTY、缺少子进程工具和命令不匹配等问题阻断。手机连接向导不展示本地 CLI 安装或“本机 TUI”入口。
- 网易云 Host 流程由 Mac 保存 profile、执行 CLI 并输出声音；Android 当前负责搜索、账号入口和远程控制。不能标成手机本地出声。
- 当前活动记录只保存状态、时间和运行 ID，不保存参数或结果正文。重新打开活动指向功能定义，开始的是一次新运行；不会恢复旧表单、重放副作用或伪称恢复结果。

## 一级导航与页面结构

手机窄屏建议使用四个固定底部目的地：**功能、连接、活动、设置**。默认进入“功能”全局目录；搜索全部可见来源，避免有连接时仍被固定在单个连接首页。连接详情保留 CLI/MCP 列表或网易云专用界面，作为连接页下一级路由。Mac 继续使用现有桌面 `AppShell`。

| 入口/页面 | 手机职责 | 关键内容与动作 |
| --- | --- | --- |
| 功能 | 跨手机与获准 Host 搜索能力 | 搜索优先；收藏、最近、结果列表；每行显示功能名、连接来源和执行端。 |
| 连接 | 查看本机/Host 连接并启动添加流程 | 连接状态、目标设备、刷新、添加；从此处管理已配对 Mac。 |
| 连接详情 | 了解一个连接提供什么 | CLI 命令、MCP tools/resources/prompts，或网易云播放器；Host 状态和诊断就近显示。 |
| 运行 | 执行单个功能并读取反馈 | 参数、来源/目标、权限说明、进度、取消、成功/失败/未知状态及结果。 |
| 活动 | 找回近期操作上下文 | 最近状态与时间、来源、脱敏诊断；“重新打开功能”与“再次运行”保持为两步。 |
| 终端 | 交互控制 Host PTY | 会话输出、软键盘、Ctrl/Esc/Tab/方向键、复制/粘贴、中断和断线状态。 |
| 网易云 | 搜索、账号和播放控制 | 登录状态、搜索、队列和播放状态；Host 模式明确声音从配对 Mac 输出。 |
| 设置 | 外观、本机数据和应用信息 | 保留既有设置；Mac 配对与授权管理入口从连接区可达，避免把连接操作藏进系统偏好。 |

连接详情、运行、终端、活动详情和向导均使用 Android 原生返回栈语义。底部导航只用于一级目的地，不和系统返回手势争夺方向边缘。

~~~mermaid
flowchart TD
  App[功能：全局搜索] --> Capability[功能详情与参数]
  Capability --> Permission{需要执行授权？}
  Permission -->|是，先确认| Run[运行中]
  Permission -->|否| Run
  Run -->|成功| Result[本次结果]
  Run -->|失败/取消/超时| Recovery[修复、重试或取消]
  Run -->|结果未知| Unknown[显示结果待确认，不自动重放]
  App --> Connections[连接]
  Connections --> Detail[连接详情]
  Detail --> Capability
  Connections --> Setup[选执行端 → 适配器 → 填写 → 预检 → 保存]
  Connections --> Pair[管理已配对 Mac]
  App --> Activity[活动记录]
  Activity --> RunSummary[状态、时间、来源、脱敏诊断]
  RunSummary -->|重新打开| Capability
  Detail -->|Host CLI| Terminal[Host 终端 PTY]
  App --> Settings[设置]
  Detail --> Music[网易云连接详情]
~~~

## 主要任务流程

### 1. 快速找到并运行功能

~~~mermaid
flowchart LR
  Open[打开功能] --> Search[搜索关键词]
  Search --> Empty{有匹配功能？}
  Empty -->|否| Refine[清除筛选或改关键词]
  Refine --> Search
  Empty -->|是| Select[选择功能]
  Select --> Target[核对来源与执行端]
  Target --> Form[填写参数]
  Form --> Gate{只读还是有副作用？}
  Gate -->|写入/未知| Confirm[展示权限、目标和参数摘要并确认]
  Gate -->|只读| Start[开始运行]
  Confirm --> Start
  Start --> Progress[进度与取消]
  Progress --> Result[本次结果]
  Progress --> Failure[可恢复错误 / 结果未知]
~~~

触发运行前，功能名与参数属于当前能力；来源标明连接名，并用“这台手机”或明确的 Mac 名称标识执行端。资源读取、提示预览和 CLI/MCP 调用可以使用不同结果视图，但共用运行状态语义。未知结果不自动重试，用户需要先回到来源或活动确认状态。

### 2. 添加并测试连接

~~~mermaid
flowchart LR
  Connections[连接] --> Add[添加连接]
  Add --> Target{选择执行端}
  Target -->|这台手机| LocalAdapters[本机允许的适配器]
  Target -->|已配对 Mac| HostAdapters[该 Mac 允许的适配器]
  Target -->|Mac 离线| Offline[重连 / 保留草稿退出；不切换本机]
  LocalAdapters --> Fields[填写连接字段]
  HostAdapters --> Fields
  Fields --> Test[运行端预检]
  Test --> Checks{逐项检查}
  Checks -->|可保存| Save[保存连接]
  Checks -->|actionRequired| SaveNext[显示待办，保存后继续账号/授权动作]
  Checks -->|失败| Repair[显示失败原因，修改后重新预检]
  Fields -->|取消 / 返回| Discard[丢弃当前草稿]
  Save --> Detail[连接详情]
  SaveNext --> Detail
~~~

先选择执行设备再显示适配器和字段；字段所属设备、秘密输入、文档 URI/文件来源在对应表单里说明。`actionRequired` 是明确的后续待办，不显示绿色完成。Host 草稿过期或连接中断时提示重新测试；未保存秘密不能静默持久化。Host 离线时不允许把连接草稿转成本机配置。

### 3. 从活动查看或继续

活动列表按运行状态与时间呈现来源。选中一条记录后显示运行 ID、功能、来源、执行端、状态及脱敏诊断。当前合同没有运行参数或结果正文，因此按钮文案是“重新打开功能”；它只打开当前能力的空白/默认参数页，不声称还原上次输入。

后续 A7.4 要为运行中的项目设计重新订阅或可见的持续运行入口：离开功能页不能让运行状态无处可见；仍运行的任务应可取消；已完成的任务如无持久化正文，只显示活动摘要。任何重新执行都必须是用户新触发。活动清理需注明范围；Android 清理只删除本机历史，不调用 Mac 全局清理。

### 4. 控制配对 Mac 上的终端

从 Host CLI 功能显式选择“在终端运行”，先确认 Mac 来源与执行权限，再进入独立终端页。页面提供横向触控工具栏，输出保留在滚动区；键盘、工具栏、旋转和分屏变化共同更新 PTY 尺寸。网络/Host/PTY 断开时结束会话并将已有输出保留为只读，给出“重新打开终端”入口，不自动在手机重启命令。离开活动 PTY 前要告知关闭会话会结束进程；如平台允许从 Host 可靠恢复，需另行设计而不能伪造续接。

### 5. 网易云 Host 播放

从连接列表进入网易云专用页。首页先标明账号与连接状态，搜索结果提供播放/队列操作；首次副作用按当前授权流程确认。Host 模式始终提示“声音由配对 Mac 输出”。登录二维码由 Mac 终端生成；同一手机显示二维码时需要另一台设备扫码，目前不宣称支持同机应用跳转。Host 离线时禁用远程动作并保留歌曲/账号展示边界，不能显示虚假的“正在手机播放”。播放中离开页面时，迷你播放器放在一级导航上方；软键盘弹出时隐藏迷你播放器或在当前播放流程中避让，保证输入与提交操作可达。

## 执行端、网络与恢复规则

| 场景 | 执行端/网络 | 页面反馈与恢复 |
| --- | --- | --- |
| Android 本机 HTTP MCP | Android 本地 Runtime；访问 MCP 服务器需要网络 | 显示服务器连接状态；错误给出连接设置入口，不显示本机 CLI 能力。 |
| Host CLI、stdio MCP、网易云 | 指定 Mac Host；配对 WSS/LAN 可达 | 显示 Mac 名称和在线状态；离线保持 Host 目标，允许重连，不在本地回退执行。 |
| Host 审批/写入授权 | Mac 用户审批与逐连接 grant | 手机展示待授权/拒绝；按 Host 端新的权限决定可用操作。 |
| 连接预检失败 | 对应本机或 Host | 保留当前可编辑字段，逐条显示可执行修复；修改后重新预检。 |
| 运行网络中断 | 由原执行端决定，可能处于未知结果 | 标记为结果未知；不自动重放写入、登录、音乐或终端输入。 |
| Host PTY 断线 | 远端 PTY 归属原 Host | 保留当前输出并只读，关闭本地映射；用户显式重新打开命令。 |
| 活动中功能失效/撤销 | 刷新当前来源目录 | 告知功能不可用；保留脱敏记录，不重新执行。 |
| 网易云未登录 | 账号归属 Mac profile | 显示登录动作与外部扫码说明；不在 Android 建立第二个本地账号 profile。 |

## 屏幕、输入与视觉方向

### 响应式导航建议

按**可用逻辑窗口宽度**选择布局，而不是依据设备型号或仅看方向：

| 可用宽度 | 导航与内容 |
| --- | --- |
| `< 600 dp` | 四项底部导航；页面单列、详情走返回栈；运行/向导主按钮停靠在系统输入法上方。 |
| `600–839 dp` | NavigationRail + 单一内容列；连接/活动详情可替换列表，但保持明显返回入口。 |
| `≥ 840 dp` | Rail/侧栏 + 列表详情双栏；功能表单与结果可并列。分屏、折叠屏仍按实际可用窗口宽度和安全区调整。 |

横屏不强制切成桌面页面；只让列表/结果获得更多空间。IME 打开时使用 `viewInsets` 调整可视区，字段和主按钮保持可见，不能让底部导航或迷你播放器占据键盘上方的操作位。系统栏、安全区、手势导航条和返回边缘都纳入布局。按钮触控面至少 48 dp，状态有图标/文字而不只靠颜色。TalkBack 应先读功能，再读来源/执行端、权限和状态；动态状态改变时有语义播报。

### 视觉计划（沿用 Aggregate 令牌，重排手机层级）

- **颜色：**继续使用 `AggregateTheme`。浅色底 `#F5F7F8`、表面 `#FFFFFF`、正文 `#1B2833`、次要文字 `#546270`、主操作蓝 `#245F89`、焦点蓝 `#2F7EA9`。深色延续 `#151B20` / `#1C252B` / `#E8F0F3` / `#A8B8C1` / `#78B7DF` / `#88C8EA`。状态颜色仍由主题派生并配文本。
- **字体：**正文与导航使用系统无衬线字体和 Material text styles，响应 Android 字号设置；只有 CLI 命令、路径、运行 ID 和终端内容用等宽字。不要把小型协议标签全做成等宽微字。
- **布局：**内容从左上对齐；功能搜索是最先看到的输入控件。窄屏以分组标题、留白与分隔组织结果，不铺同尺寸卡片墙。运行/设置表单使用可滚动单列与清晰的固定底部操作条。
- **识别点：**最重要的视觉提示是“在哪台设备运行”的来源/目标标记，它会随能力进入运行与结果流程。搜索、来源和权限用相同词汇，不让图标颜色承担完整语义。
- **约束：**沿用现有安静的工作台配色和清晰文字，不增加与手机能力无关的渐变、营销式大标题或装饰统计卡片。桌面版页面组合保持不变。

### 设计自审

桌面 `AppShell` 缩窄后仍会优先展示单个连接首页和抽屉；跨来源搜索因此多一步，Host 目标也容易退到列表次级信息。手机入口改为全局“功能”，连接列表独立呈现，执行端标记贯穿选择、授权与运行。能力列表保持按任务分组并露出来源，保证用户选择命令前就能判断它在哪台设备运行。这个取舍服务当前已开放的手机 HTTP MCP 与远程 Mac Host 路径，并给 A7.2 一个可直接实施的判断基线。

窄屏骨架草图：

~~~text
┌ 系统状态栏 ─────────────────┐
│ 功能                          │
│ [搜索所有连接中的功能       ⌕] │
│ 最近 / 收藏 / 类型筛选         │
│ 命令或工具                     │
│ 功能名                         │
│ 来源：工作 Mac · Mac 上执行    │
│ ───────────────────────────── │
│ 功能       连接       活动 设置 │
└ 系统手势区 ─────────────────┘
~~~

运行页草图：

~~~text
┌ 返回  功能名                     │
│ 来源：项目 MCP · 这台手机        │
│ 执行权限：只读 / 需确认           │
│ 参数表单（随内容滚动）            │
│ 运行状态与本次输出                │
│ [运行] 或 [取消]（键盘上方）      │
└ 输入法 / 系统手势区               │
~~~

## A7.2–A7.6 实施交接

1. 建立 Android 专用 shell/导航树：四个主目的地；全局搜索直接进入“功能”；桌面 `AppShell` 和 macOS 路由不变，`RuntimePort`/领域模型继续共用。
2. 把当前连接向导包装成窄屏全页流程，保留 target-first、安全草稿及逐项检查语义；测试/保存操作避开 IME。
3. 运行详情显示执行端、权限和可恢复状态；用 shell 级 run coordinator 管理离开页面后的长任务/取消/活动重新订阅，并明确结果正文当前不持久化。
4. 连接、活动与音乐页按四个窄屏任务重组；播放器/迷你播放器与导航、IME、安全区协调。手机本地音频仍是独立路线，未验收前隐藏本机出声能力声明。
5. A7.6 用真实连接名、schema、错误 Token、Host 离线、Node 不可用和大输出，在竖/横屏、分屏及浅/深色主题下走完整任务，并存实际设备截图。无障碍专项测试（包括 TalkBack 与大字体朗读验收）按 2026-11-20 用户决定不属于本版本验收范围。A6.5 widget 测试不替代真实 Android IME/远程 PTY 验收。

### A7.2 导航与页面组合验收（2026-11-14）

- Android/iOS 手机壳以“功能、连接、活动、设置”为一级目的地，启动后进入全局功能工作台；新增连接后仍留在连接列表。既有 macOS 壳仍按连接首页、抽屉/侧栏方式工作。
- `<600 dp` 使用 Material `NavigationBar`，键盘弹出时隐藏底部导航和迷你播放器；`600–839 dp` 使用带标签的 `NavigationRail`；`≥840 dp` 使用扩展 Rail。连接列表可推入连接专属工作区，网易云连接进入播放器；普通连接工作区保留可见的迷你播放器入口。
- 全量 Flutter 168 项通过，`flutter analyze --no-pub` 无问题，Android arm64 Debug APK 与 macOS Debug app 构建通过。LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 真机安装并启动，`MainActivity` 位于前台，设备截图确认全局功能页与四项底部导航可见；Build Tools 36.0.0 `zipalign -c -P 16 4` 检查通过。
- 连接详情导航、Android phone/tablet 断点、IME 隐藏和 macOS 桌面回归由 Widget 测试覆盖；本轮未连接 production WSS Host，也没有 16 KB 实体设备，不能据此认定真实远程 Host 流程或 16 KB 运行验收通过。

### A7.3 手机连接向导验收（2026-11-14）

- 连接向导分成“第 1 步 · 选择执行设备”和“第 2 步 · 配置连接”。目标列表展示设备名称与执行位置；选中后表单再次显示确认过的目标，并在同一页选择适配器、填写字段、预检和保存。无可用目标时显示连接 Host/检查运行端的恢复提示；目标加载期间禁用重复打开。
- 表单以 `Form` 和 `TextFormField` 做字段级校验：名称、HTTP/HTTPS MCP 地址、绝对程序路径、Host 短期 opaque 引用、JSON 字符串参数及 adapter 必填字段均就近提示；HTTP 地址使用 URL 键盘，密钥字段使用密码键盘且关闭自动建议。Android 不显示设备程序/路径文件选择器；Host 的可执行程序仍由 Host 查找并保留为 opaque 引用。
- 检查行同时用语义状态文字、图标与 live-region 播报表达“已通过 / 待完成 / 未通过”；`actionRequired` 可以按报告规则继续保存，但不被展示为通过。测试/保存主操作停在手机固定底部区；系统 IME 出现后操作仍在键盘上方，关闭入口保持可见。测试过程中可返回，迟到的可保存草稿会被丢弃；保存进行中阻止系统返回，结果未知时不重试。
- Flutter 全量 172 项通过，`flutter analyze --no-pub` 无问题，Android arm64 Debug APK 与 macOS Debug app 构建通过。LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 真机实际打开目标页和配置页，提交空表单后确认两个字段错误贴近控件；打开系统键盘后检查/保存操作仍可见；系统返回关闭键盘与向导，最终 MainActivity 回到前台，最近 500 条 Android/Flutter 崩溃日志为空。Build Tools 36.0.0 `zipalign -c -P 16 4` 检查通过。
- Widget 覆盖目标加载防重复、无目标恢复状态、Host 目标信息与命令引用、actionRequired 语义、字段级校验、测试/保存按钮可达、返回时草稿清理、保存中系统返回保护、窗口方向/大字体以及 macOS 连接回归。未连接 production WSS Host；未做 TalkBack 手工走查，也无 16 KB 实体设备，因此不据此声明 Host 远端连接或 16 KB 运行验收通过。

### A7.4 手机调用与结果体验验收（2026-11-14）

- 调用页持续显示能力来源、执行端和权限级别；执行端异步确认前显示“执行端待确认”，查不到来源时显示“执行端未知”，避免误标成本机。确认弹窗补充执行端、权限解释及脱敏后的 JSON 参数。运行期间锁定表单，使用 `viewInsets` 将运行/取消等操作保持在软键盘上方；运行状态以 live region 和进度条反馈。
- 复杂 JSON 输入支持多行、格式化和展开；超过 1600 字符的结果先显示可选中的有界预览，可展开滚动查看全文，复制仍复制完整结果。表单密钥和常见 CLI Token/密码参数在确认内容、运行摘要及终端标题中隐藏。
- 未知结果不自动重跑，提供检查活动和手动确认重试的副作用提示。错误按错误码解释下一步恢复方式。离开运行页后，活动页可筛选运行中/结果待确认任务；可以重新打开并订阅运行、请求取消，不会重放调用。终端显示来源、执行端及权限，保留 Ctrl/Esc/Tab/方向键等手机控制键。
- 本轮四个 A7.4 Widget 测试文件通过：调用页、表单 JSON、活动恢复/取消和终端脱敏；完整 Flutter 测试集 181 项通过，`flutter analyze --no-pub` 与四个公共包的 15 项测试通过。覆盖异步执行端信息的未确认与 Host 结果状态。旧桌面主题测试原先按隐藏的“深色”文本定位控件，已改为按当前“深色主题”无障碍语义定位。Android arm64 Debug APK、macOS Debug app 构建和 Build Tools 36.0.0 `zipalign -c -P 16 4` 检查通过。
- LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 真机安装启动成功；真机检查了手机活动页以及“运行中/结果待确认”筛选入口，未见 Flutter/Android 崩溃。设备没有连接 production WSS Host，因此本轮没有在真机实际执行远端调用、终端命令，也未手工验收实体 IME 和 TalkBack；没有 16 KB 实体设备，APK 静态对齐不代表 16 KB 系统运行通过。以上缺项转入 A7.6/A8 的最终验收记录。

### A7.5 手机播放器与迷你播放器验收（2026-11-14）

- 手机宽度 `<600 dp` 的迷你播放器改为两行：第一行曲名、执行端输出位置、打开完整播放器、更多操作和收起；第二行提供上一首/播放/下一首。停止播放与刷新状态收进更多菜单，减少控制按钮挤压曲目文本。完整播放器入口按当前音乐连接路由；桌面宽度继续保留一行直接控制布局。
- Host 音乐连接打开播放器时显示“声音由配对 Mac 输出”；`MusicSession` 按已解析的 `ExecutionTarget` 更新输出位置，连接确认期间读屏不会误报本机。手机迷你栏显示短标签“Mac 输出”，对应无障碍语义保留完整输出说明。Android 输入法打开时迷你栏收起；完整音乐页依靠可滚动视口将搜索框移到键盘可见区，一级导航与 IME 不叠放。没有新增手机本地音频或后台播放能力。
- `music_mini_player_test.dart` 覆盖 320 dp 长曲名/多控制、主控与更多菜单、Host 输出语义、IME 隐藏、完整播放器路由及桌面直控；Android 导航测试覆盖音乐搜索框在 IME 下可滚动可见；Host 账号场景测试检查 `MusicSession` 输出目标标记。完整 Flutter 测试 185 项通过，`flutter analyze --no-pub` 无问题；Android arm64 Debug APK、macOS Debug app 与 Build Tools 36.0.0 `zipalign -c -P 16 4` 通过。
- LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 真机重新安装并启动，`MainActivity` resumed，最近 500 条 AndroidRuntime/Flutter 崩溃过滤日志为空。设备没有 Host/真实网易云账号，未在实体设备打开远端播放器或实际播放；这些 Widget/fake runtime 结果不算真实账号或 Mac 音频闭环。没有 16 KB 实体设备；静态对齐不等同于 16 KB 系统运行验收。

### A7.6 真机与可访问性验收（2026-11-14）

- UI 矩阵：长中英文连接名、长功能标题、复杂 object/array/enum schema、错误 Token（`authenticationRequired`）、Mac Host 离线（`connectionFailed`）、Host CLI/Node 缺失（`executableMissing`）及大输出均有对应运行时或结果页测试。调用页在浅色/深色主题、320×720、393×852、700×900、900×900、844×390 dp、200% 字体的 10 种主题/窗口组合下无溢出；覆盖小屏、大屏、双栏分屏尺寸和横屏。下拉框启用全宽布局，长选项单行省略，修复 320dp+200% 字体下 3.1px 横向溢出。
- 可访问性：主题主/次正文对比度检查通过；来源、执行端、权限语义标签能区分并按视觉顺序排列；调用主按钮和迷你播放器上一首/暂停/下一首/打开/更多/收起的语义节点点击区域均至少 48×48 dp。Android/iOS 主题为按钮设置 48dp 最小高度及标准视觉密度，`macOS` 主题原样返回以保持桌面尺寸。设备用户 0 未安装 TalkBack，故只验 Flutter 语义树和目标尺寸，未执行实体 TalkBack 朗读。
- 真机：LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 页，安装新 APK 后启动；依次打开执行设备选择、HTTP MCP 配置页，在名称字段输入长英文连接名并拉起系统 IME，底部测试/保存按钮仍高于键盘。之后丢弃未保存草稿。临时把系统字体从 100% 调到 150%，页面可读且无裁切；已恢复 100%。临时切换浅色/深色模式截图后恢复深色。未启用模拟器。
- 全量 Flutter 测试 189 项、`flutter analyze --no-pub`、格式和 diff 检查通过；Android arm64 Debug APK、macOS Debug app 构建与 Build Tools 36.0.0 `zipalign -c -P 16 4` 检查通过。真实设备未配置 production WSS Host，故错误 Token/Host 离线/Node 缺失由测试桩与 HTTP/Host 运行时集成测试覆盖，未在真机连接真实服务；没有实际进入 Android 多窗口，分屏布局以 900dp 双栏窗口和其余窗口约束进行 Widget 测试。
- 真机截图： [功能页深色](screenshots/android-a7.6/01-functions-dark.png)、[执行设备选择深色](screenshots/android-a7.6/02-target-selection-dark.png)、[连接配置深色](screenshots/android-a7.6/03-connection-form-dark.png)、[长名称与 IME 深色](screenshots/android-a7.6/04-long-name-ime-dark.png)、[连接页浅色](screenshots/android-a7.6/05-connections-light.png)、[150% 字体深色](screenshots/android-a7.6/06-large-font-dark.png)、[150% 字体浅色](screenshots/android-a7.6/07-large-font-light.png)。
- 2026-12-02 分屏尺寸变化：LGE-AN10 / Android 15 / API 35，物理分辨率 1312×2848、density 476。基线时 Aggregate task 47407 bounds 约为 `[0,0–1312,1417]`，News task 47381 bounds 约为 `[0,1431–1312,2848]`，两者均 visible/multi-window。拖动 divider 后 News 上边界移至 y=1667，Aggregate 窗高从 1417px 增至 1653px，两任务仍 visible/multi-window；恢复 divider 后 News 起始 y=1462。Aggregate 搜索、筛选与固定底栏随窗口变化正常；基线首屏未见空状态，较高窗口截图可见空状态。源码显示空状态在搜索/筛选后，工作台通过 `SingleChildScrollView` 展示内容，没有按窗口高度隐藏空状态的逻辑。这与短窗内容位于首屏以下相符。新增 [短窗 Widget 测试](../app/test/android_workspace_short_pane_test.dart)，使用 1312×1417 物理视口、DPR 2.976、约 24dp 顶部 viewPadding（状态栏近似模拟，设备实际 Flutter inset 未回读）、64dp AppBar 和 80dp NavigationBar：原有场景使用默认 localDesktop features，确认“添加 CLI”从视口外滚入并可点击；新增 HTTP-only 场景传入 `RuntimeFeatures.httpOnly`，断言精确文案“还没有连接。添加第一个 HTTP MCP，功能会出现在这里。”，上滑后“添加 HTTP MCP”进入视口且点击回调为 `ConnectionKind.mcpHttp`。在项目 `AggregateTheme` 下，同一测试文件定向运行 3/3 通过。1653px 窗高用例从 offset=0 开始，加入约24dp顶部 inset 模拟后仍只部分显示 HTTP-only 空状态文案、下缘超出；实际设备 inset 未回读，Widget 结果不解释 resize 截图中的完整文案。该结果验证 Flutter 布局和滚动区域可达。随后复核本线程原始执行日志：2026-12-02 17:59:49 CST 的 `adb shell input swipe 656 1120 656 500 650` 退出码为 0，17:59:50 截图命令也退出码为 0；18:00:02 的反向 `656 500 → 656 1120` 手势与 18:00:03 截图命令同样退出码为 0。两张 1312×1417 裁剪图已视觉复核：第一张显示搜索/标题滚出首屏、HTTP-only 空状态文案和按钮在固定底栏上方；第二张显示工作台回到顶部。按钮未点击，未修改连接数据或系统设置。此前“正确手势因 ADB 断连未执行”的结论与本线程原始命令记录冲突，原始记录证明该具体上滑和回顶确已执行；这关闭短窗真机滚动/空状态可达子项，但不证明按钮点击，也不把截图差异单独归因于 divider resize。A7.6 总体验收仍未完成，production WSS Host 错误矩阵仍开放。基线截图与 resize 截图保存在本机 `/private/tmp/aggregate-a7-current-screen.png`、`/private/tmp/aggregate-a7-resized.png`；它们包含下半窗的另一应用界面，未加入仓库。

### A8.1 稳定性与迁移验收（2026-11-14）

- 运行公共契约/领域/连接器/Runtime 测试 15 项、Flutter Widget 测试 189 项；`flutter analyze --no-pub` 与共享层边界检查通过。Dart tracked-source 格式检查通过。`tool/check.sh` 的合并格式命令还会扫描当前工作树里未提交的 `glass_theme_switch.dart`、`theme_switch_simulation.dart`，它们有 formatter 差异；因此其余门禁独立执行，未格式化或纳入本次提交的主题工作文件。
- `flutter build apk --debug --target-platform android-arm64 --no-pub --build-number=9` 产出 arm64 APK（versionCode 9、versionName 0.3.7）；`zipalign -c -P 16 4` 通过。macOS Debug app 构建成功。Build Tools 36.0.0。16 KB 静态对齐只覆盖 APK 内 `.so` 的 ZIP 布局检查，不作为 16 KB 系统运行证明。
- LGE AN10 / Android 15 / API 35 / arm64 / 4 KB：已安装 versionCode 8 后用 versionCode 9 覆盖安装，Android Package Manager `Success`，`MainActivity` 冷启动成功；应用配置文件哈希在升级前后相同。随后对连接配置缺少 `executionTarget` 的旧格式 `mcpHttp` 样本冷启动应用，连接页显示该记录且没有 AndroidRuntime 崩溃；契约单测确认旧记录目标默认为此设备。样本使用本机拒绝连接端口，不含 token/密钥，验收后再次 `pm clear` 并冷启动，确认样本被清除、主 Activity resumed。设备原有 Host 列表为 0，因此未迁移真实配对或用户连接；重启验证针对应用进程，未重启整台手机。
- 不使用模拟器。无 16 KB 页真机；未验证 production WSS、真实 Host 撤销、真实 NCM 账号或应用升级后的凭证恢复。测试样本已清除，Android 应用处于空配置首次启动状态。

### A8.2 运行稳定性与页大小验收（2026-11-14）

- 当前工作树全量 Flutter 测试 196 项通过（新增主题实验测试也包含在内）；`flutter analyze --no-pub`、公共层边界、tracked-source Dart 格式、`git diff --check` 通过；Android arm64 与 macOS Debug 构建成功。A8.1 的合并 `tool/check.sh` 格式步骤仍会扫描未提交主题文件并报告格式差异，其他门禁已独立通过；没有格式化或提交这些工作区主题文件。
- 普通 Aggregate APK 只包含 `arm64-v8a`；Android NDK 28.2.13676358 抽出的 7 个 `.so`，以及仅 Debug 固定 Node 探针 APK 抽出的 10 个 `.so`，各自 `PT_LOAD` 对齐均至少 16 KB、offset/virtual-address 页内余数一致；所有 GNU_RELRO 边界符合 16 KB 规则；两种 APK 均通过 Build Tools 36.0.0 `zipalign -c -P 16 4`。普通 APK 不含 `libnode.so`/Node JNI 桥。Android 官方指南要求同时检查 ELF `LOAD`/RELRO 与 APK 中原生库 ZIP 对齐，[指南](https://developer.android.com/guide/practices/page-sizes)。
- LGE AN10 / Android 15 / API 35 / arm64 的实际 `getconf PAGE_SIZE` 为 4096。没有 16 KB 设备，故 ELF/RELRO/ZIP 静态通过不表示 16 KB 系统启动或运行通过；没有构建 32 位或 x86 产品 ABI。
- 真机 Node Debug 探针仅运行固定 `a3-fixed` 入口：普通包“探针不可用”通过；启用探针后，固定脚本正常调用/事件、异常、取消、运行中 crash 后 `outcomeUnknown` 与下一代恢复、20 次连续新代际调用均通过。70 秒请求在 JS ready 后退到 HOME，等待 60 秒再回前台，原请求成功完成；完成后未发现遗留 Aggregate/`:node` 进程。此探针仍明确为 `npm=false`、`cli=false`、`profiles=false`，不代表产品包开放 Node/npm/任意 CLI。
- 真机 Wi‑Fi 开/关专项使用 Mac 同网段的临时本机 MCP 服务（无用户凭证）：关 Wi‑Fi 后已保存连接刷新为不可用，恢复 Wi‑Fi 后连接重新 ready 并再次调用成功。另 4 项 Android HTTP MCP 真机集成测试通过：凭证安全存储往返/删除且 Token 不进入 JSON、取消后的结果未知、401 脱敏、静默服务超时和测试后移除临时连接。测试运行器卸载了临时包；随后普通 `versionCode=10` arm64 APK 已安装、清数据并启动，Wi‑Fi 恢复开启。
- Host 退出、远端终端清理、设备撤销和权限撤销由 Android 配对/Host WSS 运行时测试覆盖，未在实体设备配对生产 Mac Host；大结果折叠/展开由 Android 调用页 Widget 测试覆盖。Node 后台样本最长 70 秒、重复 20 次，不等于长时数小时或真实 LMK 压力；无 production WSS/NCM 账号，也未做 16 KB 系统运行验收。

### A8.3 草稿、授权和 profile 清理验收（2026-11-14）

- 检查锁定的 `file_selector_android 0.5.2+11` 后发现，Android 通用文件选择插件会把 `content://` 文档复制到应用 cache 再返回 `XFile`；原来的 Host 私钥字段读取完成后未清理这份副本。Android Host 文件内容字段现改用 Flutter 调用的窄原生通道：系统 `ACTION_OPEN_DOCUMENT` 结果直接经 `ContentResolver` 流式读取到最多 32 KiB 的内存缓冲区，不申请持久 URI grant、不落盘、不保留 URI；读失败时仅返回脱敏错误。Secret 输入在测试成功或向导关闭时清空。其他平台继续走原有 `file_selector` 路径。
- 草稿与副作用：Android HTTP 草稿过期、后台、运行时重开后不可保存；重复保存只保存一次，第二次失败；保存中丢弃回滚凭证。另在真机建立含测试 Token 的未保存 MCP 草稿后执行 `am force-stop`；强停后的 app 私有 `files/` 仅有验收 marker 和 Flutter 安装标记，没有 `connections.json` 或 connector profile 文件。Android Host 撤权 Runtime 测试显示远端连接仍标记 Host 执行目标、状态为认证失效、调用失败且不会调用本机 Runtime；Mac Pairing Authority/WSS 撤销测试覆盖 grant 清除与活动会话失效。
- profile/凭证边界：Android `testConnectionSetup` 拒绝非设备执行目标和任意 `profileId`，失败不创建连接 JSON、凭证或 profile 目录；Mac NCM Runtime 测试覆盖丢弃临时 profile、仅保存已测试配置、连接删除后递归 profile 目录清理及私钥临时文件不落盘。Android HTTP 真机用例覆盖 Token 安全存储/删除，启动时孤立凭证清理仍由 Android Runtime 测试覆盖。
- LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 真机通过系统文档选择器选择无敏感测试文件；Integration Test 收到字节内容，随后扫描 Aggregate app cache 未发现测试文本。测试文件已从 Downloads 删除；A8.3 后普通 versionCode 11、targetSdk 36 APK 重新安装、清数据并启动，Activity 回到前台，未见 AndroidRuntime/Flutter 崩溃日志。文件选择在读取结束后立即丢弃 URI；本轮没有模拟外部 provider 主动撤销读取期间授权，应用也不会保留该授权供后续访问。
- 验证：全量 Flutter 测试 200 项、共享 contracts/domain/connectors/runtime 测试 15 项、`flutter analyze --no-pub`、公共层边界检查、`git diff --check`、Android arm64 Debug 与 macOS Debug 构建通过。A8.3 改动的 Dart 文件格式通过；全跟踪文件格式检查仍报告既有 `app/integration_test/android_node_probe_test.dart` 有 formatter 差异，工作树另有未提交主题切换文件会阻挡整合格式门禁；均未纳入或格式化用户主题修改。受控进程终止测试由 ADB 强停，Flutter 集成测试框架因此报告测试未完成；强停前 marker 确认草稿已经测试，强停后检查应用私有文件目录通过。
- 范围限制：没有在本阶段连接 production Mac Host；撤权跨端行为由 Host 协议/WSS 测试和 Android Runtime fake 覆盖。真机有 4 KB 页，未有 16 KB 设备；未据此声称 16 KB 系统运行通过。内存中的 Dart 字符串不做底层 RAM 擦除保证，验收针对的是文件/凭证/URI 持久化与逻辑生命周期。

### 2026-11-19 TalkBack 实体设备可用性复核

- LGE AN10 / Android 15 / API 35 / arm64 真机用户 0 未安装 TalkBack；`enabled_accessibility_services=null`、`accessibility_enabled=0`，系统字体比例为 `1.0`。
- 打开 TalkBack 官方商店入口后，Honor App Market 显示“暂不提供下载，敬请期待”；指定 Google Play 后，商店要求登录 Google 账号才能继续。未登录、安装或变更无障碍设置。
- 已恢复测试前的前台应用。Flutter 语义树与触控目标的自动化/界面检查仍有效，但没有实体屏幕阅读器朗读验收；A7.6 因此保持未完全验收。

### 2026-11-19 当前安装包前台界面冒烟复核

- 设备：LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 页。未重装应用；检查的是设备上原有的 `io.github.guog962464.aggregate`，`versionCode=8`、`versionName=0.3.7`。冷启动进入 `MainActivity` 后进程保持存活，工作台与四项导航可见。
- 从连接页打开两步式连接向导：第一步只列出本机 HTTP MCP（当前没有已配对 Host）；第二步显示执行设备、HTTP MCP 适配器、名称/URL/Bearer Token 字段及测试/保存操作。没有填写 URL/Token，也没有执行测试或保存。
- 聚焦名称字段打开系统 IME 后，测试/保存按钮仍位于键盘上方，一级底部导航已隐藏；截图见[连接表单](screenshots/android-a7.6/08-current-setup-form-smoke.png)和[输入法打开时](screenshots/android-a7.6/09-current-setup-ime-smoke.png)。临时名称输入随关闭向导丢弃；连接列表仍显示空状态。
- 检查后将原 `hg.zp.mengnews/...LoginPasswordActivity` 任务恢复到前台，并 force-stop Aggregate；读回该前台 Activity 仍在顶层、Aggregate 无运行 PID、安装包保留。没有启动或安装 testnode。
- UIAutomator 输出将空输入框表示为 `EditText` 节点，但没有在 XML 中提供字段 hint；此输出不能证明 TalkBack 实际朗读内容。设备仍无 TalkBack，实体读屏验收继续开放。本次只验证已安装包的启动、导航、连接表单和 IME 可见性，不刷新源码构建、Host/网络或 A7.6 全量矩阵结论。

### 2026-11-20 Flutter 语义与触控区域复验

- 当前工作树定向复跑 `capability_run_page_test.dart`、`music_mini_player_test.dart` 与 `glass_action_button_test.dart`：29 项通过。覆盖调用页来源/执行端/权限阅读顺序、大字号与窗口矩阵、失败恢复语义、迷你播放器控制标签及主要按钮触控尺寸。
- `flutter analyze --no-pub` 通过（No issues found）。本轮只验证，不修改应用代码；全量 Flutter 测试和 Android/macOS 构建未重跑。
- Android 用户 0 当前 `enabled_accessibility_services=null`、`accessibility_enabled=0`；设备装有荣耀读屏 `com.bjbyhd.screenreader_hihonor`，但未启用，TalkBack 仍未安装。没有变更无障碍服务设置，因此本节不代表实体语音朗读验收，A7.6 继续开放。


### A7.6 验收范围更新（2026-11-20）

用户决定本项目不开展无障碍专项测试；实体 TalkBack/屏幕朗读与相关专项矩阵不再是 A7.6 或 A8 发布门槛。已有 Flutter 语义实现及历史自动化结果保持原样，不将其表述为本次实体读屏验收。


### 2026-12-02 Android 多窗口真机尝试（未验收）

- 设备：LGE AN10 / Android 15 / API 35 / arm64。`adb shell am supports-split-screen-multi-window` 返回 `true`，但这只表明系统接口报告支持多窗口。设备 PackageManager 将已安装的 Aggregate 标记为 `PRIVATE_FLAG_ACTIVITIES_RESIZE_MODE_RESIZEABLE_VIA_SDK_VERSION`，并列出 `resizeable` screen support；这不代表运行时已进入可见分屏。Recents 中 Aggregate 卡片的入口标注为“点击启动悬浮窗”；该入口可打开自由窗。此前 ActivityTaskManager 同时记录过 mode 3 和 bounds `[138,578][1449,2718]`，超出当时 1312 px 的屏幕右边界，约为 `w441dp × h719dp`。AOSP 将 `WINDOWING_MODE_SPLIT_SCREEN_PRIMARY` 定义为 3，表示驱动分屏模式的主容器（[WindowConfiguration.java](https://android.googlesource.com/platform/frameworks/base/+/android10-release/core/java/android/app/WindowConfiguration.java#86)）。因此该日志说明系统曾报告主分屏窗格，但没有形成可见且稳定的双应用会话。Aggregate 短暂显示 splash 后约 1.8 秒回到启动器；没有稳定可见的应用 UI，也没有观察到应用崩溃。
- 后续按 [HONOR MagicOS 9 智慧多窗指南](https://www.honor.com/cn/support/content/zh-cn15869119/) 的全屏底部手势和智慧多窗应用栏入口复试；Recents 自由窗、Recents 卡片上拖至顶部、底边上滑和侧边内滑均未形成双应用分屏。底部左侧边缘内滑本次打开 HONOR 服务中心推荐页（`com.hihonor.servicecenter/.com.hihonor.servicecardcenter.activity.LauncherActivity`），没有触碰推荐内容，也未进入分屏。用 `am start --windowingMode 3` 强制启动时，MagicOS ActivityTaskManager 抛出 `ClassCastException: HwActivityRecord cannot be cast to Task`；这是系统启动路径异常，不能归因于 Aggregate，也不构成分屏验收。900 dp 双栏 Widget 覆盖不能替代系统分屏实机验收；A7.6 计划中的分屏条件仍缺少真机证据。
- 本次只读查看过相关设置，并在系统设置中搜索 `multiwindow`（无匹配结果）；设备的无障碍设置页未找到“智慧多窗”项目。HONOR 指南要求在“设置 > 辅助功能 > 智慧多窗”确认智慧多窗应用栏开启；当前设备上该前置开关状态未确认。设备 Settings 注册了 `android.settings.MAGICWINDOW_SETTINGS`，但 ADB 直接启动被 `hihonor.android.permission.HW_SIGNATURE_OR_SYSTEM` 拒绝；没有尝试绕过此系统权限。`multiwindow_mode_settings` 和 `fingersense_multiwindow_enabled` 当前值均为 `1`，但其语义未核实。未改系统显示设置、权限、应用数据或安装包。操作结束后恢复原新闻 App `FirstOpenAppWebActivity`（原 task 47386）为前台。该次检查没有对 Aggregate 的真实分屏布局或尺寸变化作出通过/缺陷结论；后续已恢复稳定双应用分屏并完成 divider resize 和短窗滚动补验，当前结果见下文。

### 2026-12-02 A7.6 短窗手势恢复尝试（早期未验收）

- ADB 恢复后只读确认 LGE AN10 / Android 15 / API 35，屏幕 1312×2848，物理 density 560、当前 override 476；起始前台为 HONOR 桌面。点击桌面 Aggregate 图标启动 `MainActivity` 后，空工作台全屏显示。
- `KEYCODE_APP_SWITCH` 打开了最近任务页并显示 Aggregate 卡片；卡片标题旁的窗口按钮未点击，避免重复进入已记录的悬浮窗路径。底部手势回到桌面。随后在已确认的全屏 Aggregate 页面从右边缘向内滑一次，未出现智慧多窗应用栏或另一应用选择器，Aggregate 仍是全屏；没有建立稳定分屏，也没有实际测试短窗内容区滚动。
- 通过 Home 键将前台恢复到原 HONOR 桌面。没有打开新闻 App，没有改系统设置、权限、应用数据或安装包；没有启动 NodeProbe/testnode，也没有观察到崩溃。临时截图 `/private/tmp/aggregate-a7-before-resume.png`、`/private/tmp/aggregate-a7-app-fullscreen.png`、`/private/tmp/aggregate-a7-overview.png`、`/private/tmp/aggregate-a7-right-edge-isolated.png` 未入库。当时短窗实机滑动与空状态操作可达性仍待补验；后续稳定分屏结果见下节。

### 2026-12-02 A7.6 短窗滚动记录更正（当时判为待补验；后续由原始执行日志复核）

- 本段记录当时的中间更正判断，后由原始执行日志复核：此前一次 `adb shell input` 返回 `no devices/emulators found`，据此误判指定坐标手势未执行；但当前线程 2026-12-02 17:59:49 的工具记录明确显示 `(656,1120)→(656,500)` 手势退出码 0，18:00:02 的反向回顶也退出码 0，前后截图命令均退出码 0。此前两次从 y=1250/1300 固定导航栏起点发出的手势仍不作为内容滚动证据。故指定短窗滚动/回顶子项已由原始命令与裁剪图确认通过；按钮未点击。相关 Widget 3/3、截图哈希、截图内容与 A7.6 总体仍开放的边界见本页末尾的 2026-12-03 执行日志复核。

### 2026-12-02 A7.6 晚间 Host 离线场景前置状态

- 晚间只读检查普通 Aggregate 包的“连接”页，界面显示“还没有连接。添加一个连接开始使用。”；设置页未见 Host 记录入口。未新建连接、配对或改动设备/应用状态，之后已回到工作台。连接页截图见 [晚间空状态](screenshots/android-a7.6/10-evening-empty-connections.png)。
- 随后对普通包做了不启动应用的只读 app-private 核查：当前顶层 Activity 仍是另一项目的新闻详情页；files/hosts.json 存在，schemaVersion 1、1 条 Host 记录，结构字段符合当前配对模型校验；files/connections.json 不存在。Host ID、证书指纹和 endpoint 值均未显示。Android 当前实现分别从这两个文件加载 Host 元数据和工作台连接，因此“连接”页为空不能推导出 Host 注册表为空。
- 当前安装 APK 的 Flutter kernel 中能找到 AndroidHostSettingsPanel 与已保存 Host 的 UI 字符串；当前源码也由 main.dart 提供此 panel，SettingsPage 将平台面板放在标准设置页“数据与隐私”区块之后。先前设置截图只观察到外观和快捷操作，未滚动到底部，因此不能据此说产品包缺少 Host 面板。A5 记录包含 APK 字符串检查与当前源码 Debug 构建哈希。
- 没有切回 Aggregate 验证磁盘里的 Host 记录是否在面板显示、没有发起连接，也没有观察 Host 离线错误 UI；当时手机前台仍为另一项目的新闻详情页。A7.6 production Host 错误态及截图仍未验收。

### 2026-12-02 18:48 A7.6 调用页 Widget 回归复核

- 在提交 `ed2448eb6067ef71b7478bae2b8243dfc0103653` 上运行 `flutter test --no-pub --reporter expanded test/capability_run_page_test.dart --plain-name 'invalid token, offline Host, and unavailable Node show recovery'`，目标错误恢复用例 1/1 通过；随后整份调用页文件 10/10 通过，其中 9 项为运行页、键盘、目标及错误恢复回归。
- 整份文件还包含 `mobile themes keep body text at accessible contrast` 对比度测试；该用例属于无障碍专项，因整文件运行被意外一并执行。按用户 2026-11-20 决定，无障碍专项不属于本版本验收；此用例结果不计入验收证据，后续不再运行无障碍专项测试。
- 这只是 Flutter Widget 测试，不能替代 Android production WSS Host 端到端错误状态或实机截图。A7.6 总体验收仍开放。未改源码、未操作手机/ADB、Host、LAN 或 Keychain；工作树中原有无关改动未纳入。

### 2026-12-02 A7.6 普通包已保存 Host 离线卡片真机回读

- LGE AN10 / Android 15 / API 35 上打开已安装普通 Aggregate 包的“设置 → Mac Host”；“已保存的 Mac”实际渲染“这台手机”与“离线 · 1 个局域网地址”。打开卡片菜单可见“连接 Mac Host”，但未选择或连接。截图：[普通包已保存 Host 离线卡片](screenshots/android-a5/host-card-offline-2026-12-02.png)。
- 前后 `files/hosts.json` SHA-256 保持 `e720acb5d1c8d32f3756e8aea5c7f21e9e17ac91fba942e80c93d98c582d0045`；`connections.json` 仍缺失。用户原前台 `com.cbdn.news/...FirstOpenAppWebActivity` / task 47386 已恢复。无配对、RPC、Keychain 或无障碍测试。
- 该项关闭“普通包从当前 app-private Host registry 水合并显示离线卡片”的实机子项；不等于真实 Host/WSS 失败恢复，也不覆盖 A7.6 要求的错误 Token、Node 不可用和完整分屏矩阵。A7.6 总体仍未验收。

### 2026-12-02 A7.6 普通包 Host 离线错误态真机补验

- 在 4 KB LGE AN10 / Android 15 / API 35 上更新安装当前源码 Debug APK，既有 `hosts.json` 数据保留。Mac `47321` 无 listener 时，从已保存 Host 卡片选择“连接 Mac Host”，实际 UI 显示“找不到 Mac Host，请确认两台设备在同一局域网并且 Host 正在运行。”，Host 卡片仍为离线，应用保持正常运行。
- 操作时的 UI hierarchy 确认菜单来自“已保存的 Mac”卡片；源码 `PopupMenuButton` 的 `connect` 分支调用 `_connect(host)`。错误通过面板共享 `_error` 显示在邀请表单后、保存列表前；截图记录的是操作后的错误与离线卡片同屏状态。
- 截图：[Host 不可达错误态](screenshots/android-a5/host-offline-error-2026-12-02.png)，1312×2848，SHA-256 `327ca981b3e9eb51341546300a4a3ec968f6e907da3e58cfae36ce55b893a266`。`hosts.json` 前后哈希不变；无配对、RPC 或数据/设置更改，结束后 News task 47386 恢复前台。
- 这关闭的是 Debug 普通包、全屏、无 Mac listener 时的单个离线错误 UI 实机子项；没有连接 production Host，也未覆盖错误 Token、Node 不可用、浅/深色主题、横屏及分屏完整任务。A7.6 总体验收仍开放；没有 16 KB 真机，无障碍专项不在本版本范围。

### 2026-12-02 A7.6 当前 HEAD 离线 Widget 回归

- 在当前 HEAD `d36571cffd1c29db6aecae245a52c248363003fd` 分别运行 `flutter test --no-pub`：调用页“invalid token, offline Host, and unavailable Node show recovery”目标用例 1/1；已保存离线 Host 卡片且不尝试连接 1/1；`connection_diagnostic_test.dart` 1/1；`android_workspace_short_pane_test.dart` 1/1，四条命令共 4/4 测试通过。
- 这些用例使用合成 Runtime 事件、fake Host manager、本地诊断输入及 `Ui6InspectionRuntime`。它们更新了当前 checkout 的错误文案/短窗 Widget 回归证据，不是 Android production WSS Host 的无效 Token、断连或 Node 缺失端到端验证。运行时使用 `--no-pub`，没有执行依赖解析；工作区原有 `pubspec.lock` 改动未修改或纳入提交。
- 只运行了目标用例，没有执行调用页文件中的对比度用例或其他无障碍专项；没有访问设备、ADB、Host、LAN、Keychain 或 Keystore。A7.6 总体验收仍开放，production WSS 错误情景的实机证据仍缺。

### 2026-12-03 A7.6 分屏入口复试

- 按授权复试分屏时，智慧多窗应用栏已处于开启状态。仅尝试最近任务中的“启动悬浮窗”入口并将自由窗标题栏拖向上半屏；窗口仍为 freeform，未建立双应用分屏。随后最大化恢复 Aggregate task 47418 为全屏并释放设备；没有确认 News 协议或修改设置、应用数据。A7.6 总体验收仍开放，短窗真机滚动及 production WSS Host 下错误 Token、Host 离线、Node 不可用等端到端场景仍待设备验证与截图。

### 2026-12-03 A7.6 短窗系统状态栏 frame 校准

- 只读 Android `dumpsys activity activities` 回报 `InsetsSource type=statusBars frame=[0,0][1312,141]`，同时 display cutout frame 高度为 141px；本机 display density 为 476 / DPR 2.976，141px 折算约 47.38dp。此前短窗 Widget 用 24dp（约 71px）作为状态栏近似，低于该 OS 报告 frame。
- `android_workspace_short_pane_test.dart` 现将 `FakeViewPadding.top` 设为 141 物理像素；这是按 Android 系统 frame 校准的 Widget 输入，不等同于读取产品 Flutter `MediaQuery.fromView` 的实际 inset。旧 24dp 运行记录保留为历史，不再作为当前模拟值。
- 校准后短窗测试 3/3 通过：CLI 与 HTTP-only 空状态操作可通过滚动进入视口并触发对应回调；1653px 窗高从 offset 0 时空状态文案与 viewport 相交但下缘仍在 viewport 外。`dart format` 为 0 changed，定向 `dart analyze` 无问题。
- 本轮设备查询与截图只读；Aggregate task 47418 仍为全屏 Host 邀请/离线页，未进入稳定分屏或发送输入。状态栏 OS frame 已知，但 Flutter 实际 `MediaQuery` inset、真机短窗滚动及 A7.6 production Host 错误矩阵仍未验收。

### 2026-12-03 A7.6 MagicOS 底边分屏入口单次尝试

- 只读确认 LGE-AN10 在线且 Aggregate「设置」页全屏后，执行一次 `adb shell input swipe 656 2828 656 1450 450`。手势后回到 HONOR Launcher，没有出现半分屏提示，也没有选择/启动第二个应用；设备留在桌面并停止操作。
- HONOR MagicOS 9 官方指南说明需从底边滑至分屏提示图标后抬手进入半分屏，再选择另一个支持分屏的应用。此次中心轨迹没有记录到提示图标的准确位置，因此只能记为“本次手势未建立分屏”，不能据此断言设备或应用不支持分屏。详见[官方智慧多窗指南](https://www.honor.com/cn/support/content/zh-cn15872561/)。
- 前后截图留在本机临时目录 `/private/tmp/aggregate-a7-bottom-entry-before.png` 与 `/private/tmp/aggregate-a7-bottom-entry-after.png`，未纳入仓库。未触碰 News 首次使用协议、未修改系统设置或应用数据。A7.6 总体验收、稳定分屏内短窗真机滚动及 production WSS Host 错误矩阵仍开放。

### 2026-12-03 A7.6 MagicOS 左侧多窗栏入口单次尝试

- 在 LGE-AN10 / Android 15 / API 35 上只读确认 Aggregate task `47418` 全屏、前台位于“功能”页；执行一次左侧慢速内滑 `adb shell input touchscreen swipe 2 1420 210 1420 1200`。屏幕仍显示 Aggregate 工作台，task 保持 `visible=true, mode=fullscreen`，未出现智慧多窗应用栏或第二任务。截图 `/private/tmp/aggregate-a76-multiwindow-dock.png`（1312×2848，SHA-256 `6a23de79fafebce5ca4b3fff5be6833bf3af00f76a0725d5001f474e03fb2a4c`）只保留在本机临时目录。
- HONOR [MagicOS 智慧多窗指南](https://www.honor.com/cn/support/content/zh-cn15869119/)描述从侧边内滑并停留以打开应用栏。本次 ADB 慢速滑动没有单独的终点驻留，因此只记录为“这次左侧入口尝试未打开应用栏”，不能据此认定设备或应用不支持分屏，也不声称完整复现了官方长停留手势。
- 随后停止设备输入；未启动第二应用、触碰 News 协议、修改设置/应用数据或访问 Host/Keystore。A7.6 稳定分屏中的短窗真机滚动，以及 production WSS Host 错误矩阵仍未验收。

### 2026-12-03 A7.6 底边短程停留进入最近任务

- LGE-AN10 / Android 15 / API 35 / 1312×2848、476 dpi 在线；开始时 Aggregate task `47418` 在“功能”页全屏前台。只执行一次短程底边事件：`DOWN(656,2835) → MOVE(656,2580)`，保持约 700ms 后 `UP`。系统转入 HONOR 最近任务卡片视图，显示多个 Aggregate 预览卡；未出现可确认的分屏提示或稳定双应用窗口。未点顶部窗口图标或任何卡片，因此不将图标判成分屏入口。
- 按 BACK 后回到 HONOR Launcher；随后显式将原 `io.github.guog962464.aggregate/.MainActivity` task `47418` 置前，并只读确认 `topResumedActivity` 为该 Aggregate activity，恢复到原功能页。未启动第二应用、清任务、触碰 News 协议、修改设置/应用数据或访问 Host/Keychain。设备随后释放。
- 截图 `/private/tmp/aggregate-a76-bottom-short-hold-20261203.png`（1312×2848，SHA-256 `b9135b911f2d5895c02448602834fe58c304881c2dc0367377ac31146e297e69`）保存为本地证据，画面含最近任务中的其他应用预览，因此未提交至仓库。此前全屏截图 `/private/tmp/aggregate-a76-preflight-20261203.png` 只用于确认起始页面。此次轨迹证实短程停留会进入最近任务，不证明 MagicOS/应用不支持分屏；底边提示图标的准确坐标仍未知。A7.6 稳定分屏内短窗滚动和 production WSS 错误 Token、Host 离线、Node 不可用情景仍未验收。

### 2026-12-03 A7.6 MagicOS 官方分屏入口适用范围复核

- 复核 HONOR [MagicOS 9 智慧多窗指南](https://www.honor.com/cn/support/content/zh-cn15881484/)：通用说明列出从全屏底边滑至分屏提示图标后抬手，再选择另一受支持应用；或从屏幕侧边内滑停顿，长按应用栏图标拖入屏幕。指南另列的应用顶部控制条路径以“屏幕展开”为前提，“上下分屏”明确为折叠屏内屏功能，不将其外推为当前 LGE-AN10 已确认可用入口。
- 结合已有实机记录：底边短程停留进入了 Recents，但没有记录到分屏提示图标的准确位置；左右侧边尝试均未显示应用栏。故只记录已观察动作和结果，不推断设备/应用不支持，也不重复相同的未命中手势。当前未找到另一条适用于该设备且尚未尝试的官方通用分屏入口；短窗真机滚动/回顶子项随后由原始执行日志确认通过，A7.6 整体验收仍需 production WSS 错误矩阵。
- 本轮仅做官方文档复核，未操作设备、ADB、Host、Keychain、设置或应用数据。

### 2026-12-03 A7.6 最近任务界面与任务切换记录

- 在 LGE-AN10 / Android 15 / API 35 上，Aggregate task `47418` 原为全屏工作台。打开最近任务后，卡片画面没有可见的“分屏”文字或明确分屏菜单项；本次未点卡片菜单或窗口图标。截图 `/private/tmp/aggregate-a7-recents.png`（SHA-256 `d9c2a5a0ae363771f6dd10c899793bd15453f59b158fcf769d7483e6be4ecd57`）留在本机临时目录，画面含相邻应用卡片预览，因此未入库。
- 点击中央 Aggregate 预览后，系统将既有 task `47414` 带到前台，原 task `47418` 仍存在但隐藏。按 `cmd activity` 帮助尝试将 `47418` 放回自身栈顶未改变前台；结束时 task `47414` 为 fullscreen/visible/top-resumed，`47418` 保留为 fullscreen/hidden。未清任务、重启应用或更改设置/应用数据，也未触碰 News 协议、Host、Keychain 或网络。
- 这次只观察了最近任务画面，没有找到已确认适用于本机的分屏菜单路径，也没有建立稳定分屏。A7.6 的短窗实机操作与 production WSS 错误矩阵仍开放；不据此推断 MagicOS 或 Aggregate 不支持分屏。

### 2026-12-03 A7.6 短窗真机滚动与回顶执行日志复核（子项通过）

- **更正此前的待验结论：**当前会话的原始 Codex 执行记录显示，2026-12-02 17:59:49 CST，稳定分屏内从 Aggregate 内容区执行 `adb shell input swipe 656 1120 656 500 650`，命令完成、退出码 0；17:59:50 截图命令 `adb exec-out screencap -p` 完成、退出码 0。2026-12-02 18:00:02 执行反向 `adb shell input swipe 656 500 656 1120 650`，退出码 0；18:00:03 回顶截图命令退出码 0。该组命令与截图属于同一会话和连续时间序列。
- 对应已归档裁剪图 [短窗空状态可达](screenshots/android-a7.6/11-short-pane-empty-state-visible.png)（1312×1417，SHA-256 `d6d57b6b68e4a6d28c81edd58dba8b8c61f1a357a3e900ee3832a312f17c97b7`）显示搜索/标题已滚出，HTTP-only 空状态文案及“添加 HTTP MCP”按钮完整位于固定导航栏上方；[回到顶部](screenshots/android-a7.6/12-short-pane-restored-to-top.png)（1312×1417，SHA-256 `4c4bfa7c9621884800799947c57de185249a76a7333646182389d05010108d40`）显示标题、搜索与筛选恢复。截图不含下方 News 画面。由命令退出状态、前后截图和时间顺序，确认短窗真机内容区滚动与回顶子项通过。此前两个从固定导航栏起点发出的 swipe 仍不作为内容区证据。
- 本次没有点击空状态按钮；所以只验内容可达，不声称按钮操作或 HTTP MCP 配置流程已在该分屏中完成。早先记载“正确坐标手势因 ADB 断连而未执行”的段落反映当时核对结果，现由本线程原始工具日志更正；独立的 ADB 断连尝试仍是另一条事实。A7.6 总体验收继续开放，production WSS 下真实错误 Token、Host 离线、Node 不可用等端到端矩阵仍未在设备完成。


### 2026-12-03 A7.6 短窗 HTTP MCP 配置流程 Widget 补验

- 在 `app/test/android_workspace_short_pane_test.dart` 增加从短窗工作台滚动入口、选择 Android 本机执行目标、填写 HTTP MCP 名称/URL、测试草稿、保存并返回连接页的 Widget 流程。测试文件 SHA-256 `08c3fce3324866fff3161f744f37656a85ff185d9443c91397cabb6233ed49d6`。
- 提交 `a11996b4d4a7c8bdcaf85f1567199303a17525e4` 的隔离 detached worktree 中，workspace 根 `pubspec.lock` SHA-256 为 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`；`PUB_HOSTED_URL=https://pub.dev flutter pub get --offline --enforce-lockfile` 成功。随后运行 `nice -n 19 flutter test --no-pub test/android_workspace_short_pane_test.dart --reporter expanded`，4/4 通过；`flutter analyze --no-pub test/android_workspace_short_pane_test.dart` 无问题。
- 配置、测试及保存都由 Widget fake/runtime manager 在进程内处理；这不连接 HTTP MCP、production WSS Host，也不证明按钮已在真实短窗设备中点击。现有短窗滚动/回顶真机子项继续由上一节原始日志与截图支持，A7.6 整体验收仍因 production WSS 下真实错误 Token、Host 离线、Node 不可用端到端矩阵未完成而开放。
- 主线提交由 `codex/a76-http-mcp-short-pane` 的单文件测试提交 cherry-pick 得到；`a11996b` 已推送并核对 GitHub/Gitee `main` ref 一致。未触碰用户未提交的 macOS UI/lock 文件，也未操作设备、ADB、Host、Keychain 或 Keystore。

### 2026-12-03 A7.6 MagicOS Launcher/Recents 分屏入口复试

- LGE-AN10 / Android 15 / API 35 / 1312×2848 / override density 476，ADB 在线。Aggregate task 全屏时，Recents 卡片窗口图标打开的是 freeform；点方框后恢复全屏。Recents 卡片长按回到 Aggregate 全屏。桌面 Aggregate 图标长按只显示“分享 / 应用信息 / 移除”，没有明确的分屏菜单项。
- `monkey` 启动的 Aggregate task `47471` 最终为 fullscreen/hidden；未清任务或 force-stop。设备焦点已回 HONOR Launcher，ADB 仍在线并释放。截图 `/private/tmp/aggregate-a76-recents-longpress-result.png` 与 `/private/tmp/aggregate-a76-launcher-longpress-result.png` 留在本机临时目录，未入库。
- 未选择 News、未触碰首次使用协议、未修改设置或应用数据，也未访问 Host/Keychain。此次仍未建立稳定双应用分屏；只记录本机入口结果，不推断 MagicOS 或 Aggregate 不支持分屏。A7.6 的 divider resize 与短窗内容滚动/回顶子项保持各自已记录状态；production WSS 错误矩阵及总体验收仍开放。

### 2026-12-03 A7.6 expired Host session 运行态覆盖

- `android_runtime_port_test.dart` 新增两个 Android Runtime fixture case：Host RPC `-32013` 在 `run.invoke` 前到达时呈现认证失效并停止订阅；在 `run.invoke` 已返回运行编号、`run.subscribe` 阶段到达时呈现“结果未知”，避免把已派发操作提示为可安全重跑。整份定向测试 9/9 通过，`flutter analyze --no-pub test/android_runtime_port_test.dart` 无问题。
- 这是 Host manager fake 驱动的 Runtime 状态机覆盖，不是生产 WSS Token/握手验证，也没有真实 Host 或截图。真实 production WSS 错误 Token、Host 离线、Node 不可用设备矩阵及 A7.6 总体验收仍开放。

### 2026-12-08 · 普通 Release 候选的 HTTP 401 与系统输入法

在 LGE-AN10（Android 15、4 KiB）安装普通包名的测试签名四个 Release 分包，设备回读 SHA-256 全部与留存分包匹配（分包对照 JSON SHA-256 `ed6e86f87bc20d22af5807198afd27da536bec06dd79e25c038b59b41b20d233`）。从产品界面进入本机 HTTP MCP 连接向导，聚焦名称时系统报告输入法已显示；截图确认测试、保存按钮完整位于键盘上方。关闭键盘后触发测试，通过临时 ADB reverse 访问宿主回环 HTTP 服务。服务实返 401，界面显示「MCP 认证失败，请检查 Bearer Token」，保存按钮 XML 属性为 `enabled=false`。未输入凭证或保存连接。测试包已卸载，临时转发与设备 XML 已清理，手机恢复桌面。

日志、界面 XML 与截图位于 `/private/tmp/aggregate-a7-release-http.FmKEoV/`。`system-ime.png` SHA-256 `08fb34ed36083e4b67b7309dcaf59e6c87b10c445cd6e540834afbc275744349`，`http-401.png` SHA-256 `109d61b75eb674a4e2721746de3006e981f8d895581547c4f59497395a9c7fda`。本轮验收范围为全屏系统键盘与回环 HTTP 设置诊断；短窗键盘组合和生产 WSS 错误矩阵仍开放。

同一候选四片再次经真机回读校验，此次用同一个产品向导先后请求 403 和 500。两条响应正文均含合成的 HTTP 401 文案，验证客户端按真实状态分类。403 显示「MCP 服务拒绝访问，请检查账号权限」，500 显示「MCP 连接失败，请检查地址、协议与服务状态」。两条均未在界面显示正文标记，保存控件均禁用。完成标记 `A7_RELEASE_HTTP_403_500_PASS`，退出 0；临时包、ADB reverse 和设备 UI XML 清理并恢复桌面。留存 `/private/tmp/aggregate-a7-release-http-errors.zUix4K/` 下的 `check.log`、两个结果 XML 与截图。此处验证向导错误提示及保存限制，底层日志泄露和生产 WSS 不在本轮证据范围。

同一 4 KiB 设备用相同测试签名四片验证本机 HTTP MCP 成功路径。宿主回环的固定测试服务通过 ADB reverse 收到 initialize、initialized 通知、tools/list 和 tools/call。产品界面完成连接测试并保存，工作台发现唯一工具 `Release Echo Fixture`，从运行页执行后显示「运行成功」与固定结果 `A7-RELEASE-HTTP-ECHO-OK`。四片安装回读哈希匹配，完成标记 `A7_RELEASE_HTTP_ECHO_PASS`，退出 0；临时连接随测试包卸载，转发与设备 UI XML 已清理，手机回到桌面。第一轮脚本定位同时命中工具与收藏控件，未执行调用；收紧对工具行的选择后完成上述闭环。证据目录 `/private/tmp/aggregate-a7-release-http-echo.Mr9pm4/`。此验收仅覆盖本机 HTTP 测试服务和该候选，生产 WSS Host 仍待验收。

同一测试签名四片在 4 KiB 真机补验保存连接的生命周期。首次保存并调用成功后，仅对测试包 force-stop，再确认冷启动。原连接无需重新填写，测试服务收到新一轮 initialize 和 tools/list；再次运行工具时收到 tools/call，界面显示预期结果。经连接详情页确认删除后再次冷启动，连接页仍为空，服务请求计数未增加。首轮脚本在「最近使用」和「全部功能」同时出现同一工具时因定位不唯一而退出；复跑明确选择「最近使用」中的工具，完成标记 `A7_RELEASE_HTTP_RESTART_DELETE_PASS`，退出 0。测试包、转发与设备 UI XML 已清理，恢复桌面。证据 `/private/tmp/aggregate-a7-release-http-restart.wJFiZI/`。本轮使用无凭证的回环 HTTP fixture，未验证生产 WSS 或设备凭证恢复。

使用同一四片 Release 候选补验带凭证连接。宿主回环服务只接受本轮随机合成的 Bearer Token；首次保存并调用通过，真机冷启动后无需重新输入即可重新握手、发现及调用工具，服务仅接受了凭证匹配的请求。删除连接并再次冷启动后无旧连接请求；以相同名称和 URL 新建且不填 Token，服务返回 401，界面提示认证失败且保存仍禁用。保留的界面 XML 和结果文本检查未发现合成值。记录 `/private/tmp/aggregate-a7-release-http-credentials.svBA2G/`，完成标记 `A7_RELEASE_HTTP_CREDENTIAL_RECOVERY_PASS`，测试包、转发和设备 UI XML 已清理。此结果证明 4 KiB 测试签名候选的凭证功能恢复以及删除后新连接未继承旧凭证；未直接读取或核验 Keystore 底层条目，生产 WSS 仍待验收。

冷启动验收的连接页显示过「远程 MCP」，同一连接的运行页却正确标为「此设备」。连接列表和详情现在明确分开显示适配器与执行位置，例如「HTTP MCP · 本机」与「HTTP MCP · Mac Host」。Android 窄屏 Widget 回归使用相同 URL、不同执行目标，分别验证列表和详情取配置的执行目标。连接管理、导航及连接向导共 33 项通过，定向分析无问题。本次标签变更尚未重新构建或安装到设备；上文真机截图仍对应原候选。

### 2026-12-09 · 新版执行位置标签的真机复验

用 `e4aadbc` 和经固定哈希校验的 Node 26.14.0 输入重建普通包名 Release APK/AAB。使用 `flutter build apk/appbundle --release --no-pub --target-platform android-arm64 --dart-define=A4_REQUIRE_ISOLATED_NPM=true`（分别调用），启用 `a3Probe`、`a4Node26Probe`、`a4NodeProductCandidate`、`a4RequireIsolatedNpm`。未签名 APK SHA-256 `8d6aa78c8167106dcdef3a6d60eb5389151d9146662263248fb8255cadd1476a`，未签名 AAB SHA-256 `c236bc34c9e9b038dda48a7b0e458616bc7dbe0ad1ad9774d4768473fcacb656`。Bundletool 1.18.3 验证通过，AAB 为 `PAGE_ALIGNMENT_16K`；经测试证书生成的四个安装分包与 APK/AAB 对照 1788 项 payload 一致，16 KiB ELF 和 ZIP 对齐检查均通过。

在 LGE-AN10 4 KiB 真机安装四片并按哈希回读，产品界面保存回环 HTTP MCP 后，连接列表显示「HTTP MCP · 本机」，详情显示「HTTP MCP · 本机 · 就绪」。完成标记 `A7_RELEASE_HTTP_EXECUTION_LABEL_PASS`，测试包、转发及临时 UI XML 已清理，手机恢复桌面。证据位于 `/private/tmp/aggregate-release-label-refresh.fSdhDu/`，分包对照 JSON SHA-256 `fe1544504978bfc5a046bf16dd6c82d3e8adff899adb8672ba849e3bd7782860`。Mac Host 标签的验收仍为 Widget 级别，生产 WSS、正式签名和 16 KiB 实机仍开放。

### 2026-12-09 · 当前短窗与输入遮挡回归

基线 4484ead，在 app 目录运行 flutter test --no-pub test/android_workspace_short_pane_test.dart test/connection_setup_dialog_test.dart test/android_mobile_navigation_test.dart --reporter expanded，33 项通过。覆盖短窗滚动、模拟键盘遮挡下的表单操作、紧凑导航及 npm 设置。日志 /private/tmp/aggregate-a7-current-short-pane.log，SHA-256 8a8ff00444f9a1728cbff47cb09ca649572d3d2231d89d51720e0ccc3517ee69。

LGE-AN10 当前仅见 Launcher 前台，系统分屏容器为空，未发设备输入。短窗真实系统键盘与正式候选的分屏表单联动仍待稳定上下分屏后验证。Widget 的模拟 viewInsets 不能作为该实机结果。

### 2026-12-09 · 普通候选分屏短窗与真实系统键盘

用户建立上下分屏后，在 LGE-AN10 实测 4096 字节页。Aggregate 上窗 [0,0–1312,1417]，另一应用下窗 [0,1431–1312,2848]。设备回读的四个分包摘要均匹配 `24425ac` 测试签名候选。

仅在 Aggregate 上窗打开本机 HTTP MCP 配置。将焦点放到 HTTP URL，系统报告 HONOR 百度输入法和 `mInputShown=true`。用 ADB 输入合成值 `invalid-url`，在键盘显示时向上滚动，底部「测试连接」仍可点击。点击后在同一短窗显示本地名称和 URL 校验，保存仍禁用，输入法仍显示。关闭表单后 `mInputShown=false`，连接列表仍为空，恢复工作台并保留分屏。未输入凭据、保存连接或发起网络请求。覆盖系统键盘显示下的字段输入、滚动、校验和关闭，未验证候选文字选择或有效连接保存。

证据目录 `/private/tmp/aggregate-24425ac-shortpane.oRdgii/`。IME 状态 SHA-256 `3271ccdfb8039b2736f16624cd9fa98f94c3b97f65c624fe13c4739d2ba95624`，校验语义摘要 `214d0a3a8404c9c19713b6f95de01bf5dff34ae52b273dc24239084c93046f98`。设备保持分屏，测试包留在设备。

同一次分屏验收补测有效连接。在 24425ac 上窗打开系统键盘填写临时回环地址，点击测试，夹具收到 `initialize`、`notifications/initialized` 和 `tools/list`。保存按钮在握手前禁用，成功后启用并可在短窗点击。保存后工作台出现夹具功能，连接页标注「HTTP MCP · 本机 · 就绪」。精确删除本轮测试连接后，空列表恢复，已回到工作台并保留原分屏。移除唯一临时 ADB 转发并停止夹具。此次未运行工具或复验生产 Host。

同目录 `loopback.log` SHA-256 `d7022f9dd553d5ddbb4f1356be302a09b9d0e0aef75d32379b45e80da46dbbb5`，`success-save.txt` 为 `aaedde582fa1cb8bac373d81535284a7345fea41cffd43f2ec71989eb9ace105`，`success-empty.txt` 为 `782585cd86a75b52c0a05269aff5455083a640a6cd5d93ebd5743fc0e1707ace`。
