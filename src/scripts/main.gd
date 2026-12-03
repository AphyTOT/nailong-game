extends Node2D

# 奶龙 · 经营循环原型（Godot 4.2+）
# 核心循环：出租屋经营枢纽 → 每天一次限时探索 → 回出租屋经营 → 次日

const TILE := 32
const COLS := 20
const ROWS := 12
const W := COLS * TILE
const H := ROWS * TILE
const VIEW_H := 520
@export_range(30.0, 40.0, 1.0) var explore_limit: float = 35.0
@export_group("QTE 圆环")
@export_range(0.0, 359.0, 1.0) var qte_green_start_deg: float = 315.0
@export_range(10.0, 180.0, 1.0) var qte_green_arc_deg: float = 70.0
@export_range(30.0, 360.0, 1.0) var qte_swing_speed_deg: float = 150.0
@export_range(20.0, 180.0, 1.0) var qte_swing_amplitude_deg: float = 135.0
@export_range(0.0, 5.0, 0.5) var qte_fail_time_penalty: float = 1.0

const T_GRASS := 0
const T_ROAD := 1
const T_HOME := 2
const T_OFFICE := 3
const T_PARK := 4
const T_STATION := 5
const T_SHOP := 6
const T_WALL := 7
const T_EXIT := 8

const TEX_GRASS: Texture2D = preload("res://assets/env/tile_grass.svg")
const TEX_ROAD: Texture2D = preload("res://assets/env/tile_road.svg")
const TEX_WALL: Texture2D = preload("res://assets/env/tile_wall.svg")
const TEX_HOME: Texture2D = preload("res://assets/env/building_home.svg")
const TEX_OFFICE: Texture2D = preload("res://assets/env/building_office.svg")
const TEX_PARK: Texture2D = preload("res://assets/env/building_park.svg")
const TEX_STATION: Texture2D = preload("res://assets/env/building_station.svg")
const TEX_SHOP: Texture2D = preload("res://assets/env/building_shop.svg")
const TEX_EXIT: Texture2D = preload("res://assets/env/exit_arrow.svg")
const TEX_NAILONG: Texture2D = preload("res://assets/people/nailong_world.svg")

const PERSON_TEX := {
	"programmer": preload("res://assets/people/programmer.svg"),
	"receptionist": preload("res://assets/people/receptionist.svg"),
	"flyer_youth": preload("res://assets/people/flyer_youth.svg"),
	"commuter": preload("res://assets/people/commuter.svg"),
	"musician": preload("res://assets/people/musician.svg"),
	"fallen_elder": preload("res://assets/people/fallen_elder.svg"),
	"student": preload("res://assets/people/student.svg"),
	"solitary_elder": preload("res://assets/people/solitary_elder.svg"),
	"vendor": preload("res://assets/people/vendor.svg"),
	"intern": preload("res://assets/people/intern.svg"),
	"waiting_woman": preload("res://assets/people/waiting_woman.svg"),
	"thoughtful_youth": preload("res://assets/people/thoughtful_youth.svg"),
}
const TEX_UI_WARM: Texture2D = preload("res://assets/ui/panel_warm.svg")
const TEX_UI_NEUTRAL: Texture2D = preload("res://assets/ui/panel_neutral.svg")

var ui_font: SystemFont

# 碎片品质（品质决定创作价值，QTE 不影响）
var QUALITIES := {
	"common": {"name": "普通", "color": "9aa0a6", "value": 5},
	"rare": {"name": "稀有", "color": "e6a817", "value": 10},
	"epic": {"name": "珍贵", "color": "c060a0", "value": 18},
}

# 观察点揭示的真实情绪（仅用于观察界面文案）
var EMOTIONS := {
	"tired": {"name": "疲惫", "color": "5f9ea0"},
	"lonely": {"name": "孤独", "color": "9370db"},
	"relax": {"name": "放松", "color": "3cb371"},
}

var SCENES := [
	{"id": "home", "name": "出租屋", "theme": "home"},
	{"id": "office", "name": "写字楼", "theme": "office"},
	{"id": "station", "name": "地铁站", "theme": "station"},
	{"id": "shop", "name": "便利店", "theme": "shop"},
	{"id": "bridge", "name": "天桥", "theme": "bridge"},
]

var LINKS := [
	{"a": "home", "b": "office", "type": "elevator"},
	{"a": "office", "b": "station", "type": "metro"},
	{"a": "station", "b": "shop", "type": "metro"},
	{"a": "shop", "b": "bridge", "type": "underpass"},
	{"a": "bridge", "b": "home", "type": "bridge"},
]

var NODE_POS := {
	"home": Vector2(170, 300),
	"bridge": Vector2(92, 150),
	"office": Vector2(320, 110),
	"station": Vector2(472, 168),
	"shop": Vector2(530, 310),
}

var CONN := {
	"elevator": {"name": "电梯", "color": "9a7447"},
	"metro": {"name": "地铁线", "color": "718b96"},
	"bridge": {"name": "天桥", "color": "c2a85e"},
	"underpass": {"name": "地下通道", "color": "8d8780"},
}

