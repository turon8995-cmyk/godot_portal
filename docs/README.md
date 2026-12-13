# 传送门（Godot 4.7.1）

第一人称传送门游戏：玩家在关卡里用放置器往墙上打出一扇门，走进它就从对面的门出来，门的逻辑封装成可复用的 `addons/portal` 插件。

![门内套娃](screenshot.png)

上图是开场视角：正前方那扇门是 `PortalA`，门里能看到更小的门再套一层——这是两扇门面对面时自动出现的递归画面。

## 快速开始

- 用 Godot 4.7.1 打开本目录，F5 运行（主场景是 `res://scenes/levels/portal_test.tscn`）。
- 操作：WASD 移动 / 空格 跳跃 / Shift 加速 / 左键 放置门 / 右键 收起门 / ESC 释放或重新捕获鼠标。
- WASD、空格、Shift 对应 `project.godot` 里的输入动作 `move_forward`、`move_back`、`move_left`、`move_right`、`jump`、`sprint`；鼠标左右键和 ESC 由脚本直接处理（ESC 用的是内置的 `ui_cancel`）。

> **开发状态**：插件（`addons/portal`）、玩家（`scenes/player`）、HUD（`ui/hud.tscn`）、主关卡（`scenes/levels/portal_test.tscn`）都已入库并挂好，F5 能直接玩。插件已在 `project.godot` 的 `[editor_plugins]` 里默认启用。`scenes/debug/legacy_room.tscn` 可以单独 F6 运行，用来预览迁移过来的旧房间。

## 目录结构

| 目录 | 放什么 | 谁在用 |
| --- | --- | --- |
| `addons/portal/` | Portal 插件本体：`Portal` 节点（`src/portal.gd`）、编辑器插件、门面着色器 `shaders/portal_surface.gdshader`、门图标 | 关卡、玩家脚本（用 `"portal"` 分组遍历所有门） |
| `assets/` | 美术资源：`assets/sky/` 天空盒、`assets/icon.svg` | 关卡（天空盒）、引擎（项目图标） |
| `materials/` | 材质库 `.tres`（地板、白/深色墙板、强调色灯带） | 主关卡 |
| `scenes/levels/` | 关卡场景，主关卡 `portal_test.tscn` | 项目主场景、调试 |
| `scenes/player/` | 玩家场景 `player.tscn`（`player.gd` 控制器 + `portal_gun.gd` 放置器） | 主关卡实例化 |
| `scenes/debug/` | 调试 / 迁移场景，如 [legacy_room.tscn](../scenes/debug/legacy_room.tscn) | 开发时单独 F6 运行 |
| `scripts/player/` | 玩家脚本：`player.gd`、`portal_gun.gd` | 玩家场景 |
| `ui/` | HUD 场景 `hud.tscn`（准星、提示条、传送计数）、准星 `crosshair.gd`、主题 `main_theme.tres` | 主关卡（已接入，分组 `"hud"`） |
| `docs/` | 文档：[PORTAL_API.md](PORTAL_API.md)（插件接口契约）、本文件 | 所有人 |

## 传送门插件

一扇门 = 一个 `Portal` 节点（`class_name Portal`，**继承 `Node3D`**）。它自己就是 3D 节点，所以能用 gizmo 直接拖、旋转、挂到移动平台之类的父节点下跟随。子节点由 `@tool` 脚本自建，**不需要手写**：

| 子节点 | 类型 | 作用 |
|---|---|---|
| `View` | `SubViewport` | 门里画面的渲染目标 |
| `View/ViewCamera` | `Camera3D` | 门内虚拟相机，每帧由脚本按镜像关系驱动 |
| `Surface` | `MeshInstance3D`（`PlaneMesh`，正对 +Z） | 门面，材质采样 `View` 的纹理 |

门的**世界变换取的是 `Surface` 子节点的变换**。`Surface` 默认贴在节点原点，所以：

- **要整体移动门 → 选中 `Portal` 节点拖**（`Surface` 会自动跟着走，取景、判定、落点一起跟）
- 单独拖 `Surface` 也能动，门就摆在那里（**所见即所得**，运行时按它算）——但只微调外观时才这么做，整扇门移动请拖节点
- 挂到别的 `Node3D` 下，父节点动门就跟着动（走道里的移动平台、旋转机关都能带门）
- 要换门大小用 `portal_size`，**不要缩放节点**（缩放会被 `world_transform()` 归一掉）

