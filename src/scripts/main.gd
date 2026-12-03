extends Node2D

# 奶龙 · 经营循环原型（Godot 4.2+）
# 核心循环：出租屋经营枢纽 → 每天一次限时探索 → 回出租屋经营 → 次日

const TILE := 32
const COLS := 20
const ROWS := 12
const W := COLS * TILE
const H := ROWS * TILE
const VIEW_H := 520
const EXPLORE_LIMIT := 60.0

const T_GRASS := 0
const T_ROAD := 1
const T_HOME := 2
const T_OFFICE := 3
const T_PARK := 4
const T_STATION := 5
const T_SHOP := 6
const T_WALL := 7
const T_EXIT := 8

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
	"elevator": {"name": "电梯", "color": "8a5a2b"},
	"metro": {"name": "地铁线", "color": "5b7fa6"},
	"bridge": {"name": "天桥", "color": "c9a227"},
	"underpass": {"name": "地下通道", "color": "7a6fb0"},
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
		{"name": "深夜加班的程序员", "desc": "对着屏幕叹气，键盘声在空荡的办公室里回响。", "time": 12.0, "quality": "rare"},
		{"name": "前台强撑笑脸的接待员", "desc": "一整天没停过，笑容像贴在脸上的标签。", "time": 8.0, "quality": "common"},
	],
	"station": [
		{"name": "发传单的年轻人", "desc": "递出去的传单，大多被随手丢掉。", "time": 6.0, "quality": "common"},
		{"name": "等末班车的上班族", "desc": "盯着时刻表，眼皮直打架。", "time": 7.0, "quality": "common"},
		{"name": "拉手风琴的街头艺人", "desc": "琴声在通道里飘着，没几个人停下。", "time": 14.0, "quality": "rare"},
	],
	"shop": [
		{"name": "便利店门口摔倒的老人", "desc": "袋子散了一地，路人匆匆走过。", "time": 8.0, "quality": "common"},
		{"name": "买泡面的学生", "desc": "一边算着零钱，一边盯着手机。", "time": 5.0, "quality": "common"},
	],
	"bridge": [
		{"name": "天桥上发呆的独居老人", "desc": "看着车流，一直看到天黑。", "time": 13.0, "quality": "rare"},
		{"name": "摆摊卖手工品的摊主", "desc": "每一件都是熬夜赶出来的。", "time": 9.0, "quality": "common"},
	],
}

