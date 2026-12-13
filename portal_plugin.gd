@tool
extends EditorPlugin
## 传送门插件的编辑器部分。
##
## 提供两个工具栏按钮：
## - 「＋门」：在当前打开的场景根节点下新建一扇传送门，摆在编辑器视角前方，正对镜头。
## - 「门链」：把选中的多扇门连成一条链——第一个是发送方，其余是它的出口。

const PortalScript: Script = preload("res://addons/portal/src/portal.gd")
const ForwardGizmo: Script = preload("res://addons/portal/gizmos/portal_forward_direction.gd")
const ExitOutlineGizmo: Script = preload("res://addons/portal/gizmos/portal_exit_outline.gd")

var _toolbar: HBoxContainer
var _forward_gizmo: EditorNode3DGizmoPlugin
var _exit_outline_gizmo: EditorNode3DGizmoPlugin


func _enter_tree() -> void:
	_toolbar = HBoxContainer.new()
	_toolbar.name = "PortalToolbar"

	var add_button := Button.new()
	add_button.text = "＋门"
	add_button.tooltip_text = "在当前场景里新建一扇传送门（摆在视角前方）"
	add_button.pressed.connect(_on_add_pressed)
	_toolbar.add_child(add_button)

	var link_button := Button.new()
	link_button.text = "门链"
	link_button.tooltip_text = "把选中的多扇门连成链：第一个为发送方，其余为出口"
	link_button.pressed.connect(_on_link_pressed)
	_toolbar.add_child(link_button)

	add_control_to_container(EditorPlugin.CONTAINER_TOOLBAR, _toolbar)

	_forward_gizmo = ForwardGizmo.new()
	add_node_3d_gizmo_plugin(_forward_gizmo)
	_exit_outline_gizmo = ExitOutlineGizmo.new()
	add_node_3d_gizmo_plugin(_exit_outline_gizmo)


func _exit_tree() -> void:
	if is_instance_valid(_toolbar):
		remove_control_from_container(EditorPlugin.CONTAINER_TOOLBAR, _toolbar)
		_toolbar.queue_free()
		_toolbar = null
	if _forward_gizmo != null:
		remove_node_3d_gizmo_plugin(_forward_gizmo)
		_forward_gizmo = null
	if _exit_outline_gizmo != null:
		remove_node_3d_gizmo_plugin(_exit_outline_gizmo)
		_exit_outline_gizmo = null


# --------------------------------------------------------------------------

func _on_add_pressed() -> void:
	var root := get_tree().edited_scene_root
	if root == null:
		push_warning("[Portal] 请先打开一个场景")
		return

	var portal: Node = PortalScript.new()
	portal.name = "Portal"

	# 摆放：编辑器视角前方 4 米，正面朝向镜头
	var spot := Vector3(0.0, 1.3, -4.0)
	var facing := Vector3(0.0, 0.0, 1.0)
	var eye := _editor_camera_position()
	if eye != Vector3.INF:
		var forward := -_editor_camera_basis().z
		spot = eye + forward * 4.0
		facing = -forward

	var undo := get_undo_redo()
	undo.create_action("添加传送门")
	undo.add_do_method(root, "add_child", portal)
	undo.add_do_method(portal, "set_owner", root)
	undo.add_do_method(self, "_place_portal", portal, spot, facing)
	undo.add_do_method(self, "_own_all_children", portal, root)
	undo.add_do_reference(portal)
	undo.add_undo_method(root, "remove_child", portal)
	undo.commit_action()

	var selection := get_editor_interface().get_selection()
	selection.clear()
	selection.add_node(portal)


func _on_link_pressed() -> void:
	var picked: Array = []
	for node in get_editor_interface().get_selection().get_selected_nodes():
		if node != null and node.get_script() == PortalScript:
			picked.append(node)

	if picked.size() < 2:
		push_warning("[Portal] 先选中至少两扇门：第一个当发送方，其余当出口")
		return

	var head: Node = picked[0]
	var destinations: Array = picked.slice(1)
	var before: Array = (head.get("targets") as Array).duplicate()

	var undo := get_undo_redo()
	undo.create_action("连接传送门")
	undo.add_do_method(head, "set_target_nodes", destinations)
	undo.add_do_method(head, "notify_property_list_changed")
	undo.add_undo_method(head, "set_target_nodes", _paths_of(before, head))
	undo.add_undo_method(head, "notify_property_list_changed")
	undo.commit_action()


# --------------------------------------------------------------------------

## 把门摆到指定位置，+Z 朝向 facing
func _place_portal(portal: Node, spot: Vector3, facing: Vector3) -> void:
	if not (portal is Node3D):
		return
	var z := facing.normalized()
	if z == Vector3.ZERO:
		z = Vector3.FORWARD
	var up := Vector3.UP
	if absf(z.dot(up)) > 0.99:
		up = Vector3.FORWARD
	var x := up.cross(z).normalized()
	var y := z.cross(x).normalized()
	(portal as Node3D).global_transform = Transform3D(Basis(x, y, z), spot)


func _own_all_children(node: Node, scene_root: Node) -> void:
	for child in node.get_children():
		child.owner = scene_root
		_own_all_children(child, scene_root)


## Array[NodePath] → Array[Node]，给 set_target_nodes 用
func _paths_of(paths: Array, base: Node) -> Array:
	var out: Array = []
	for p in paths:
		var n := base.get_node_or_null(p)
		if n != null:
			out.append(n)
	return out


func _editor_camera_position() -> Vector3:
	var editor := get_editor_interface()
	if editor == null or not editor.has_method("get_editor_viewport_3d"):
		return Vector3.INF
	var viewport := editor.call("get_editor_viewport_3d", 0) as SubViewport
	if viewport == null:
		return Vector3.INF
	var camera := viewport.get_camera_3d()
	if camera == null:
		return Vector3.INF
	return camera.global_position


func _editor_camera_basis() -> Basis:
	var editor := get_editor_interface()
	if editor == null or not editor.has_method("get_editor_viewport_3d"):
		return Basis()
	var viewport := editor.call("get_editor_viewport_3d", 0) as SubViewport
	if viewport == null:
		return Basis()
	var camera := viewport.get_camera_3d()
	if camera == null:
		return Basis()
	return camera.global_basis