var THEME_BUILD := {
	"home": {"office": 0, "park": 1, "station": 0, "shop": 0},
	"office": {"office": 3, "park": 0, "station": 0, "shop": 1},
	"station": {"office": 0, "park": 0, "station": 3, "shop": 1},
	"shop": {"office": 0, "park": 0, "station": 1, "shop": 3},
	"bridge": {"office": 0, "park": 3, "station": 0, "shop": 0},
}

# 社会实践点：具体的人或事（按场景），time=基础耗时，quality=产出碎片品质
var PRACTICES := {
	"office": [
		{"id": "programmer", "icon": "res://assets/people/programmer.svg", "name": "深夜加班的程序员", "desc": "对着屏幕叹气，键盘声在空荡的办公室里回响。", "time": 12.0, "quality": "rare"},
		{"id": "receptionist", "icon": "res://assets/people/receptionist.svg", "name": "前台强撑笑脸的接待员", "desc": "一整天没停过，笑容像贴在脸上的标签。", "time": 8.0, "quality": "common"},
	],
	"station": [
		{"id": "flyer_youth", "icon": "res://assets/people/flyer_youth.svg", "name": "发传单的年轻人", "desc": "递出去的传单，大多被随手丢掉。", "time": 6.0, "quality": "common"},
		{"id": "commuter", "icon": "res://assets/people/commuter.svg", "name": "等末班车的上班族", "desc": "盯着时刻表，眼皮直打架。", "time": 7.0, "quality": "common"},
		{"id": "musician", "icon": "res://assets/people/musician.svg", "name": "拉手风琴的街头艺人", "desc": "琴声在通道里飘着，没几个人停下。", "time": 14.0, "quality": "rare"},
	],
	"shop": [
		{"id": "fallen_elder", "icon": "res://assets/people/fallen_elder.svg", "name": "便利店门口摔倒的老人", "desc": "袋子散了一地，路人匆匆走过。", "time": 8.0, "quality": "common"},
		{"id": "student", "icon": "res://assets/people/student.svg", "name": "买泡面的学生", "desc": "一边算着零钱，一边盯着手机。", "time": 5.0, "quality": "common"},
	],
	"bridge": [
		{"id": "solitary_elder", "icon": "res://assets/people/solitary_elder.svg", "name": "天桥上发呆的独居老人", "desc": "看着车流，一直看到天黑。", "time": 13.0, "quality": "rare"},
		{"id": "vendor", "icon": "res://assets/people/vendor.svg", "name": "摆摊卖手工品的摊主", "desc": "每一件都是熬夜赶出来的。", "time": 9.0, "quality": "common"},
	],
}

# 观察点：3 张图各 1 个（具体人事，产出一次性观察记录）
var OBSERVE_POINTS := {
	"office": {"id": "intern", "icon": "res://assets/people/intern.svg", "name": "茶水间偷偷哭的实习生", "emotion": "tired", "desc": "躲在茶水间，肩膀一抖一抖。"},
	"station": {"id": "waiting_woman", "icon": "res://assets/people/waiting_woman.svg", "name": "深夜独自候车的女人", "emotion": "lonely", "desc": "抱着包，盯着漆黑的轨道。"},
	"bridge": {"id": "thoughtful_youth", "icon": "res://assets/people/thoughtful_youth.svg", "name": "望着车流发呆的年轻人", "emotion": "lonely", "desc": "站了很久，不知道在想什么。"},
}

# —— 状态 ——
var G := {}
var map: Array = []
var practice_nodes: Array = []
var observe_nodes: Array = []
var exits: Array = []
var home: Dictionary = {}
var player: Dictionary = {}
var floats: Array = []
var paused := false
var minimap := false
var world_map_open := false
var hint_text := ""
var story_text := ""
var hint_t := 0.0
var story_t := 0.0
var drag_start := Vector2.ZERO
var drag_cur := Vector2.ZERO
var target := Vector2.ZERO
var has_target := false
var rng := RandomNumberGenerator.new()

# 实践/QTE 状态
var practice_active = null
var practice_time := 0.0
var done_observes := {}
var qte_pointer_deg := 0.0
var qte_swing_direction := 1.0
var qte_resolved := false
var qte_result := ""
var qte_success := false
var qte_result_time := 0.0
var craft_use_note := false
var ui_anim := 0.0
@onready var game_ui = $UI/GameUI


func _ready() -> void:
	rng.randomize()
	ui_font = SystemFont.new()
	ui_font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei", "PingFang SC", "Noto Sans CJK SC", "sans-serif"])
	_start()


