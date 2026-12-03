extends Control
## 屏幕空间地图浮层。小地图与全屏世界地图都不受 Camera2D 影响。

const INK := Color("403d38")
const MUTED := Color("6f706b")
const WARM := Color("fff6dc")
const NEUTRAL := Color("f3f0e9")
const T_ROAD := 1
const T_HOME := 2
const T_OFFICE := 3
const T_PARK := 4
const T_STATION := 5
const T_SHOP := 6
const T_WALL := 7
const T_EXIT := 8

var data: Dictionary = {}
var _font: SystemFont


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei", "PingFang SC", "Noto Sans CJK SC", "sans-serif"])


func sync_ui(next_data: Dictionary) -> void:
	data = next_data
	queue_redraw()


func _draw() -> void:
	if data.is_empty():
		return
	if bool(data.get("world_map_open", false)):
		_draw_world_map()
	elif bool(data.get("minimap_open", false)):
		_draw_minimap()


func _draw_minimap() -> void:
	var map: Array = data.get("map", [])
	var cols: int = int(data.get("cols", 1))
	var rows: int = int(data.get("rows", 1))
	if map.is_empty() or cols <= 0 or rows <= 0:
		return
	var panel_size := Vector2(148, 108)
	var panel_pos := Vector2(size.x - panel_size.x - 14, 28)
	draw_rect(Rect2(panel_pos - Vector2(5, 5), panel_size + Vector2(10, 10)), Color(0.12, 0.14, 0.14, 0.76))
	draw_rect(Rect2(panel_pos - Vector2(5, 5), panel_size + Vector2(10, 10)), Color(0.88, 0.78, 0.56, 0.8), false, 1.5)
	var cw := panel_size.x / float(cols)
	var ch := panel_size.y / float(rows)
	for y in rows:
		for x in cols:
			var t: int = map[y][x]
			var color := Color("68745e")
			if t == T_ROAD:
				color = Color("8f9693")
			elif t == T_HOME:
				color = Color("c6aa7b")
			elif t == T_OFFICE:
				color = Color("77898e")
			elif t == T_PARK:
				color = Color("819777")
			elif t == T_STATION:
				color = Color("9f9077")
			elif t == T_SHOP:
				color = Color("b99a70")
			elif t == T_EXIT:
				color = Color("e6c35e")
			elif t == T_WALL:
				color = Color("555b59")
			draw_rect(Rect2(panel_pos + Vector2(x * cw, y * ch), Vector2(cw + 0.4, ch + 0.4)), color)
	for point in data.get("practice_positions", []):
		_draw_map_dot(panel_pos, cw, ch, point, Color("e6a817"))
	for point in data.get("observe_positions", []):
		_draw_map_dot(panel_pos, cw, ch, point, Color("d8a73f"))
	var player_pos: Vector2 = data.get("player_pos", Vector2.ZERO)
	var tile: float = float(data.get("tile", 32))
	var player_cell := panel_pos + Vector2(player_pos.x / tile * cw, player_pos.y / tile * ch)
	draw_circle(player_cell, 3.4, Color("f2c95c"))
	draw_arc(player_cell, 4.5, 0.0, TAU, 16, Color("403d38"), 1.0)
	draw_string(_font, panel_pos + Vector2(0, -8), "小地图 · Tab", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("403d38"))


func _draw_map_dot(origin: Vector2, cw: float, ch: float, world_pos: Vector2, color: Color) -> void:
	var tile: float = float(data.get("tile", 32))
	draw_rect(Rect2(origin + Vector2(world_pos.x / tile * cw - 1.5, world_pos.y / tile * ch - 1.5), Vector2(3, 3)), color)