### 在编辑器里加一扇门

1. 在关卡里选中想挂门的节点（通常是一个 `Node3D`，这样门会跟着父节点走）。
2. 右键 → 添加子节点 → 搜索 `Portal` → 添加（图标是插件的 `icon_portal.svg`），或者点插件工具栏的「＋门」在视角前方直接建一扇。
3. `View` / `ViewCamera` / `Surface` 会由工具脚本自动生成，不用手动创建。
4. **直接选中 `Portal` 节点**，用移动 / 旋转 gizmo 把它摆到想要的位置和朝向——门会整体跟过去。
5. 在 Inspector 里填 `targets`：把另一扇门的节点拖进数组（路径相对本节点）。两扇门要互相往返，就 A 填 B、B 填 A。要批量连成链，多选几扇门再点工具栏的「门链」。

注意：**编辑器里门只显示一块橙色占位面，不渲染门内画面**（编辑器没有主相机可镜像），要看到门里的画面必须运行项目。占位用的是 `addons/portal/materials/portal_preview.tres` 这个真实资源文件，运行时才换成脚本生成的材质，所以生成物不会被存进 `.tscn`。

选中一扇门时会看到两个 gizmo：

- **粉色箭头**：从门节点原点指向门的正面（+Z），一眼看出门朝哪边
- **蓝色轮廓**：所有 `targets`（出口）的门框位置，直接看得出"这扇门通向哪里"

### 关键属性

字段名以 `addons/portal/src/portal.gd` 的导出变量为准：

| 属性 | 类型 | 默认 | 说明 |
| --- | --- | --- | --- |
| `targets` | `Array[NodePath]` | `[]` | 发送目标列表（相对本节点），list，可以为空 |
| `mode` | `LinkMode` | `BOTH` | `BOTH` / `SEND_ONLY` / `RECEIVE_ONLY` |
| `pick` | `PickMode` | `FIRST` | 多目标时怎么选：`FIRST` / `CYCLE` / `RANDOM` / `NEAREST` |
| `shape_kind` | `ShapeKind` | `ELLIPSE` | 门洞形状：`ELLIPSE`（椭圆）/ `RECT`（矩形）。**改完立刻生效**，门面外观和穿门判定同时跟着变 |
| `portal_size` | `Vector2` | `(1.6, 2.6)` | 门洞宽高的米数。改这个控制门的大小，**别去缩放节点** |
| `rim_color` | `Color` | 橙红 `(0.91, 0.33, 0.16)` | 门面描边与光晕颜色 |
| `portal_frame_width` | `float` | `0.0` | 门框厚度（米）。门嵌在厚框里时填上，近裁面会再往里收这个量 |
| `recursion` | `bool` | `true` | 门内能不能看到别的门（套娃）。关掉 = 门相机剔除门面层，画面更稳但没有套娃 |
| `render_scale` | `float` | `0.5` | 视口分辨率倍率（相对主视口），`0.1`–`1.0` |
| `view_distance` | `float` | `60.0` | 观察者超过这个距离就停止渲染门内画面 |
| `enabled` | `bool` | `true` | 整扇门开关 |

### 三种模式（`LinkMode`）

- `BOTH`（默认）：既能发送也能接收，就是普通的双向门。
- `SEND_ONLY`：只能走进去被送走，不能作为别人的出口——`targets` 里指向它的门会被跳过。
- `RECEIVE_ONLY`：只接收不发送。走进去时没有可用出口，于是**自己传自己**（被门面顶回来），相当于一个单向阀。

### 多目标与 `pick`（`PickMode`）

`targets` 是 list，可以填多扇门。真正传送时由 `pick` 决定用哪一个：

- `FIRST`：永远用第一个可用出口。
- `CYCLE`：每传送一次换下一个。
- `RANDOM`：随机，每次传送重掷。
- `NEAREST`：可用出口里离当前相机最近的一个。

`targets` 里指向的门如果 `enabled == false`、`mode == SEND_ONLY` 或者节点已经不存在，会被跳过；全都不可用时同样退化成"自己传自己"，不会把人卡进墙里。

