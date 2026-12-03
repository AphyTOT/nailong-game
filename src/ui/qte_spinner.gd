extends Control
## 可重复点击的转圈 QTE 按钮。冷却进度和点击反馈都由代码绘制。

signal clicked

var is_available: bool = true
var cooldown_total: float = 0.55
var cooldown_left: float = 0.0
var flash_left: float = 0.0
var click_count: int = 0
var _font: SystemFont
var _hover: bool = false
var _ring_texture: Texture2D = preload("res://assets/qte/ring_base.svg")


func _ready() -> void:
	custom_minimum_size = Vector2(104, 104)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei", "PingFang SC", "Noto Sans CJK SC", "sans-serif"])
	mouse_entered.connect(func() -> void: _hover = true)
	mouse_exited.connect(func() -> void: _hover = false)


func set_state(is_ready: bool, cooldown: float, total: float, clicks: int) -> void:
	is_available = is_ready
	cooldown_left = cooldown
	cooldown_total = maxf(total, 0.01)
	click_count = clicks
	queue_redraw()


func flash_click() -> void:
	flash_left = 0.16
	queue_redraw()


func _process(delta: float) -> void:
	if flash_left > 0.0:
		flash_left = maxf(0.0, flash_left - delta)
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		clicked.emit()
		accept_event()


func _draw() -> void:
	var side: float = minf(size.x, size.y)
	if side <= 0.0:
		return
	var center: Vector2 = size * 0.5
	var radius: float = side * 0.43
	var glow := 1.0 if is_available else 0.35
	if is_available:
		draw_circle(center, radius + 5.0, Color(0.94, 0.78, 0.38, 0.16 if _hover else 0.10))
	draw_texture_rect(_ring_texture, Rect2(center - Vector2.ONE * side * 0.46, Vector2.ONE * side * 0.92), false)
	if cooldown_left > 0.0:
		var remaining_ratio: float = clampf(cooldown_left / cooldown_total, 0.0, 1.0)
		draw_arc(center, radius, -PI * 0.5, -PI * 0.5 + TAU * remaining_ratio, 42, Color(0.2, 0.22, 0.2, 0.58), 10.0, true)
	draw_arc(center, radius, 0.0, TAU, 48, Color(0.95, 0.77, 0.34, 0.45 + 0.35 * glow), 2.5, true)
	var fill := Color("f2c95c") if is_available else Color("c7c2b5")
	if flash_left > 0.0:
		fill = Color("fff1b8")
	draw_circle(center, radius * 0.72, fill)
	draw_arc(center, radius * 0.72, 0.0, TAU, 36, Color("735f38"), 2.0, true)
	var line1: String = "点击" if is_available else "冷却"
	var line2: String = "加速" if is_available else "%.1fs" % cooldown_left
	draw_string(_font, center + Vector2(-30, -2), line1, HORIZONTAL_ALIGNMENT_CENTER, 60.0, 16, Color("403d38"))
	draw_string(_font, center + Vector2(-30, 20), line2, HORIZONTAL_ALIGNMENT_CENTER, 60.0, 13, Color("6f5c35"))
	if click_count > 0:
		draw_circle(center + Vector2(radius * 0.78, -radius * 0.78), 10.0, Color("fff6dc"))
		draw_string(_font, center + Vector2(radius * 0.78 - 5, -radius * 0.78 + 5), str(click_count), HORIZONTAL_ALIGNMENT_CENTER, 10.0, 11, Color("9b7025"))