func _start() -> void:
	G = {"day": 1, "phase": "hub", "cur": "home", "explored": {"home": true}, "inv": {"common": 0, "rare": 0, "epic": 0}, "notes": 0, "money": 0, "fame": 0, "explore_time": 0.0, "completed_practices": {}}
	player = {"pos": Vector2.ZERO, "dir": "down", "collapsed": false}
	done_observes = {}
	practice_active = null
	craft_use_note = false
	_gen_scene("home")
	paused = false
	minimap = false
	world_map_open = false
	_story("第 1 天，出租屋里亮着暖黄的灯。")
	game_ui.explore_requested.connect(_start_explore)
	game_ui.craft_requested.connect(_open_craft)
	game_ui.shop_requested.connect(_open_shop)
	game_ui.craft_note_toggled.connect(func(enabled: bool) -> void: craft_use_note = enabled)
	game_ui.craft_confirmed.connect(_do_craft)
	game_ui.observe_confirmed.connect(_confirm_observe)
	game_ui.observe_closed.connect(_close_observe)
	game_ui.qte_attempted.connect(_attempt_qte)
	game_ui.returned_to_hub.connect(func() -> void: G.phase = "hub")
	_sync_ui()


# ================= 输入 =================

func _input(event: InputEvent) -> void:
	if G.phase == "hub":
		_input_hub(event)
	elif G.phase == "explore":
		_input_explore(event)
	elif G.phase == "practice":
		_input_practice(event)
	elif G.phase == "observe":
		_input_observe(event)
	elif G.phase == "craft":
		_input_craft(event)
	elif G.phase == "shop":
		_input_shop(event)