### 行为要点

- 穿门保留速度和方向（动量守恒，`CharacterBody3D` 的 `velocity` 一起被旋转）。
- **触发用「接触带」而不是「穿过平面」**：身体跨不过贴墙的门平面（胶囊半径 0.35），更跨不过地面上的门（被实心地面挡住）。
  所以玩家脚本用胶囊中段做探测点，并按门的法线算出身体的「半厚度」：贴墙的门约 0.35，**地面门约 0.875**。
  身体表面进入门面 `portal_touch_margin`（默认 0.06m）以内、且接触点落在门洞里就算进门；
  在接触带里待着只算一次，离开再进来才是新的一次（靠这个避免出口处被立刻再触发）。
- **没有出口时不镜像，而是弹回**：只接收的门、或 `targets` 里没有可用出口时，人会被顶回正面、速度沿门法线反射，
  身体朝向不变。早期版本在这里套用了镜像矩阵，门装在地面/天花板上会把身体**掀翻 90°**。
- 穿门后身体一定会被摆正（只保留水平朝向），地面/天花板门也一样；映射后朝向是竖直的话就退回穿门前的朝向。
- 同一物体一个物理帧内最多传送 3 次；同一个物体对同一扇门还有 0.12 秒的重复触发冷却，避免单向阀抖动和 A↔B 互发死循环。
- 所有门自动加入分组 `"portal"`，玩家脚本每物理帧拿本帧的起点→终点线段对每扇门调用一次 `try_cross()`。
- 每扇门都有 `teleported(body, from_portal, to_portal)` 信号，HUD 之类可以接来做反馈。
- 两扇门**面对面**互相指向时，走进去会从对面出来并继续朝原方向走，会不断来回穿（这是正确的传送门物理，不是 bug）——想打断就松开方向键。

完整接口（属性 / 公开方法 / 信号 / 渲染方案）见 [PORTAL_API.md](PORTAL_API.md)。

## 场景说明

### `scenes/levels/portal_test.tscn`（主关卡）

- 26×24 的房间：`CSGBox3D` 做的地板、天花板、四面墙，加一个可跳上去的高台、一道隔墙（隔出一条小走道）、三个深色木箱、一个蓝色道具和一个橙色道具、两条强调色灯带。
- 六个门节点都挂在 `Portals` 下（五扇可穿 + 一个只接收的落点）：
  - `PortalA`（橙）↔ `PortalB`（橙）：互相填 `targets`，是一对普通双向门，一扇在房间北墙、一扇在隔墙上且朝向相反。
  - `PortalC` → `PortalD` → `PortalE` → `PortalC`（蓝的 `rim_color`）：三扇门串成一条链，用来试连跳和多目标。
  - `Receiver`（绿，`mode = RECEIVE_ONLY`，**矩形门洞** `shape_kind = RECT`、`1.8×2.2`）：只接收，是放置器的默认落点；同时也是矩形门洞的示例。
- `Player` 实例出生在隔墙后面的走道里（约 `(-4, 0.1, -8.6)`），进游戏自动捕获鼠标。
- `HUD` 实例（分组 `"hud"`）：准星、底部提示条、右下角"传送 N 次"计数。它对外只有 `set_hint(text)`、`flash(color)`、`set_teleport_count(n)` 三个方法，玩家脚本和放置器通过分组找到它。

### `scenes/debug/legacy_room.tscn`（迁移过来的调试房间）

从旧的 `node_3d.tscn` 迁移而来，单独 F6 运行即可看到画面、能走能穿门。保留的东西：`WorldEnvironment`（天空盒 `assets/sky/sky_profile.png` + 辉光）、`DirectionalLight3D`、地面（`PlaneMesh` + 它下面的 `StaticBody3D` / `CollisionShape3D` 凹多边形碰撞）、两组方块墙。

原来那套内容是按一个半径 0.24 的小球角色做的，玩家（1.75m）放进去会显得房间极小、门也钻不进去，所以这次做了三个调整：

