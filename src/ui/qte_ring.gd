extends Control
## 可缩放的 QTE 圆环。逻辑坐标始终为控件本地坐标，窗口拉伸不会影响判定。

@export_range(5.0, 170.0, 1.0) var green_start_deg: float = 315.0
@export_range(5.0, 180.0, 1.0) var green_arc_deg: float = 70.0
@export_range(10.0, 360.0, 1.0) var swing_speed_deg: float = 150.0
@export_range(10.0, 180.0, 1.0) var swing_amplitude_deg: float = 135.0

var pointer_angle_deg: float = 0.0
var running: bool = false
var result_text: String = ""
var result_success: bool = false

var _ring_texture: Texture2D = preload("res://assets/qte/ring_base.svg")
var _pointer_texture: Texture2D = preload("res://assets/qte/pointer.svg")
var _success_texture: Texture2D = preload("res://assets/qte/result_success.svg")
var _fail_texture: Texture2D = preload("res://assets/qte/result_fail.svg")


func _ready() -> void:
	custom_minimum_size = Vector2(220, 220)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var side: float = minf(size.x, size.y)
	if side <= 0.0:
		return
	var center: Vector2 = size * 0.5
	var radius: float = side * 0.39
	var ring_rect := Rect2(center - Vector2.ONE * side * 0.45, Vector2.ONE * side * 0.9)
	draw_texture_rect(_ring_texture, ring_rect, false)
	var green_start: float = deg_to_rad(green_start_deg - 90.0)
	var green_end: float = deg_to_rad(green_start_deg + green_arc_deg - 90.0)
	draw_arc(center, radius, green_start, green_end, 48, Color("79a96b"), 14.0, true)
	draw_arc(center, radius, green_start, green_end, 48, Color("b9d79f"), 7.0, true)
	var pointer_direction := Vector2.from_angle(deg_to_rad(pointer_angle_deg - 90.0))
	var pointer_center: Vector2 = center + pointer_direction * radius
	var pointer_transform := Transform2D(deg_to_rad(pointer_angle_deg), pointer_center)
	draw_set_transform_matrix(pointer_transform)
	draw_texture_rect(_pointer_texture, Rect2(Vector2(-10, -24), Vector2(20, 36)), false)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_circle(center, 39.0, Color("fff6dc"))
	draw_arc(center, 39.0, 0.0, TAU, 48, Color("8c7953"), 2.0, true)
	if result_text != "":
		var texture: Texture2D = _success_texture if result_success else _fail_texture
		draw_texture_rect(texture, Rect2(center - Vector2.ONE * 24.0, Vector2.ONE * 48.0), false)
	else:
		draw_circle(center + Vector2(-12, -5), 3.0, Color("574c39"))
		draw_circle(center + Vector2(12, -5), 3.0, Color("574c39"))
		draw_arc(center + Vector2(0, 3), 14.0, 0.15, PI - 0.15, 20, Color("8c6948"), 2.5, true)