# 观察点：3 张图各 1 个（具体人事，产出一次性观察记录）
var OBSERVE_POINTS := {
	"office": {"name": "茶水间偷偷哭的实习生", "emotion": "tired", "desc": "躲在茶水间，肩膀一抖一抖。"},
	"station": {"name": "深夜独自候车的女人", "emotion": "lonely", "desc": "抱着包，盯着漆黑的轨道。"},
	"bridge": {"name": "望着车流发呆的年轻人", "emotion": "lonely", "desc": "站了很久，不知道在想什么。"},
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
var done_practices := {}
var done_observes := {}
var craft_use_note := false
var ui_anim := 0.0


func _ready() -> void:
	rng.randomize()
	ui_font = SystemFont.new()
	ui_font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei", "PingFang SC", "Noto Sans CJK SC", "sans-serif"])
	_start()


func _start() -> void:
	G = {"day": 1, "phase": "hub", "cur": "home", "explored": {"home": true}, "inv": {"common": 0, "rare": 0, "epic": 0}, "notes": 0, "money": 0, "fame": 0, "explore_time": 0.0}
	player = {"pos": Vector2.ZERO, "dir": "down", "collapsed": false}
	done_practices = {}
	done_observes = {}
	practice_active = null
	craft_use_note = false
	_gen_scene("home")
	paused = false
	minimap = false
	world_map_open = false
	_story("第 1 天，出租屋里亮着暖黄的灯。")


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
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var p := get_global_mouse_position()
		if _hub_btn_rect(0).has_point(p):
			_start_explore()
		elif _hub_btn_rect(1).has_point(p):
			_open_craft()
		elif _hub_btn_rect(2).has_point(p):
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
		if event.keycode == KEY_E:
			practice_time = maxf(0.0, practice_time - 0.4)
			_float(player.pos.x, player.pos.y - 16.0, "加油!", "e6a817")
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		practice_time = maxf(0.0, practice_time - 0.4)
		_float(player.pos.x, player.pos.y - 16.0, "加油!", "e6a817")


func _input_observe(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_E:
			_confirm_observe()
		elif event.keycode == KEY_ESCAPE:
			G.phase = "explore"
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_confirm_observe()


func _input_craft(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_E:
				_do_craft()
			KEY_ESCAPE:
				G.phase = "hub"
			KEY_SPACE:
				craft_use_note = not craft_use_note
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var p := get_global_mouse_position()
		if _craft_note_rect().has_point(p):
			craft_use_note = not craft_use_note
		elif _craft_ok_rect().has_point(p):
			_do_craft()


func _input_shop(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE or event.keycode == KEY_B:
			G.phase = "hub"


# ================= 主循环 =================

func _process(delta: float) -> void:
	if G.phase == "explore" and not paused and not world_map_open:
		_update_explore(delta)
	elif G.phase == "practice":
		_update_practice(delta)
	if ui_anim < 1.0:
		ui_anim = minf(1.0, ui_anim + delta * 4.0)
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


func _gen_practices(id: String) -> void:
	practice_nodes = []
	var list = PRACTICES.get(id, [])
	for d in list:
		if done_practices.get(d.name, false):
			continue
		var placed := false
		for _tr in range(80):
			if placed:
				break
			var x := 2 + rng.randi_range(0, COLS - 5)
			var y := 2 + rng.randi_range(0, ROWS - 5)
			if map[y][x] != T_GRASS:
				continue
			practice_nodes.append({"data": d, "pos": Vector2(x * TILE + TILE * 0.5, y * TILE + TILE * 0.5)})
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
	G.explore_time = EXPLORE_LIMIT
	done_practices = {}
	done_observes = {}
	_gen_scene("home")
	_hint("出门探索！找到具体的人或事，按 E 互动。剩余 " + str(int(EXPLORE_LIMIT)) + " 秒")
	_story("第 " + str(G.day) + " 天，你走出出租屋，去看看这座城市。")


func _end_explore() -> void:
	G.phase = "hub"
	G.day = G.day + 1
	_gen_scene("home")
	_story("夜色深了，你回到出租屋。这是第 " + str(G.day) + " 天。")


func _start_practice(node) -> void:
	practice_active = node
	practice_time = node.data.time
	G.phase = "practice"
	_hint("正在「" + node.data.name + "」… 连点 E 加速")


func _finish_practice() -> void:
	var node = practice_active
	var q: String = node.data.quality
	G.inv[q] = int(G.inv.get(q, 0)) + 1
	done_practices[node.data.name] = true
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


# ================= 渲染 =================

func _draw() -> void:
	if G.is_empty():
		return
	if G.phase == "hub":
		_draw_hub()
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
		_draw_hud_explore()
		if world_map_open:
			_draw_world_map()
	elif G.phase == "practice":
		_draw_practice_ui()
	elif G.phase == "observe":
		_draw_observe_ui()
	elif G.phase == "craft":
		_draw_craft_ui()
	elif G.phase == "shop":
		_draw_shop_ui()


func _draw_tile(x: int, y: int, t: int) -> void:
	var px := x * TILE
	var py := y * TILE
	match t:
		T_GRASS:
			draw_rect(Rect2(px, py, TILE, TILE), Color("7ec850"))
		T_ROAD:
			draw_rect(Rect2(px, py, TILE, TILE), Color("999999"))
		T_HOME:
			draw_rect(Rect2(px, py, TILE, TILE), Color("7ec850"))
			draw_rect(Rect2(px + 3, py + 3, 26, 26), Color("9370db"))
			draw_string(ui_font, Vector2(px + 10, py + 20), "家", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)
		T_OFFICE:
			draw_rect(Rect2(px, py, TILE, TILE), Color("7ec850"))
			draw_rect(Rect2(px + 3, py + 3, 26, 26), Color("5f9ea0"))
			draw_string(ui_font, Vector2(px + 7, py + 20), "办公", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)
		T_PARK:
			draw_rect(Rect2(px, py, TILE, TILE), Color("7ec850"))
			draw_circle(Vector2(px + 16, py + 16), 11.0, Color("3cb371"))
			draw_string(ui_font, Vector2(px + 7, py + 20), "公园", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)
		T_STATION:
			draw_rect(Rect2(px, py, TILE, TILE), Color("7ec850"))
			draw_rect(Rect2(px + 3, py + 3, 26, 26), Color("b8860b"))
			draw_string(ui_font, Vector2(px + 7, py + 20), "车站", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)
		T_SHOP:
			draw_rect(Rect2(px, py, TILE, TILE), Color("7ec850"))
			draw_rect(Rect2(px + 3, py + 3, 26, 26), Color("ff8c00"))
			draw_string(ui_font, Vector2(px + 7, py + 20), "商店", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)
		T_WALL:
			draw_rect(Rect2(px, py, TILE, TILE), Color("555555"))
		T_EXIT:
			draw_rect(Rect2(px, py, TILE, TILE), Color("7ec850"))
			draw_rect(Rect2(px + 1, py + 1, TILE - 2, TILE - 2), Color(1.0, 1.0, 1.0, 0.55))
			draw_string(ui_font, Vector2(px + 9, py + 20), "➤", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("e6a817"))


func _draw_practice_node(n) -> void:
	var d = n.data
	var q: String = d.quality
	var col := Color(QUALITIES[q].color)
	var p: Vector2 = n.pos
	draw_circle(p + Vector2(0, 12), 11.0, Color(0.0, 0.0, 0.0, 0.15))
	draw_circle(p, 11.0, col)
	draw_arc(p, 11.0, 0.0, TAU, 32, Color("5f5e5a"), 1.5)
	draw_circle(p + Vector2(-4, -3), 2.5, Color.WHITE)
	draw_circle(p + Vector2(4, -3), 2.5, Color.WHITE)
	draw_circle(p + Vector2(-4, -3), 1.2, Color("333333"))
	draw_circle(p + Vector2(4, -3), 1.2, Color("333333"))
	var name: String = d.name
	var w := ui_font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 8.0
	draw_rect(Rect2(p.x - w * 0.5, p.y - 24, w, 14), Color(0.08, 0.08, 0.16, 0.75))
	draw_string(ui_font, Vector2(p.x - w * 0.5 + 4, p.y - 15), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)


func _draw_observe_node(n) -> void:
	var p: Vector2 = n.pos
	draw_circle(p + Vector2(0, 12), 11.0, Color(0.0, 0.0, 0.0, 0.15))
	draw_circle(p, 11.0, Color("9370db"))
	draw_arc(p, 11.0, 0.0, TAU, 32, Color("5f5e5a"), 1.5)
	draw_string(ui_font, p + Vector2(-4, 4), "观", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)
	var name: String = n.data.name
	var w := ui_font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 8.0
	draw_rect(Rect2(p.x - w * 0.5, p.y - 24, w, 14), Color(0.08, 0.08, 0.16, 0.75))
	draw_string(ui_font, Vector2(p.x - w * 0.5 + 4, p.y - 15), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)


func _draw_player() -> void:
	var p: Vector2 = player.pos
	draw_circle(p + Vector2(0, 11), 10.0, Color(0.0, 0.0, 0.0, 0.18))
	draw_circle(p, 11.0, Color("f4a8c8"))
	draw_arc(p, 11.0, 0.0, TAU, 32, Color("c060a0"), 1.5)
	var ex := 0.0
	var ey := 0.0
	if player.dir == "left":
		ex = -2.0
	elif player.dir == "right":
		ex = 2.0
	elif player.dir == "up":
		ey = -2.0
	else:
		ey = 1.0
	draw_circle(p + Vector2(-3.5 + ex, -2.0 + ey), 2.6, Color.WHITE)
	draw_circle(p + Vector2(3.5 + ex, -2.0 + ey), 2.6, Color.WHITE)
	draw_circle(p + Vector2(-3.5 + ex, -2.0 + ey), 1.3, Color("333333"))
	draw_circle(p + Vector2(3.5 + ex, -2.0 + ey), 1.3, Color("333333"))
	draw_arc(p + Vector2(0, 2), 3.0, 0.15, PI - 0.15, 16, Color("a04080"), 1.3)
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


func _draw_hud_explore() -> void:
	var base := float(H) + 8.0
	var bw := 190.0
	var bh := 10.0
	_bar(Vector2(10, base), bw, bh, minf(1.0, G.explore_time / EXPLORE_LIMIT), Color("e6a817"), "探索剩余 " + str(int(G.explore_time)) + " 秒")
	var inv := ""
	for q in G.inv.keys():
		if int(G.inv[q]) > 0:
			inv += QUALITIES[q].name + "×" + str(int(G.inv[q])) + " "
	var line1: String = "第" + str(G.day) + "天 · " + _scene(G.cur).name
	if inv != "":
		line1 += "   碎片：" + inv
	draw_string(ui_font, Vector2(220, base + 8), line1, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("26215c"))
	if hint_text != "":
		draw_string(ui_font, Vector2(10, base + 66), hint_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("534ab7"))
	if story_text != "":
		draw_string(ui_font, Vector2(10, base + 84), story_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("5f5e5a"))


func _bar(pos: Vector2, w: float, h: float, ratio: float, color: Color, label: String) -> void:
	draw_rect(Rect2(pos, Vector2(w, h)), Color(0.0, 0.0, 0.0, 0.08))
	draw_rect(Rect2(pos, Vector2(w * clampf(ratio, 0.0, 1.0), h)), color)
	draw_string(ui_font, pos + Vector2(w + 8, h - 1), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("26215c"))


func _draw_world_map() -> void:
	draw_rect(Rect2(0, 0, W, VIEW_H), Color(0.10, 0.10, 0.25, 0.85))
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
		if not explored:
			draw_rect(Rect2(p.x - 42, p.y - 30, 84, 60), Color("d8dae3"))
			draw_rect(Rect2(p.x - 42, p.y - 30, 84, 60), Color("b9bcc7"), false, 2.0)
			draw_string(ui_font, Vector2(p.x - 42, p.y + 6), "？", HORIZONTAL_ALIGNMENT_CENTER, 84.0, 15, Color("aaadba"))
		else:
			var left := p.x - 48.0
			var fill := Color("fff3cf") if cur else Color.WHITE
			var border := Color("e6a817") if cur else Color("cecbf6")
			draw_rect(Rect2(left, p.y - 32, 96, 64), fill)
			draw_rect(Rect2(left, p.y - 32, 96, 64), border, false, 2.0)
			draw_circle(p + Vector2(-34, -20), 5.0, Color("e6a817"))
			draw_string(ui_font, Vector2(left, p.y - 18), s.name, HORIZONTAL_ALIGNMENT_CENTER, 96.0, 13, Color("26215c"))
			var ex_names := []
			for l in LINKS:
				if l.a == s.id or l.b == s.id:
					ex_names.append(CONN[l.type].name)
			draw_string(ui_font, Vector2(left, p.y + 2), "出口：" + "、".join(ex_names), HORIZONTAL_ALIGNMENT_CENTER, 96.0, 10, Color("5f5e5a"))
			if cur:
				draw_string(ui_font, Vector2(left, p.y + 20), "● 你在这里", HORIZONTAL_ALIGNMENT_CENTER, 96.0, 10, Color("e6a817"))
	draw_string(ui_font, Vector2(10, VIEW_H - 20), "连接：地铁线 / 天桥 / 地下通道 / 电梯 ｜ 灰色为未探索 ｜ M 或 ESC 关闭", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)


# ================= 界面 =================

func _hub_btn_rect(i: int) -> Rect2:
	return Rect2(240, 220 + i * 72, 200, 56)


func _draw_hub() -> void:
	draw_rect(Rect2(0, 0, W, VIEW_H), Color(0.96, 0.95, 0.92, 1.0))
	draw_string(ui_font, Vector2(340, 60), "第 " + str(G.day) + " 天 · 出租屋", HORIZONTAL_ALIGNMENT_CENTER, 400.0, 22, Color("26215c"))
	draw_string(ui_font, Vector2(340, 88), "暖黄的灯下，规划今天的行动。", HORIZONTAL_ALIGNMENT_CENTER, 400.0, 13, Color("5f5e5a"))
	var y := 120.0
	draw_string(ui_font, Vector2(120, y), "金钱  ¥" + str(G.money), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("26215c"))
	draw_string(ui_font, Vector2(360, y), "人气  " + str(G.fame), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("26215c"))
	var inv := ""
	for q in G.inv.keys():
		if int(G.inv[q]) > 0:
			inv += QUALITIES[q].name + "×" + str(int(G.inv[q])) + "  "
	draw_string(ui_font, Vector2(120, y + 30), "碎片：" + (inv if inv != "" else "（无，去探索收集）"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("5f5e5a"))
	draw_string(ui_font, Vector2(120, y + 54), "观察记录：" + str(G.notes) + " 张（创作时一次性加成）", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("5f5e5a"))
	var labels := ["外出探索（今天还没出门）", "创作", "商店"]
	for i in labels.size():
		var r := _hub_btn_rect(i)
		var hover := r.has_point(get_global_mouse_position())
		draw_rect(r, Color("f4c542") if hover else Color(1.0, 0.95, 0.78, 1.0))
		draw_rect(r, Color("c060a0"), false, 2.0)
		draw_string(ui_font, r.get_center() + Vector2(0, 6), labels[i], HORIZONTAL_ALIGNMENT_CENTER, 180.0, 16, Color("26215c"))
	draw_string(ui_font, Vector2(10, VIEW_H - 24), "E 探索 · C 创作 · B 商店 · 或鼠标点击按钮", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("5f5e5a"))
	if story_text != "":
		draw_string(ui_font, Vector2(340, 440), story_text, HORIZONTAL_ALIGNMENT_CENTER, 500.0, 13, Color("c060a0"))


func _draw_practice_ui() -> void:
	draw_rect(Rect2(0, 0, W, VIEW_H), Color(0.08, 0.08, 0.12, 0.55))
	var node = practice_active
	if node == null:
		return
	var d = node.data
	var q: String = d.quality
	draw_string(ui_font, Vector2(340, 150), "正在帮助「" + d.name + "」", HORIZONTAL_ALIGNMENT_CENTER, 500.0, 18, Color("e6a817"))
	draw_string(ui_font, Vector2(340, 182), d.desc, HORIZONTAL_ALIGNMENT_CENTER, 500.0, 13, Color(1.0, 1.0, 1.0, 0.9))
	var total: float = d.time
	var ratio := clampf(1.0 - practice_time / total, 0.0, 1.0)
	var bar := Rect2(140, 220, 400, 26)
	draw_rect(bar, Color(0.0, 0.0, 0.0, 0.3))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), Color("e6a817"))
	draw_string(ui_font, Vector2(340, 280), "连点 E 或鼠标，可以帮奶龙更快完成", HORIZONTAL_ALIGNMENT_CENTER, 500.0, 14, Color.WHITE)
	draw_string(ui_font, Vector2(340, 320), "品质：" + QUALITIES[q].name + " 碎片（品质由这件事决定，不会因 QTE 改变）", HORIZONTAL_ALIGNMENT_CENTER, 500.0, 12, Color("e6a817"))


func _draw_observe_ui() -> void:
	draw_rect(Rect2(0, 0, W, VIEW_H), Color(0.08, 0.08, 0.12, 0.55))
	var node = practice_active
	if node == null:
		return
	var d = node.data
	var card := Rect2(110, 130, 460, 190)
	draw_rect(card, Color(1.0, 0.97, 0.86, 0.95))
	draw_rect(card, Color("e6a817"), false, 3.0)
	draw_string(ui_font, Vector2(card.position.x + 30, card.position.y + 34), "你看见了「" + d.name + "」", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("26215c"))
	draw_string(ui_font, Vector2(card.position.x + 30, card.position.y + 66), d.desc, HORIZONTAL_ALIGNMENT_LEFT, 400.0, 13, Color("5f5e5a"))
	var emo: String = d.emotion
	var ec := Color(EMOTIONS[emo].color)
	draw_string(ui_font, Vector2(card.position.x + 30, card.position.y + 120), "标签背后，藏着「" + EMOTIONS[emo].name + "」", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ec)
	draw_circle(Vector2(340, 400), 30.0, Color("f4c542"))
	draw_arc(Vector2(340, 400), 30.0, 0.0, TAU, 32, Color("c060a0"), 2.0)
	draw_circle(Vector2(330, 394), 6.0, Color.WHITE)
	draw_circle(Vector2(350, 394), 6.0, Color.WHITE)
	draw_circle(Vector2(330, 394), 3.0, Color("333333"))
	draw_circle(Vector2(350, 394), 3.0, Color("333333"))
	draw_arc(Vector2(340, 404), 10.0, 0.15, PI - 0.15, 16, Color("a04080"), 2.0)
	draw_string(ui_font, Vector2(340, 446), "奶龙想，也许它需要被看见。", HORIZONTAL_ALIGNMENT_CENTER, 400.0, 12, Color("26215c"))
	draw_string(ui_font, Vector2(10, VIEW_H - 24), "E 记住这份看见（获得观察记录） · ESC 离开", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)


func _craft_note_rect() -> Rect2:
	return Rect2(120, 260, 440, 56)


func _craft_ok_rect() -> Rect2:
	return Rect2(240, 360, 200, 56)


func _draw_craft_ui() -> void:
	draw_rect(Rect2(0, 0, W, VIEW_H), Color(0.08, 0.08, 0.12, 0.55))
	draw_string(ui_font, Vector2(340, 70), "创作", HORIZONTAL_ALIGNMENT_CENTER, 400.0, 20, Color("e6a817"))
	var total_value := 0
	var inv := ""
	for q in G.inv.keys():
		var cnt := int(G.inv[q])
		if cnt > 0:
			inv += QUALITIES[q].name + "×" + str(cnt) + "  "
			total_value += cnt * int(QUALITIES[q].value)
	draw_string(ui_font, Vector2(120, 130), "主素材（碎片）：" + (inv if inv != "" else "（空）"), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
	draw_string(ui_font, Vector2(120, 160), "基础价值：" + str(total_value), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
	var nr := _craft_note_rect()
	draw_rect(nr, Color("9370db") if craft_use_note else Color(0.0, 0.0, 0.0, 0.3))
	draw_rect(nr, Color("cecbf6"), false, 2.0)
	var note_txt := "观察记录插槽（有 " + str(G.notes) + " 张，点击勾选使用 1 张，价值 ×1.5）"
	if craft_use_note:
		note_txt = "已使用 1 张观察记录，价值 ×1.5"
	draw_string(ui_font, nr.get_center() + Vector2(0, 5), note_txt, HORIZONTAL_ALIGNMENT_CENTER, 400.0, 13, Color.WHITE)
	var preview := total_value
	if craft_use_note and G.notes > 0:
		preview = int(total_value * 1.5)
	draw_string(ui_font, Vector2(120, 340), "预计获得：金钱 +" + str(preview) + "，人气 +" + str(preview), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("e6a817"))
	var ok := _craft_ok_rect()
	draw_rect(ok, Color("f4c542"))
	draw_rect(ok, Color("c060a0"), false, 2.0)
	draw_string(ui_font, ok.get_center() + Vector2(0, 6), "确认创作", HORIZONTAL_ALIGNMENT_CENTER, 180.0, 16, Color("26215c"))
	draw_string(ui_font, Vector2(10, VIEW_H - 24), "E 确认 · ESC 返回 · 空格切换观察记录", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)


func _draw_shop_ui() -> void:
	draw_rect(Rect2(0, 0, W, VIEW_H), Color(0.08, 0.08, 0.12, 0.55))
	draw_string(ui_font, Vector2(340, 200), "商店", HORIZONTAL_ALIGNMENT_CENTER, 400.0, 24, Color("e6a817"))
	draw_string(ui_font, Vector2(340, 250), "商品与货币体系尚未设计，先留个入口。", HORIZONTAL_ALIGNMENT_CENTER, 500.0, 14, Color.WHITE)
	draw_string(ui_font, Vector2(10, VIEW_H - 24), "ESC 返回", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)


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