- 原有几何整体挂到 `Diorama` 节点下并放大 **3.5 倍**（原始内容一点没改，只是变大到能容纳玩家）
- 加了一对**能用的门**：`PortalA` / `PortalB` 各 1.6×2.6、`mode = BOTH`、互为 `targets`，摆在原点前后 2.5m 处面对面，玩家出生在两扇门中间
- 玩家出生点 `(0, 0.1, 0)`，F6 直接就能玩

迁移时一并删掉的东西：无效类型的 `Trail3D` 节点（项目里没有这个类，加载时会变成占位 `Node` 并报错）、半成品的传送门原型（`SubViewport` + 它下面的 `Camera3D` + 用 `ViewportTexture` 当门面的 `MeshInstance3D2`）、旧的 `CharacterBody3D` 玩家及其脚本 `character_body_3d.gd`（连 `.uid` 一起删掉了）。

### 放置器（`portal_gun.gd`）

左键从相机打一条射线：命中表面就在命中点贴一扇 `BOTH` 门，门面 +Z 对准表面法线（往墙外偏 2cm 防 z-fighting），并把 `targets` 指向场景里那扇 `RECEIVE_ONLY` 的门；右键把打出过的那扇门收掉。所以"我打的门只能进、绿色的门只能出"。

## 已知限制

- **深层套娃是近似构图**：门里看门靠"门面在别的门的视口里被画到"来递归（一扇门一个 `SubViewport`），
  第 2 层往后其实是把上一层的画面**局部放大**，不是数学正确的逐层重投影。所以深处会收敛成一团
  带门框色的漩涡。这是单视口方案的固有限制，要真递归得给每扇门开 N 层代理视口 + 相机。
  - 不想看这个伪影：把门的 `recursion` 关掉（门相机剔除门面层），画面就干净了——**参考插件
	godot-portals-plugin 干脆只做这一种，它没有套娃**。我们默认开着是为了保留"门里看门"。
- **自采样依赖引擎行为**（仅在 `recursion = true` 时）：门面会被自己的视口渲染到，等于一边写一边读
  同一张 RT。本机 Godot 4.7.1 + Vulkan 实测稳定，但换渲染后端（如 Compatibility）可能变成黑屏或噪点。
  把这个风险交给渲染层隔离得靠 `recursion = false`。
- **编辑器里不渲染门内画面**：选中门只看到一块橙色占位面（`addons/portal/materials/portal_preview.tres`），
  用来摆位置；真实材质运行时才生成。
- 门面纹理来自 `View` 的 `ViewportTexture`，分辨率和 `render_scale` 挂钩；`view_distance` 之外时停渲染。
- 穿门只对玩家（`CharacterBody3D`）和 `RigidBody3D` 做了变换+速度映射，还没做箱子压按钮之类的谜题逻辑。
- 门视口的环境是**所有门共享的一份副本**（省内存），运行中改世界环境不会同步到门里。
- 旧的 `character_body_3d.gd` 只有最基础的重力 + 移动，且没有接入传送门，已经删除；玩家以 `scenes/player/player.tscn` 为准。

## 开发注意事项

- **绝对不要用 PowerShell 重写 `project.godot`**。`Set-Content -Encoding utf8` 会写入 UTF-8 BOM（文件头 `EF BB BF`），Godot 会把首行读成 `\uFEFF; ...`，认不出 `config_version`，结果就是**项目在项目管理器里直接打不开**（已踩过一次）。要改请用编辑器，或用不带 BOM 的 UTF-8 直接写文件。
- `.godot/` 是纯缓存（已 gitignore），出问题可以整个删掉强制重建；删掉后第一次用编辑器打开会重新导入资源（几秒）。
- 如果你用 Godot 编辑器打开本项目，**不要在编辑器里手动改自动生成的内容**；编辑器保存时会用它内存里的状态重写文件。曾出现过把已删除的 `node_3d.tscn` 复活、把 `project.godot` 的 `config/features` 改回 `4.8`、并塞回 MCP 工具的 `McpInteractionServer` autoload 的情况。发现这类"幽灵文件"就先关掉对应标签页不保存、重启编辑器。
- 跑 `godot_run_project` 这类工具启动游戏时，工具会临时往 `project.godot` 写一个 `McpInteractionServer` autoload（用于游戏内调试通道）。交付/提交前检查一下有没有残留，有就删掉 `[autoload]` 段和 `autoload/` 目录。
