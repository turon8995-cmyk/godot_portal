@tool
extends EditorNode3DGizmoPlugin
## 在选中传送门时，从门节点原点画一条箭头指向门的正面（+Z），
## 一眼就能看出门朝哪边、从哪一侧进。

const COLOR := Color(1.0, 0.36, 0.72)


func _init() -> void:
	# 参数：名字、颜色、billboard、on_top（压在所有东西上面）、use_vertex_color
	create_material("forward", COLOR, false, true, false)


func _get_gizmo_name() -> String:
	return "PortalForwardDirection"


func _has_gizmo(for_node_3d: Node3D) -> bool:
	return for_node_3d is Portal


func _redraw(gizmo: EditorNode3DGizmo) -> void:
	var portal := gizmo.get_node_3d() as Portal
	if portal == null:
		return
	gizmo.clear()

	# 只在选中的门上画，免得场景里一堆箭头
	if not (portal in EditorInterface.get_selection().get_selected_nodes()):
		return

	var length: float = maxf(portal.portal_size.y * 0.5, 0.8) + 0.35
	var spread: float = length * 0.14
	var lines := PackedVector3Array([
		Vector3.ZERO, Vector3(0, 0, length),
		# 箭头两翼
		Vector3(0, 0, length), Vector3(spread, spread, length - spread * 2.0),
		Vector3(0, 0, length), Vector3(-spread, spread, length - spread * 2.0),
		Vector3(0, 0, length), Vector3(spread, -spread, length - spread * 2.0),
		Vector3(0, 0, length), Vector3(-spread, -spread, length - spread * 2.0),
	])

	gizmo.add_lines(lines, get_material("forward", gizmo))
