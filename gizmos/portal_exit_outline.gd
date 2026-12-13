@tool
extends EditorNode3DGizmoPlugin
## 选中一扇门时，把它所有 targets（出口）的门框轮廓画出来，
## 直接看得出"这扇门通向哪里"，不用来回点节点。

const COLOR := Color(0.35, 0.72, 1.0)


func _init() -> void:
	create_material("exit_outline", COLOR, false, true, false)


func _get_gizmo_name() -> String:
	return "PortalExitOutline"


func _has_gizmo(for_node_3d: Node3D) -> bool:
	return for_node_3d is Portal


func _redraw(gizmo: EditorNode3DGizmo) -> void:
	var portal := gizmo.get_node_3d() as Portal
	if portal == null:
		return
	gizmo.clear()

	if not (portal in EditorInterface.get_selection().get_selected_nodes()):
		return

	var lines := PackedVector3Array()
	for target in portal.resolve_targets():
		var half := target.portal_size * 0.5
		var corners := [
			Vector3(-half.x, -half.y, 0.0),
			Vector3(half.x, -half.y, 0.0),
			Vector3(half.x, half.y, 0.0),
			Vector3(-half.x, half.y, 0.0),
		]
		# 门的四边形，画在出口门自己的平面上，再换算回当前门的局部坐标
		for i in 4:
			var a: Vector3 = target.to_global(corners[i])
			var b: Vector3 = target.to_global(corners[(i + 1) % 4])
			lines.append(portal.to_local(a))
			lines.append(portal.to_local(b))
		# 一小段沿出口法线的短线，表示出口正面朝向
		var center: Vector3 = target.to_global(Vector3.ZERO)
		var facing: Vector3 = target.to_global(Vector3(0, 0, 0.4))
		lines.append(portal.to_local(center))
		lines.append(portal.to_local(facing))

	if lines.is_empty():
		return
	gizmo.add_lines(lines, get_material("exit_outline", gizmo))
