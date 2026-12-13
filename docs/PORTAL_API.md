# Portal 插件契约（冻结版 · 实现以本文件为准）

> 本文件是关卡 / UI / 文档三方共同遵守的接口约定。改动必须同步这里。

## 节点

```gdscript
@icon("res://addons/portal/icons/icon_portal.svg")
class_name Portal
extends Node3D
```

一扇门 = 一个 `Portal` 节点，**它自己就是 `Node3D`**，所以能直接用 gizmo 拖、旋转、挂到任意父节点下跟随。
子节点由 `@tool` 脚本自建（也可以在场景里手写），结构固定：

```
Portal (Node3D)                 ← 门的位置/朝向唯一来源
├── View (SubViewport)          ← 门里看到的画面
│   └── ViewCamera (Camera3D)   ← 每帧按镜像关系驱动
└── Surface (MeshInstance3D)    ← 门面（PlaneMesh），永远贴在节点原点
```

- 门的世界变换取 **`Surface` 子节点的 `global_transform`**（`world_transform()` 会去掉缩放）。
- `Surface` 默认贴在节点原点；拖 `Portal` 节点时它跟着走（整扇门一起动），单独拖 `Surface` 也会被采用（所见即所得）。
- 门的 **+Z 方向是正面法线**（门面朝向就是门面节点的朝向）。
- 相对坐标记在"发送方"身上：`targets` 是相对本节点的 `NodePath` 列表。

## 导出属性

> 命名以 `addons/portal/src/portal.gd` 为准。`portal_size` / `rim_color` / `shape_kind` 不叫
> `size` / `color` / `shape`，是因为 `size` 会和 `SubViewport.size`（视口像素尺寸）撞名。

| 属性 | 类型 | 默认 | 说明 |
|---|---|---|---|
| `targets` | `Array[NodePath]` | `[]` | 发送目标列表（相对本节点），list，可空 |
| `mode` | `LinkMode` | `BOTH` | `BOTH` / `SEND_ONLY`（只发送）/ `RECEIVE_ONLY`（只接收） |
| `pick` | `PickMode` | `FIRST` | 多目标选择：`FIRST` / `CYCLE` / `RANDOM` / `NEAREST` |
| `shape_kind` | `ShapeKind` | `ELLIPSE` | `ELLIPSE` / `RECT` |
| `portal_size` | `Vector2` | `(1.6, 2.6)` | 门洞宽高（米）。改这个换门大小，别缩放 Surface 节点 |
| `rim_color` | `Color` | 橙红 | 门面描边与光晕 |
| `portal_frame_width` | `float` | `0.0` | 门框厚度（米）。近裁面会再往里收这个量，门嵌厚框里时填上 |
| `recursion` | `bool` | `true` | 门内能不能看到别的门。关掉则门相机剔除门面层（画面更稳，但没有套娃） |
| `render_scale` | `float` | `0.5` | 视口分辨率倍率（相对主视口） |
| `view_distance` | `float` | `60.0` | 超过此距离或不可见时停渲染 |
| `enabled` | `bool` | `true` | 整扇门开关 |

## 行为规则（已定）

1. 走进 `mode != RECEIVE_ONLY` 的门 → 传送到 `targets` 里按 `pick` 选中的门。
2. 走进 `mode == RECEIVE_ONLY` 的门，或 `targets` 里没有可用出口 → **自己传自己**（被门面顶出来，相当于单向阀）。
3. `targets` 里指向的门若 `mode == SEND_ONLY`、已 `enabled = false`、或节点不存在 → 跳过。
4. 穿门保留速度与方向（动量守恒），出门沿法线推出约 3cm。
5. 同一物体一次物理帧内最多传送 3 次，防止互发死循环。
6. 视线方向：门的视口相机 = 镜像相机，见 `docs/PORTAL_RENDER.md`。

## 公开方法

```gdscript
func world_transform() -> Transform3D              # 门面世界变换（= 节点的 global_transform 去缩放）
func can_send() -> bool                            # mode != RECEIVE_ONLY
func can_receive() -> bool                         # mode != SEND_ONLY
func peek_exit() -> Portal                         # 按 pick 规则预看这次从哪扇门出来（不推进轮询）
func resolve_targets() -> Array[Portal]            # 过滤后的可用出口
func set_target_nodes(nodes: Array) -> void        # 脚本/编辑器工具用，内部转成 NodePath
func try_cross(from: Vector3, to: Vector3, body: Node3D, support := 0.4, margin := 0.06) -> bool
		# 由玩家脚本每物理帧调用一次；内部完成检测→选出口→改 body 变换与速度。
		# from/to：身体在门法线方向上的「形状中心」本帧的起点/终点（世界坐标）。
		# support：身体沿门法线的半厚度（胶囊 = 半径 + 圆柱半高 × |轴向·法线|）。
		#          贴墙的门约 0.35，地面门约 0.875。由调用方按自己的碰撞形状算。
		# margin ：接触带余量。
		# 判定用「接触带」而不是「跨过平面」：地面/天花板上的门跨不过去（被实心地面挡住），
		# 只能靠接触判定。进入接触带的那一帧触发一次，离开再进来才算新的一次。
		# 返回 true 表示本帧发生了传送（或弹回）。
```

## 信号

```gdscript
signal teleported(body: Node3D, from_portal: Portal, to_portal: Portal)  # 本门作为入口时发
signal received(body: Node3D, from_portal: Portal)                       # 本门作为出口时发
```

## 元数据

- `body.set_meta(&"teleport_root", NodePath(".."))`：触发器不是要移动的节点本身时（比如玩家的碰撞体是子节点），
  用这个指到真正要搬的祖先节点上。

## 渲染方案（为什么这么做）

这部分是对照 [godot-portals-plugin](https://github.com/VojtaStruhar/godot-portals-plugin) 的实现校准过的：

1. **门视口关掉 tonemap**：门内画面最终会在主视口里再 tonemap 一次，不关就是两次叠加，颜色会飘。
   实测：透过门看到的白墙是 `(229,221,220)`，直接看同一面墙是 `(227,221,221)`，差 0.8%。
2. **近裁面取出口门四角投影的最短距离**，而不是"相机到出口平面的距离"。斜视、厚门框都不会穿帮。
3. **门面单独占渲染层**（`PORTAL_RENDER_LAYER`，第 20 位）。`recursion = false` 时门相机剔除这一层，
   就不会有"渲染目标自采样"；参考插件就是只做这一种（它根本没有套娃）。
4. **动态近裁 + 单面材质**：从背面看门是个洞，这正是"从门里看出去"需要的。

## 分组

所有门都加入分组 `"portal"`，玩家脚本用 `get_tree().get_nodes_in_group("portal")` 遍历。

## 目录

```
addons/portal/        插件本体（不改动，除非改接口并同步本文件）
  src/portal.gd         Portal 节点（Node3D）
  portal_plugin.gd      EditorPlugin：工具栏「＋门」「门链」
  shaders/              门面着色器
  materials/            编辑器占位材质（真实材质只在运行时生成）
assets/               美术资源（sky/ 天空盒、icon.svg）
materials/            材质库 .tres
scenes/levels/        关卡
scenes/player/        玩家
scenes/debug/         调试场景（旧场景迁移到这里）
scripts/              游戏脚本
ui/                   HUD、主题
docs/                 文档
```