func _input_hub(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_E:
				_start_explore()
			KEY_C:
				_open_craft()
			KEY_B:
				_open_shop()


func _input_explore(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_E:
				_interact_explore()
			KEY_M:
				if world_map_open:
					_close_world_map()
				else:
					_open_world_map()
			KEY_ESCAPE:
				if world_map_open:
					_close_world_map()
			KEY_TAB:
				_toggle_minimap()
	if world_map_open:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			drag_start = get_global_mouse_position()
			drag_cur = drag_start
			has_target = false
		else:
			var d := drag_cur - drag_start
			if d.length() < 10.0:
				target = drag_cur
				has_target = true
			drag_start = Vector2.ZERO
			drag_cur = Vector2.ZERO
	elif event is InputEventMouseMotion:
		if drag_start != Vector2.ZERO:
			drag_cur = get_global_mouse_position()


func _input_practice(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_E or event.keycode == KEY_SPACE:
			_attempt_qte()


func _attempt_qte() -> void:
	if G.phase != "practice" or practice_active == null or qte_resolved or qte_result_time > 0.0:
		return
	qte_resolved = true
	qte_success = _angle_in_green(qte_pointer_deg)
	qte_result = "命中绿色区域" if qte_success else "未命中"
	qte_result_time = 0.65
	_float(player.pos.x, player.pos.y - 16.0, "加速完成!" if qte_success else "再稳一点", "79a96b" if qte_success else "a76c5d")


func _angle_in_green(angle_deg: float) -> bool:
	var relative := fposmod(angle_deg - qte_green_start_deg, 360.0)
	return relative >= 0.0 and relative <= qte_green_arc_deg


func _input_observe(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_E:
			_confirm_observe()
		elif event.keycode == KEY_ESCAPE:
			_close_observe()


func _close_observe() -> void:
	practice_active = null
	G.phase = "explore"


func _input_craft(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_E:
				_do_craft()
			KEY_ESCAPE:
				G.phase = "hub"
			KEY_SPACE:
				craft_use_note = not craft_use_note


func _input_shop(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE or event.keycode == KEY_B:
			G.phase = "hub"


# ================= 主循环 =================

func _process(delta: float) -> void:
	if G.phase == "explore" and not paused and not world_map_open:
		_update_explore(delta)
	elif G.phase == "practice":
		# QTE 属于外出时段，不能暂停探索倒计时。
		G.explore_time = maxf(0.0, G.explore_time - delta)
		if G.explore_time <= 0.0:
			_end_explore()
		else:
			_update_practice(delta)
	if ui_anim < 1.0:
		ui_anim = minf(1.0, ui_anim + delta * 4.0)
	_sync_ui()
	queue_redraw()


func _update_explore(delta: float) -> void:
	var dx := 0.0
	var dy := 0.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		dy -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		dy += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dx -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dx += 1.0
	if drag_start != Vector2.ZERO:
		var v := drag_cur - drag_start
		if v.length() > 10.0:
			var n := v.normalized()
			dx += n.x
			dy += n.y
	if has_target:
		var v: Vector2 = target - player.pos
		if v.length() < 4.0:
			has_target = false
		else:
			var n: Vector2 = v.normalized()
			dx = n.x
			dy = n.y
	var move := Vector2(dx, dy)
	if move.length() > 1.0:
		move = move.normalized()
	var spd := 85.0
	var p: Vector2 = player.pos
	var np := p + move * spd * delta
	if _can_walk(np.x, p.y):
		p.x = np.x
	if _can_walk(p.x, np.y):
		p.y = np.y
	player.pos = p
	if move.x < 0.0:
		player.dir = "left"
	elif move.x > 0.0:
		player.dir = "right"
	elif move.y < 0.0:
		player.dir = "up"
	elif move.y > 0.0:
		player.dir = "down"
	G.explore_time = maxf(0.0, G.explore_time - delta)
	if G.explore_time <= 0.0:
		_end_explore()
		return
	for f in floats:
		var fp: Vector2 = f.pos
		fp.y -= 30.0 * delta
		f.pos = fp
		f.life = f.life - delta
	var keep := []
	for f in floats:
		if f.life > 0.0:
			keep.append(f)
	floats = keep
	if hint_t > 0.0:
		hint_t -= delta
		if hint_t <= 0.0:
			hint_text = ""
	if story_t > 0.0:
		story_t -= delta
		if story_t <= 0.0:
			story_text = ""


func _update_practice(delta: float) -> void:
	if practice_active == null:
		G.phase = "explore"
		return
	if qte_result_time > 0.0:
		qte_result_time = maxf(0.0, qte_result_time - delta)
		if qte_result_time <= 0.0:
			if qte_success:
				_finish_practice()
			else:
				practice_time += qte_fail_time_penalty
		return
	if not qte_resolved:
		qte_pointer_deg += qte_swing_direction * qte_swing_speed_deg * delta
		if qte_pointer_deg >= qte_swing_amplitude_deg:
			qte_pointer_deg = qte_swing_amplitude_deg
			qte_swing_direction = -1.0
		elif qte_pointer_deg <= -qte_swing_amplitude_deg:
			qte_pointer_deg = -qte_swing_amplitude_deg
			qte_swing_direction = 1.0
	practice_time = maxf(0.0, practice_time - delta)
	if practice_time <= 0.0:
		_finish_practice()


# ================= 地图生成 =================

func _gen_scene(id: String) -> void:
	G.cur = id
	map = []
	for y in ROWS:
		var row := []
		for x in COLS:
			row.append(T_GRASS)
		map.append(row)
	for x in COLS:
		map[0][x] = T_WALL
		map[ROWS - 1][x] = T_WALL
	for y in ROWS:
		map[y][0] = T_WALL
		map[y][COLS - 1] = T_WALL
	var hx := int(COLS / 2)
	var hy := int(ROWS / 2)
	map[hy][hx] = T_ROAD
	for x in COLS:
		if map[hy][x] == T_GRASS:
			map[hy][x] = T_ROAD
	for y in ROWS:
		if map[y][hx] == T_GRASS:
			map[y][hx] = T_ROAD
	home = {}
	var sc := _scene(id)
	if sc.theme == "home":
		map[hy][hx] = T_HOME
		home = {"x": hx, "y": hy}
	var b = THEME_BUILD[sc.theme]
	_place_b(T_OFFICE, b.office)
	_place_b(T_PARK, b.park)
	_place_b(T_STATION, b.station)
	_place_b(T_SHOP, b.shop)
	_gen_exits(id)
	_gen_practices(id)
	_gen_observes(id)
	if not home.is_empty():
		player.pos = Vector2(home.x * TILE + TILE * 0.5, home.y * TILE + TILE * 0.5)
	else:
		player.pos = Vector2(hx * TILE + TILE * 0.5, hy * TILE + TILE * 0.5)
	G.explored[id] = true
	has_target = false
	drag_start = Vector2.ZERO
	drag_cur = Vector2.ZERO


func _scene(id: String) -> Dictionary:
	for s in SCENES:
		if s.id == id:
			return s
	return SCENES[0]


func _place_b(type: int, count: int) -> void:
	for _i in range(count):
		var placed := false
		for _tr in range(60):
			if placed:
				break
			var x := 2 + rng.randi_range(0, COLS - 5)
			var y := 2 + rng.randi_range(0, ROWS - 5)
			if map[y][x] != T_GRASS:
				continue
			var near_road := false
			if map[y - 1][x] == T_ROAD or map[y + 1][x] == T_ROAD or map[y][x - 1] == T_ROAD or map[y][x + 1] == T_ROAD:
				near_road = true
			if not near_road:
				continue
			map[y][x] = type
			placed = true


func _gen_exits(id: String) -> void:
	exits = []
	var my_links := []
	for l in LINKS:
		if l.a == id or l.b == id:
			my_links.append(l)
	var edges := [
		Vector2i(int(COLS / 2), 1),
		Vector2i(COLS - 2, int(ROWS / 2)),
		Vector2i(int(COLS / 2), ROWS - 2),
		Vector2i(1, int(ROWS / 2)),
	]
	for i in my_links.size():
		var l = my_links[i]
		var to: String = l.b if l.a == id else l.a
		var e: Vector2i = edges[i % edges.size()]
		map[e.y][e.x] = T_EXIT
		exits.append({"x": e.x, "y": e.y, "to": to, "type": l.type})


func _practice_key(scene_id: String, data: Dictionary) -> String:
	return scene_id + ":" + str(data.id)


func _gen_practices(id: String) -> void:
	practice_nodes = []
	var list = PRACTICES.get(id, [])
	for d in list:
		var placed := false
		for _tr in range(80):
			if placed:
				break
			var x := 2 + rng.randi_range(0, COLS - 5)
			var y := 2 + rng.randi_range(0, ROWS - 5)
			if map[y][x] != T_GRASS:
				continue
			var completed: bool = G.completed_practices.get(_practice_key(id, d), false)
			practice_nodes.append({"data": d, "pos": Vector2(x * TILE + TILE * 0.5, y * TILE + TILE * 0.5), "completed": completed})
			placed = true


func _gen_observes(id: String) -> void:
	observe_nodes = []
	if OBSERVE_POINTS.has(id):
		var d = OBSERVE_POINTS[id]
		if not done_observes.get(d.name, false):
			var placed := false
			for _tr in range(80):
				if placed:
					break
				var x := 2 + rng.randi_range(0, COLS - 5)
				var y := 2 + rng.randi_range(0, ROWS - 5)
				if map[y][x] != T_GRASS:
					continue
				observe_nodes.append({"data": d, "pos": Vector2(x * TILE + TILE * 0.5, y * TILE + TILE * 0.5)})
				placed = true


func _can_walk(px: float, py: float) -> bool:
	var gx := floori(px / float(TILE))
	var gy := floori(py / float(TILE))
	if gx < 0 or gx >= COLS or gy < 0 or gy >= ROWS:
		return false
	return map[gy][gx] != T_WALL


func _at_home() -> bool:
	if home.is_empty():
		return false
	var gx := floori(player.pos.x / float(TILE))
	var gy := floori(player.pos.y / float(TILE))
	return gx == home.x and gy == home.y


func _on_exit():
	var gx := floori(player.pos.x / float(TILE))
	var gy := floori(player.pos.y / float(TILE))
	for ex in exits:
		if ex.x == gx and ex.y == gy:
			return ex
	return null


func _nearest_practice():
	var best = null
	var bd := 40.0 * 40.0
	for n in practice_nodes:
		if n.completed:
			continue
		var d: float = (n.pos - player.pos).length_squared()
		if d < bd:
			bd = d
			best = n
	return best


func _nearest_observe():
	var best = null
	var bd := 40.0 * 40.0
	for n in observe_nodes:
		var d: float = (n.pos - player.pos).length_squared()
		if d < bd:
			bd = d
			best = n
	return best


# ================= 经营与探索逻辑 =================

func _interact_explore() -> void:
	if world_map_open:
		_close_world_map()
		return
	var ex = _on_exit()
	if ex != null:
		_gen_scene(ex.to)
		return
	var obs = _nearest_observe()
	if obs != null:
		_start_observe(obs)
		return
	var pr = _nearest_practice()
	if pr != null:
		_start_practice(pr)
		return
	_hint("附近没有可以互动的人或事")


func _start_explore() -> void:
	G.phase = "explore"
	G.explore_time = explore_limit
	done_observes = {}
	_gen_scene("home")
	_hint("出门探索！找到具体的人或事，按 E 互动。剩余 " + str(int(explore_limit)) + " 秒")
	_story("第 " + str(G.day) + " 天，你走出出租屋，去看看这座城市。")


func _end_explore() -> void:
	# 超时会中断任何进行中的 QTE，且不结算未完成实践。
	practice_active = null
	qte_resolved = false
	qte_result = ""
	qte_success = false
	qte_result_time = 0.0
	world_map_open = false
	paused = false
	G.phase = "hub"
	G.day = G.day + 1
	_gen_scene("home")
	_story("夜色深了，你回到出租屋。这是第 " + str(G.day) + " 天。")


func _start_practice(node) -> void:
	if node.completed or G.completed_practices.get(_practice_key(G.cur, node.data), false):
		_hint("这件事已经完成了")
		return
	practice_active = node
	practice_time = node.data.time
	qte_pointer_deg = -qte_swing_amplitude_deg
	qte_swing_direction = 1.0
	qte_resolved = false
	qte_result = ""
	qte_success = false
	qte_result_time = 0.0
	G.phase = "practice"
	_hint("正在「" + node.data.name + "」… 把握绿色区域")


func _finish_practice() -> void:
	if practice_active == null:
		return
	var node = practice_active
	var key := _practice_key(G.cur, node.data)
	if G.completed_practices.get(key, false):
		practice_active = null
		G.phase = "explore"
		return
	var q: String = node.data.quality
	G.inv[q] = int(G.inv.get(q, 0)) + 1
	G.completed_practices[key] = true
	node.completed = true
	_float(player.pos.x, player.pos.y - 16.0, "获得「" + QUALITIES[q].name + "」碎片", QUALITIES[q].color)
	_story("你帮了「" + node.data.name + "」，收获了一枚" + QUALITIES[q].name + "碎片。")
	practice_active = null
	G.phase = "explore"


func _start_observe(node) -> void:
	practice_active = node
	G.phase = "observe"


func _confirm_observe() -> void:
	var node = practice_active
	var d = node.data
	G.notes = G.notes + 1
	done_observes[d.name] = true
	_story("你看见了「" + d.name + "」藏在" + EMOTIONS[d.emotion].name + "背后的心事。")
	_hint("获得 1 张社会观察记录")
	practice_active = null
	G.phase = "explore"


func _open_craft() -> void:
	craft_use_note = false
	G.phase = "craft"


func _open_shop() -> void:
	G.phase = "shop"


func _do_craft() -> void:
	var total_value := 0
	for q in G.inv.keys():
		total_value += int(G.inv[q]) * int(QUALITIES[q].value)
		G.inv[q] = 0
	if total_value == 0:
		_hint("还没有碎片，先去探索采集")
		return
	if craft_use_note and G.notes > 0:
		total_value = int(total_value * 1.5)
		G.notes = G.notes - 1
		_story("你用观察记录为作品注入了更深的温度。")
	G.money = G.money + total_value
	G.fame = G.fame + total_value
	_hint("创作完成！金钱 +" + str(total_value) + "，人气 +" + str(total_value))
	_float(player.pos.x, player.pos.y - 16.0, "创作 +" + str(total_value), "e6a817")
	G.phase = "hub"


func _inventory_text() -> String:
	var parts: Array[String] = []
	for q in ["common", "rare", "epic"]:
		var count: int = int(G.inv.get(q, 0))
		if count > 0:
			parts.append("%s×%d" % [QUALITIES[q].name, count])
	return "  ".join(parts) if not parts.is_empty() else "暂无"


func _craft_base_value() -> int:
	var value := 0
	for q in G.inv.keys():
		value += int(G.inv[q]) * int(QUALITIES[q].value)
	return value


func _sync_ui() -> void:
	if not is_instance_valid(game_ui) or G.is_empty():
		return
	var base_value := _craft_base_value()
	var preview := base_value
	if craft_use_note and int(G.notes) > 0:
		preview = int(base_value * 1.5)
	var data := {
		"phase": "" if world_map_open else G.phase,
		"day": int(G.day),
		"money": int(G.money),
		"fame": int(G.fame),
		"notes": int(G.notes),
		"inv_text": _inventory_text(),
		"scene_name": _scene(G.cur).name,
		"explore_time": float(G.explore_time),
		"explore_limit": explore_limit,
		"story_text": story_text,
		"hint_text": hint_text,
		"craft_value": base_value,
		"craft_preview": preview,
		"craft_use_note": craft_use_note,
	}
	if practice_active != null:
		var d: Dictionary = practice_active.data
		data["practice_name"] = d.get("name", "")
		data["practice_desc"] = d.get("desc", "")
		data["practice_icon"] = d.get("icon", "res://assets/people/commuter.svg")
		data["practice_total"] = float(d.get("time", 1.0))
		data["practice_time"] = practice_time
		data["quality_name"] = QUALITIES[str(d.get("quality", "common"))].name
		data["qte_pointer"] = qte_pointer_deg
		data["qte_green_start"] = qte_green_start_deg
		data["qte_green_arc"] = qte_green_arc_deg
		data["qte_result"] = qte_result
		data["qte_success"] = qte_success
		data["qte_resolved"] = qte_resolved
		data["qte_fail_penalty"] = qte_fail_time_penalty
		data["observe_name"] = d.get("name", "")
		data["observe_desc"] = d.get("desc", "")
		data["observe_icon"] = d.get("icon", "res://assets/people/commuter.svg")
		var emotion: String = str(d.get("emotion", "tired"))
		data["observe_emotion"] = EMOTIONS[emotion].name
	game_ui.sync_ui(data)


# ================= 渲染 =================

func _draw() -> void:
	if G.is_empty():
		return
	if G.phase == "hub":
		return
	for y in ROWS:
		for x in COLS:
			_draw_tile(x, y, map[y][x])
	for n in practice_nodes:
		_draw_practice_node(n)
	for n in observe_nodes:
		_draw_observe_node(n)
	_draw_player()
	for f in floats:
		var c := Color(f.color)
		c.a = clampf(f.life, 0.0, 1.0)
		draw_string(ui_font, f.pos, f.text, HORIZONTAL_ALIGNMENT_CENTER, -1, 12, c)
	if G.phase == "explore":
		_draw_near_hint()
		if minimap:
			_draw_minimap()
		if world_map_open:
			_draw_world_map()


func _draw_tile(x: int, y: int, t: int) -> void:
	var px := x * TILE
	var py := y * TILE
	var tile_rect := Rect2(px, py, TILE, TILE)
	match t:
		T_GRASS:
			draw_texture_rect(TEX_GRASS, tile_rect, false)
		T_ROAD:
			draw_texture_rect(TEX_ROAD, tile_rect, false)
		T_HOME:
			draw_texture_rect(TEX_GRASS, tile_rect, false)
			draw_texture_rect(TEX_HOME, Rect2(px - 4, py - 8, 40, 40), false)
		T_OFFICE:
			draw_texture_rect(TEX_GRASS, tile_rect, false)
			draw_texture_rect(TEX_OFFICE, Rect2(px - 4, py - 8, 40, 40), false)
		T_PARK:
			draw_texture_rect(TEX_GRASS, tile_rect, false)
			draw_texture_rect(TEX_PARK, Rect2(px - 4, py - 8, 40, 40), false)
		T_STATION:
			draw_texture_rect(TEX_GRASS, tile_rect, false)
			draw_texture_rect(TEX_STATION, Rect2(px - 4, py - 8, 40, 40), false)
		T_SHOP:
			draw_texture_rect(TEX_GRASS, tile_rect, false)
			draw_texture_rect(TEX_SHOP, Rect2(px - 4, py - 8, 40, 40), false)
		T_WALL:
			draw_texture_rect(TEX_WALL, tile_rect, false)
		T_EXIT:
			draw_texture_rect(TEX_GRASS, tile_rect, false)
			draw_texture_rect(TEX_EXIT, Rect2(px + 1, py + 1, 30, 30), false)


func _draw_practice_node(n) -> void:
	var d = n.data
	var q: String = d.quality
	var col := Color(QUALITIES[q].color)
	var p: Vector2 = n.pos
	var completed: bool = n.completed
	draw_circle(p + Vector2(0, 14), 12.0, Color(0.0, 0.0, 0.0, 0.15))
	var texture: Texture2D = PERSON_TEX.get(d.id, TEX_NAILONG)
	var tint := Color(0.55, 0.58, 0.57, 0.72) if completed else Color.WHITE
	draw_texture_rect(texture, Rect2(p - Vector2(16, 22), Vector2(32, 40)), false, tint)
	if not completed:
		draw_arc(p + Vector2(0, 2), 19.0, 0.0, TAU, 32, col, 2.0)
	var name: String = d.name + (" · 已完成" if completed else "")
	var text_color := Color("c7cbc5") if completed else Color.WHITE
	var w := ui_font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 8.0
	draw_rect(Rect2(p.x - w * 0.5, p.y - 36, w, 14), Color(0.15, 0.18, 0.18, 0.82))
	draw_string(ui_font, Vector2(p.x - w * 0.5 + 4, p.y - 27), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, text_color)


func _draw_observe_node(n) -> void:
	var p: Vector2 = n.pos
	draw_circle(p + Vector2(0, 14), 12.0, Color(0.0, 0.0, 0.0, 0.15))
	var texture: Texture2D = PERSON_TEX.get(n.data.id, TEX_NAILONG)
	draw_texture_rect(texture, Rect2(p - Vector2(16, 22), Vector2(32, 40)), false)
	draw_arc(p + Vector2(0, 2), 19.0, 0.0, TAU, 32, Color("d8a73f"), 2.0)
	draw_circle(p + Vector2(15, -15), 8.0, Color("fff6dc"))
	draw_string(ui_font, p + Vector2(11, -12), "观", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("8c6a2d"))
	var name: String = n.data.name
	var w := ui_font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 8.0
	draw_rect(Rect2(p.x - w * 0.5, p.y - 36, w, 14), Color(0.15, 0.18, 0.18, 0.82))
	draw_string(ui_font, Vector2(p.x - w * 0.5 + 4, p.y - 27), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)


func _draw_player() -> void:
	var p: Vector2 = player.pos
	draw_circle(p + Vector2(0, 13), 13.0, Color(0.15, 0.18, 0.16, 0.2))
	draw_texture_rect(TEX_NAILONG, Rect2(p - Vector2(15, 32), Vector2(30, 40)), false)
	if player.dir == "left":
		draw_circle(p + Vector2(-14, -2), 2.0, Color("f6e4a4"))
	elif player.dir == "right":
		draw_circle(p + Vector2(14, -2), 2.0, Color("f6e4a4"))
	if has_target:
		draw_arc(target, 8.0, 0.0, TAU, 32, Color("e6a817"), 2.0)


func _draw_near_hint() -> void:
	var msg := ""
	var ex = _on_exit()
	if ex != null:
		msg = "E 前往「" + _scene(ex.to).name + "」(" + CONN[ex.type].name + ")"
	else:
		var obs = _nearest_observe()
		if obs != null:
			msg = "E 观察「" + obs.data.name + "」"
		else:
			var pr = _nearest_practice()
			if pr != null:
				msg = "E 帮忙「" + pr.data.name + "」"
	if msg != "":
		_tip(msg, player.pos + Vector2(0, -24))


func _tip(msg: String, pos: Vector2) -> void:
	var fsize := 11
	var w := ui_font.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x + 14.0
	draw_rect(Rect2(pos.x - w * 0.5, pos.y - 12, w, 18), Color(0.08, 0.08, 0.24, 0.82))
	draw_string(ui_font, Vector2(pos.x - w * 0.5 + 7, pos.y + 1), msg, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color.WHITE)


func _draw_minimap() -> void:
	var mw := 140.0
	var mh := 84.0
	var mx := float(W) - mw - 8.0
	var my := 8.0
	var cw := mw / COLS
	var ch := mh / ROWS
	draw_rect(Rect2(mx - 4, my - 4, mw + 8, mh + 8), Color(0.08, 0.08, 0.16, 0.82))
	for y in ROWS:
		for x in COLS:
			var t: int = map[y][x]
			var c := Color("3d3d52")
			if t == T_ROAD:
				c = Color("888888")
			elif t == T_HOME:
				c = Color("9370db")
			elif t == T_OFFICE:
				c = Color("5f9ea0")
			elif t == T_PARK:
				c = Color("3cb371")
			elif t == T_STATION:
				c = Color("b8860b")
			elif t == T_SHOP:
				c = Color("ff8c00")
			elif t == T_EXIT:
				c = Color("e6a817")
			elif t == T_GRASS:
				c = Color("55684a")
			elif t == T_WALL:
				c = Color("22222e")
			draw_rect(Rect2(mx + x * cw, my + y * ch, cw - 0.5, ch - 0.5), c)
	for n in practice_nodes:
		draw_rect(Rect2(mx + n.pos.x / TILE * cw - 1.5, my + n.pos.y / TILE * ch - 1.5, 3, 3), Color("e6a817"))
	for n in observe_nodes:
		draw_rect(Rect2(mx + n.pos.x / TILE * cw - 1.5, my + n.pos.y / TILE * ch - 1.5, 3, 3), Color("9370db"))
	var pc := Vector2(mx + player.pos.x / TILE * cw, my + player.pos.y / TILE * ch)
	draw_circle(pc, 3.0, Color("f4a8c8"))
	draw_arc(pc, 3.0, 0.0, TAU, 16, Color.WHITE, 1.0)
	draw_string(ui_font, Vector2(mx, my + mh + 12), "小地图", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)


func _draw_world_map() -> void:
	draw_rect(Rect2(0, 0, W, VIEW_H), Color("e6e1d6"))
	draw_rect(Rect2(8, 8, W - 16, VIEW_H - 16), Color("cfc8b8"), false, 2.0)
	draw_string(ui_font, Vector2(24, 36), "城市地图", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("403d38"))
	draw_string(ui_font, Vector2(W - 150, 34), "M / ESC 关闭", HORIZONTAL_ALIGNMENT_RIGHT, 126.0, 11, Color("6f706b"))
	for l in LINKS:
		var a: Vector2 = NODE_POS[l.a]
		var b: Vector2 = NODE_POS[l.b]
		var col := Color(CONN[l.type].color)
		var dash := 0.0
		if l.type == "metro":
			dash = 6.0
		elif l.type == "underpass":
			dash = 3.0
		if dash > 0.0:
			draw_dashed_line(a, b, col, 3.0, dash)
		else:
			draw_line(a, b, col, 3.0)
	for s in SCENES:
		var p: Vector2 = NODE_POS[s.id]
		var explored: bool = G.explored.get(s.id, false)
		var cur: bool = G.cur == s.id
		var card := Rect2(p.x - 54, p.y - 38, 108, 76)
		if not explored:
			draw_texture_rect(TEX_UI_NEUTRAL, card, false, Color(0.9, 0.9, 0.87, 0.9))
			draw_string(ui_font, Vector2(card.position.x, p.y + 2), "？", HORIZONTAL_ALIGNMENT_CENTER, card.size.x, 22, Color("9c9b94"))
			draw_string(ui_font, Vector2(card.position.x, p.y + 24), "未探索", HORIZONTAL_ALIGNMENT_CENTER, card.size.x, 11, Color("9c9b94"))
		else:
			draw_texture_rect(TEX_UI_WARM if cur else TEX_UI_NEUTRAL, card, false)
			draw_string(ui_font, Vector2(card.position.x, p.y - 12), s.name, HORIZONTAL_ALIGNMENT_CENTER, card.size.x, 15, Color("403d38"))
			var ex_names := []
			for l in LINKS:
				if l.a == s.id or l.b == s.id:
					ex_names.append(CONN[l.type].name)
			draw_string(ui_font, Vector2(card.position.x, p.y + 10), "出口：" + "、".join(ex_names), HORIZONTAL_ALIGNMENT_CENTER, card.size.x, 9, Color("6f706b"))
			if cur:
				draw_string(ui_font, Vector2(card.position.x, p.y + 28), "● 你在这里", HORIZONTAL_ALIGNMENT_CENTER, card.size.x, 10, Color("9b7025"))
	var legend_y := VIEW_H - 26.0
	var legend := [
		{"type": "metro", "x": 20.0},
		{"type": "bridge", "x": 170.0},
		{"type": "underpass", "x": 300.0},
		{"type": "elevator", "x": 450.0},
	]
	for item in legend:
		var info: Dictionary = CONN[item.type]
		var col := Color(info.color)
		if item.type == "metro" or item.type == "underpass":
			draw_dashed_line(Vector2(item.x, legend_y - 4), Vector2(item.x + 24, legend_y - 4), col, 3.0, 5.0)
		else:
			draw_line(Vector2(item.x, legend_y - 4), Vector2(item.x + 24, legend_y - 4), col, 3.0)
		draw_string(ui_font, Vector2(item.x + 30, legend_y), info.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("5f5e5a"))
	draw_string(ui_font, Vector2(W - 130, legend_y), "灰色为未探索", HORIZONTAL_ALIGNMENT_RIGHT, 110.0, 10, Color("77766f"))


func _toggle_minimap() -> void:
	minimap = not minimap


func _open_world_map() -> void:
	world_map_open = true
	paused = true


func _close_world_map() -> void:
	world_map_open = false
	paused = false


func _hint(msg: String) -> void:
	hint_text = msg
	hint_t = 4.0


func _story(msg: String) -> void:
	story_text = msg
	story_t = 6.0


func _float(x: float, y: float, text: String, color: String) -> void:
	floats.append({"pos": Vector2(x, y), "text": text, "color": color, "life": 1.4})