func _draw_world_map() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("e6e1d6"))
	draw_rect(Rect2(10, 10, size.x - 20, size.y - 20), Color("cfc8b8"), false, 2.0)
	draw_string(_font, Vector2(26, 40), "城市地图", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, INK)
	draw_string(_font, Vector2(size.x - 150, 38), "M / ESC 关闭", HORIZONTAL_ALIGNMENT_RIGHT, 126.0, 11, MUTED)
	var links: Array = data.get("links", [])
	var connections: Dictionary = data.get("connections", {})
	var anchors: Dictionary = data.get("node_anchors", {})
	var node_points := {}
	for scene in data.get("scenes", []):
		var anchor: Vector2 = anchors.get(scene.id, Vector2(0.5, 0.5))
		node_points[scene.id] = Vector2(anchor.x * size.x, anchor.y * size.y)
	for link in links:
		var a: Vector2 = node_points.get(link.a, Vector2.ZERO)
		var b: Vector2 = node_points.get(link.b, Vector2.ZERO)
		var connection: Dictionary = connections.get(link.type, {})
		var col := Color(str(connection.get("color", "8d8780")))
		if link.type == "metro" or link.type == "underpass":
			draw_dashed_line(a, b, col, 3.0, 6.0 if link.type == "metro" else 3.0)
		else:
			draw_line(a, b, col, 3.0)
	for scene in data.get("scenes", []):
		var p: Vector2 = node_points.get(scene.id, Vector2.ZERO)
		var current: bool = bool(scene.get("current", false))
		var explored: bool = bool(scene.get("explored", false))
		var card := _tilted_card(p, 116.0, 80.0)
		var shadow := PackedVector2Array()
		for point in card:
			shadow.append(point + Vector2(3, 5))
		draw_colored_polygon(shadow, Color(0.18, 0.19, 0.17, 0.14))
		if not explored:
			draw_colored_polygon(card, Color("d8d5cc"))
			draw_polyline(_closed(card), Color("aaa79e"), 1.5)
			draw_string(_font, Vector2(p.x - 10, p.y + 6), "？", HORIZONTAL_ALIGNMENT_CENTER, 20.0, 22, Color("9c9b94"))
			draw_string(_font, Vector2(p.x - 32, p.y + 26), "未探索", HORIZONTAL_ALIGNMENT_CENTER, 64.0, 10, Color("9c9b94"))
		else:
			draw_colored_polygon(card, WARM if current else NEUTRAL)
			draw_polyline(_closed(card), Color("b79b59") if current else Color("aaa79e"), 2.0)
			draw_string(_font, Vector2(p.x - 50, p.y - 14), str(scene.name), HORIZONTAL_ALIGNMENT_CENTER, 100.0, 15, INK)
			draw_string(_font, Vector2(p.x - 50, p.y + 8), "出口：" + "、".join(scene.get("exits", [])), HORIZONTAL_ALIGNMENT_CENTER, 100.0, 9, MUTED)
			if current:
				draw_string(_font, Vector2(p.x - 50, p.y + 26), "● 你在这里", HORIZONTAL_ALIGNMENT_CENTER, 100.0, 10, Color("9b7025"))
	var legend_y := size.y - 25.0
	var legend := [
		{"type": "metro", "x": 24.0},
		{"type": "bridge", "x": 170.0},
		{"type": "underpass", "x": 300.0},
		{"type": "elevator", "x": 450.0},
	]
	for item in legend:
		var connection: Dictionary = connections.get(item.type, {})
		var col := Color(str(connection.get("color", "8d8780")))
		if item.type == "metro" or item.type == "underpass":
			draw_dashed_line(Vector2(item.x, legend_y - 4), Vector2(item.x + 24, legend_y - 4), col, 3.0, 5.0)
		else:
			draw_line(Vector2(item.x, legend_y - 4), Vector2(item.x + 24, legend_y - 4), col, 3.0)
		draw_string(_font, Vector2(item.x + 30, legend_y), str(connection.get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, MUTED)
	draw_string(_font, Vector2(size.x - 150, legend_y), "灰色为未探索", HORIZONTAL_ALIGNMENT_RIGHT, 126.0, 10, Color("77766f"))


func _tilted_card(center: Vector2, width: float, height: float) -> PackedVector2Array:
	var half_w := width * 0.5
	var half_h := height * 0.5
	return PackedVector2Array([
		center + Vector2(-half_w, -half_h + 5),
		center + Vector2(half_w, -half_h),
		center + Vector2(half_w - 2, half_h),
		center + Vector2(-half_w + 2, half_h - 4),
	])


func _closed(points: PackedVector2Array) -> PackedVector2Array:
	var closed := points.duplicate()
	closed.append(points[0])
	return closed
