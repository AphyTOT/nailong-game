extends Node2D

# 奶龙 · 三幕玩法 + 地图 原型（Godot 4.2+）
# 程序化生成 + _draw 渲染，无外部资源依赖，开箱即可运行。

const TILE := 32
const COLS := 20
const ROWS := 12
const W := COLS * TILE
const H := ROWS * TILE
const VIEW_H := 520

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

var EMOTIONS := {
	"tired": {"name": "疲惫", "color": "5f9ea0", "icon": "疲"},
	"polite": {"name": "客套", "color": "b8860b", "icon": "礼"},
	"relax": {"name": "放松", "color": "3cb371", "icon": "松"},
	"lonely": {"name": "孤独", "color": "9370db", "icon": "独"},
	"fest": {"name": "热闹", "color": "dc143c", "icon": "热"},
	"fake": {"name": "假笑", "color": "9aa0a6", "icon": "假"},
}

var ACTS := [
	{"id": 1, "name": "看见", "tint": Color(1.0, 0.97, 0.78, 0.10)},
	{"id": 2, "name": "听懂", "tint": Color(1.0, 0.71, 0.47, 0.12)},
	{"id": 3, "name": "发声", "tint": Color(1.0, 0.55, 0.78, 0.10)},
]

var CONN := {
	"elevator": {"name": "电梯", "color": "8a5a2b"},
	"metro": {"name": "地铁线", "color": "5b7fa6"},
	"bridge": {"name": "天桥", "color": "c9a227"},
	"underpass": {"name": "地下通道", "color": "7a6fb0"},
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

var THEME_BUILD := {
	"home": {"office": 0, "park": 1, "station": 0, "shop": 0},
	"office": {"office": 3, "park": 0, "station": 0, "shop": 1},
	"station": {"office": 0, "park": 0, "station": 3, "shop": 1},
	"shop": {"office": 0, "park": 0, "station": 1, "shop": 3},
	"bridge": {"office": 0, "park": 3, "station": 0, "shop": 0},
}

var NPC_POOL := [
	{"sur": "fake", "real": "tired", "line": "强撑着笑脸的上班族，其实已经累得说不出话。"},
	{"sur": "fake", "real": "lonely", "line": "对谁都客客气气的路人，深夜才敢承认自己很孤独。"},
	{"sur": "polite", "real": "lonely", "line": "礼貌地点头，转身却是一个人。"},
	{"sur": "fest", "real": "tired", "line": "在热闹里努力合群的人，散场后格外累。"},
	{"sur": "relax", "real": "relax", "line": "真的放松下来的人，笑是发自内心的。"},
	{"sur": "tired", "real": "tired", "line": "毫不掩饰疲惫的人，反而最容易坦诚。"},
]

var G := {}
var map: Array = []
var shards: Array = []
var npcs: Array = []
var exits: Array = []
var home: Dictionary = {}
var player: Dictionary = {}
var floats: Array = []
var wave_fx: Array = []
var paused := false
var minimap := false
var world_map_open := false
var charge_shard = null
var hint_text := ""
var story_text := ""
var hint_t := 0.0
var story_t := 0.0
var drag_start := Vector2.ZERO
var drag_cur := Vector2.ZERO
var target := Vector2.ZERO
var has_target := false
var rng := RandomNumberGenerator.new()

# —— 互动界面状态 ——
var ui_mode := "none"  # none / observe / craft / choice
var observe_npcs: Array = []
var observe_idx := 0
var craft_icons := ["微笑", "大笑", "拥抱", "陪伴", "沉默"]
var craft_seq: Array = []
var drag_from := -1
var drag_from_seq := -1
var drag_pos := Vector2.ZERO
var choices: Array = []
var choice_idx := 0
var ui_anim := 0.0


func _ready() -> void:
	rng.randomize()
	ui_font = SystemFont.new()
	ui_font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei", "PingFang SC", "Noto Sans CJK SC", "sans-serif"])
	_start()


func _start() -> void:
	G = {"act": 1, "cur": "home", "explored": {"home": true}, "inv": {}, "wave": 0.0, "energy": 100.0, "mood": 100.0}
	player = {"pos": Vector2.ZERO, "dir": "down", "collapsed": false}
	_gen_scene("home")
	paused = false
	minimap = false
	world_map_open = false
	_hint("点击画面走过去 · 按住拖动当摇杆 · E 互动/采集/创作/跨场景 · M 世界地图 · Tab 小地图")
	_story("第一幕：观察这座城市里，每个人头顶的情绪。")


func _input(event: InputEvent) -> void:
	if ui_mode != "none":
		_input_ui(event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_E:
				_interact()
			KEY_Q:
				_try_wave()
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
			KEY_1:
				_set_act(1)
			KEY_2:
				_set_act(2)
			KEY_3:
				_set_act(3)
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


func _process(delta: float) -> void:
	if ui_mode == "none" and not paused:
		_update(delta)
	if ui_mode != "none":
		ui_anim = minf(1.0, ui_anim + delta * 4.0)
	else:
		ui_anim = 0.0
	queue_redraw()


func _update(delta: float) -> void:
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
	var moving := move.length() > 0.01
	if _at_home():
		G.energy = minf(100.0, G.energy + 6.0 * delta)
	elif moving:
		G.energy = maxf(0.0, G.energy - 1.2 * delta)
	else:
		G.energy = maxf(0.0, G.energy - 0.3 * delta)
	if G.energy <= 0.0 and not player.collapsed:
		player.collapsed = true
		if not home.is_empty():
			player.pos = Vector2(home.x * TILE + TILE * 0.5, home.y * TILE + TILE * 0.5)
		G.energy = 35.0
		G.mood = maxf(0.0, G.mood - 8.0)
		_hint("奶龙累瘫了 情绪-8")
		_float(player.pos.x, player.pos.y - 14.0, "累瘫", "d85a30")
	charge_shard = null
	var nd := 28.0 * 28.0
	for s in shards:
		if s.picked:
			continue
		var d: float = (s.pos - player.pos).length_squared()
		if d < nd:
			nd = d
			charge_shard = s
	for n in npcs:
		n.bob = n.bob + delta * 2.0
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
	for w in wave_fx:
		w.r = w.r + 140.0 * delta
	var keepw := []
	for w in wave_fx:
		if w.r < 260.0:
			keepw.append(w)
	wave_fx = keepw
	if hint_t > 0.0:
		hint_t -= delta
		if hint_t <= 0.0:
			hint_text = ""
	if story_t > 0.0:
		story_t -= delta
		if story_t <= 0.0:
			story_text = ""


func _scene(id: String) -> Dictionary:
	for s in SCENES:
		if s.id == id:
			return s
	return SCENES[0]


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
	_gen_npc()
	_gen_shards()
	if not home.is_empty():
		player.pos = Vector2(home.x * TILE + TILE * 0.5, home.y * TILE + TILE * 0.5)
	else:
		player.pos = Vector2(hx * TILE + TILE * 0.5, hy * TILE + TILE * 0.5)
	G.explored[id] = true
	has_target = false
	drag_start = Vector2.ZERO
	drag_cur = Vector2.ZERO
	_hint("你来到了「" + sc.name + "」")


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


func _gen_npc() -> void:
	npcs = []
	var pool := NPC_POOL.duplicate()
	pool.shuffle()
	for i in range(min(4, pool.size())):
		var d = pool[i]
		var placed := false
		for _tr in range(80):
			if placed:
				break
			var x := 2 + rng.randi_range(0, COLS - 5)
			var y := 2 + rng.randi_range(0, ROWS - 5)
			if map[y][x] != T_GRASS:
				continue
			npcs.append({
				"pos": Vector2(x * TILE + TILE * 0.5, y * TILE + TILE * 0.5),
				"sur": d.sur, "real": d.real, "line": d.line,
				"revealed": false, "bob": rng.randf() * 6.28,
			})
			placed = true


func _gen_shards() -> void:
	shards = []
	var types := ["tired", "polite", "relax", "lonely", "fest"]
	for _i in range(8):
		var placed := false
		for _tr in range(40):
			if placed:
				break
			var x := 1 + rng.randi_range(0, COLS - 3)
			var y := 1 + rng.randi_range(0, ROWS - 3)
			if map[y][x] != T_GRASS:
				continue
			var t: String = types[rng.randi_range(0, types.size() - 1)]
			shards.append({"pos": Vector2(x * TILE + TILE * 0.5, y * TILE + TILE * 0.5), "type": t, "picked": false, "bob": rng.randf() * 6.28})
			placed = true


func _nearest_npc():
	var best = null
	var bd := 40.0 * 40.0
	for n in npcs:
		var d: float = (n.pos - player.pos).length_squared()
		if d < bd:
			bd = d
			best = n
	return best


func _on_exit():
	var gx := floori(player.pos.x / float(TILE))
	var gy := floori(player.pos.y / float(TILE))
	for ex in exits:
		if ex.x == gx and ex.y == gy:
			return ex
	return null


func _interact() -> void:
	if world_map_open:
		_close_world_map()
		return
	var ex = _on_exit()
	if ex != null:
		_gen_scene(ex.to)
		return
	var near := _near_npcs()
	if near.size() > 0:
		if G.act >= 3:
			_open_choice(near)
		else:
			_open_observe(near)
		return
	if charge_shard != null:
		var s = charge_shard
		s.picked = true
		G.inv[s.type] = int(G.inv.get(s.type, 0)) + 1
		G.mood = minf(100.0, G.mood + 2.0)
		_hint("采集「" + EMOTIONS[s.type].name + "」+1")
		_float(player.pos.x, player.pos.y - 14.0, "+" + EMOTIONS[s.type].name, EMOTIONS[s.type].color)
		charge_shard = null
		return
	if _at_home():
		_open_craft()
		return
	_hint("这里没有可互动的东西")


func _do_craft() -> void:
	var total := 0
	for k in G.inv.keys():
		total += int(G.inv[k])
		G.inv[k] = 0
	if total == 0:
		_hint("还没有碎片，先去观察采集")
		return
	var bonus := 0
	if craft_seq.size() >= 3:
		bonus = 10
	G.wave = G.wave + total * 5.0 + bonus
	G.mood = minf(100.0, G.mood + 6.0)
	if bonus > 0:
		_story("你用 " + str(total) + " 个碎片创作了一件作品，编排完整、灵感迸发。")
	else:
		_story("你用 " + str(total) + " 个碎片创作了一件作品。")
	_hint("创作完成！声波 +" + str(total * 5 + bonus))
	_float(player.pos.x, player.pos.y - 16.0, "创作 声波+" + str(total * 5 + bonus), "e6a817")
	if G.wave >= 50.0 and G.act < 2:
		_set_act(2)
	if G.wave >= 100.0 and G.act < 3:
		_set_act(3)
	craft_seq = []


func _near_npcs() -> Array:
	var out: Array = []
	for n in npcs:
		if (n.pos - player.pos).length() < 48.0:
			out.append(n)
	return out


func _open_observe(near: Array) -> void:
	ui_mode = "observe"
	observe_npcs = near
	observe_idx = 0
	ui_anim = 0.0


func _open_craft() -> void:
	ui_mode = "craft"
	craft_seq = []
	drag_from = -1
	drag_from_seq = -1
	ui_anim = 0.0


func _open_choice(near: Array) -> void:
	ui_mode = "choice"
	observe_npcs = near
	choice_idx = 0
	choices = [
		{"icon": "伴", "text": "静静地陪着它"},
		{"icon": "笑", "text": "试着逗它笑"},
		{"icon": "默", "text": "只是待着，什么也不说"},
		{"icon": "传", "text": "把笑传出去"},
	]
	ui_anim = 0.0


func _reveal_npc(n, _mode: int) -> void:
	n.revealed = true
	if n.sur != n.real:
		G.inv[n.real] = int(G.inv.get(n.real, 0)) + 2
		G.mood = minf(100.0, G.mood + 4.0)
		_story("你听懂了——「" + EMOTIONS[n.sur].name + "」背后其实是「" + EMOTIONS[n.real].name + "」。")
		_hint("揭示真实情绪「" + EMOTIONS[n.real].name + "」碎片+2")
		_float(n.pos.x, n.pos.y - 20.0, "真相·" + EMOTIONS[n.real].name, "3cb371")
	else:
		G.inv[n.real] = int(G.inv.get(n.real, 0)) + 1
		G.mood = minf(100.0, G.mood + 3.0)
		_hint("真实的" + EMOTIONS[n.real].name + "，碎片+1")


func _apply_choice(n, idx: int) -> void:
	var c = choices[idx]
	if idx == 3:
		for m in npcs:
			if not m.revealed:
				m.revealed = true
				G.inv[m.real] = int(G.inv.get(m.real, 0)) + 1
		G.mood = maxf(0.0, G.mood - 5.0)
		wave_fx.append({"pos": player.pos, "r": 8.0})
		_story("你把笑传了出去，让每个人的真实情绪浮出水面。")
	else:
		n.revealed = true
		G.inv[n.real] = int(G.inv.get(n.real, 0)) + 2
		G.mood = minf(100.0, G.mood + 4.0)
		_story("你选择「" + c.text + "」，它放下了防备。")


func _input_ui(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				_ui_cancel()
			KEY_E:
				_ui_confirm()
			KEY_LEFT, KEY_A:
				_ui_move(-1)
			KEY_RIGHT, KEY_D:
				_ui_move(1)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_ui_mouse_down(get_global_mouse_position())
		else:
			_ui_mouse_up(get_global_mouse_position())
	elif event is InputEventMouseMotion:
		_ui_mouse_move(get_global_mouse_position())


func _ui_move(dir: int) -> void:
	if ui_mode == "observe" and observe_npcs.size() > 1:
		observe_idx = (observe_idx + dir + observe_npcs.size()) % observe_npcs.size()
	elif ui_mode == "choice":
		choice_idx = (choice_idx + dir + choices.size()) % choices.size()


func _ui_confirm() -> void:
	if ui_mode == "observe":
		_reveal_npc(observe_npcs[observe_idx], 1)
		ui_mode = "none"
	elif ui_mode == "choice":
		_apply_choice(observe_npcs[0], choice_idx)
		ui_mode = "none"
	elif ui_mode == "craft":
		_do_craft()
		ui_mode = "none"


func _ui_cancel() -> void:
	ui_mode = "none"
	drag_from = -1
	drag_from_seq = -1


func _ui_mouse_down(pos: Vector2) -> void:
	if ui_mode == "observe":
		_ui_confirm()
	elif ui_mode == "choice":
		_ui_confirm()
	elif ui_mode == "craft":
		for i in craft_icons.size():
			var r := _craft_belt_rect(i)
			if r.has_point(pos):
				drag_from = i
				drag_pos = pos
				return
		for i in craft_seq.size():
			var r := _craft_slot_rect(i)
			if r.has_point(pos):
				drag_from_seq = i
				drag_pos = pos
				return


func _ui_mouse_move(pos: Vector2) -> void:
	drag_pos = pos


func _ui_mouse_up(pos: Vector2) -> void:
	if ui_mode != "craft":
		return
	if drag_from >= 0:
		if _craft_grid_rect().has_point(pos) and craft_seq.size() < 5:
			craft_seq.append(drag_from)
		drag_from = -1
	elif drag_from_seq >= 0:
		if not _craft_grid_rect().has_point(pos):
			craft_seq.remove_at(drag_from_seq)
		drag_from_seq = -1


func _craft_grid_rect() -> Rect2:
	return Rect2(60, 130, 560, 90)


func _craft_slot_rect(i: int) -> Rect2:
	return Rect2(60 + i * 104, 130, 88, 90)


func _craft_belt_rect(i: int) -> Rect2:
	return Rect2(60 + i * 118, 360, 102, 80)


func _draw_arrow(from: Vector2, to: Vector2) -> void:
	var dir := (to - from).normalized()
	var p2 := to - dir.rotated(0.4) * 12.0
	var p3 := to - dir.rotated(-0.4) * 12.0
	draw_colored_polygon(PackedVector2Array([to, p2, p3]), Color("e6a817"))


func _try_wave() -> void:
	if G.act < 3:
		_hint("第三幕才拥有狂笑声波")
		return
	if G.wave < 30.0:
		_hint("声波能量不足（需30，创作可累积）")
		return
	G.wave = G.wave - 30.0
	G.mood = maxf(0.0, G.mood - 8.0)
	wave_fx.append({"pos": player.pos, "r": 8.0})
	for n in npcs:
		if not n.revealed:
			n.revealed = true
			G.inv[n.real] = int(G.inv.get(n.real, 0)) + 1
	_story("狂笑声波扩散开来，让每个人的真实情绪浮出水面。")
	_hint("狂笑声波！情绪共振")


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


func _set_act(a: int) -> void:
	G.act = a
	_story(ACTS[a - 1].name + "幕")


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


func _draw() -> void:
	if G.is_empty():
		return
	for y in ROWS:
		for x in COLS:
			_draw_tile(x, y, map[y][x])
	for s in shards:
		_draw_shard(s)
	for n in npcs:
		_draw_npc(n)
	_draw_player()
	draw_rect(Rect2(0, 0, W, H), ACTS[G.act - 1].tint)
	for w in wave_fx:
		draw_arc(w.pos, w.r, 0.0, TAU, 64, Color("e6a817"), 4.0)
		draw_arc(w.pos, w.r * 0.75, 0.0, TAU, 48, Color(1.0, 0.32, 0.49, 0.4), 2.0)
	for f in floats:
		var c := Color(f.color)
		c.a = clampf(f.life, 0.0, 1.0)
		draw_string(ui_font, f.pos, f.text, HORIZONTAL_ALIGNMENT_CENTER, -1, 12, c)
	_draw_near_hint()
	if minimap:
		_draw_minimap()
	_draw_hud()
	if world_map_open:
		_draw_world_map()
	if ui_mode == "observe":
		_draw_observe_ui()
	elif ui_mode == "craft":
		_draw_craft_ui()
	elif ui_mode == "choice":
		_draw_choice_ui()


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


func _draw_shard(s) -> void:
	if s.picked:
		return
	var col := Color(EMOTIONS[s.type].color)
	var yoff := sin(s.bob) * 3.0
	var glow: bool = s == charge_shard
	var r := 15.0 if glow else 12.0
	var p: Vector2 = s.pos + Vector2(0, yoff)
	draw_circle(p, r, Color(col.r, col.g, col.b, 0.3 if glow else 0.2))
	var pts := PackedVector2Array([p + Vector2(0, -8), p + Vector2(8, 0), p + Vector2(0, 8), p + Vector2(-8, 0)])
	draw_colored_polygon(pts, col)
	draw_string(ui_font, p + Vector2(-3, 3), EMOTIONS[s.type].icon, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)


func _draw_npc(n) -> void:
	var p: Vector2 = n.pos + Vector2(0, sin(n.bob) * 2.0)
	draw_circle(p + Vector2(0, 12), 9.0, Color(0.0, 0.0, 0.0, 0.15))
	draw_circle(p, 9.0, Color("7fb2c9"))
	draw_arc(p, 9.0, 0.0, TAU, 32, Color("5b8ca6"), 1.2)
	draw_circle(p + Vector2(-3, -2), 2.0, Color.WHITE)
	draw_circle(p + Vector2(3, -2), 2.0, Color.WHITE)
	draw_circle(p + Vector2(-3, -2), 1.0, Color("333333"))
	draw_circle(p + Vector2(3, -2), 1.0, Color("333333"))
	var label: String = n.real if n.revealed else n.sur
	var label_name: String = EMOTIONS[label].name
	var col := Color(EMOTIONS[label].color)
	var fsize := 9
	var w := ui_font.get_string_size(label_name, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x + 8.0
	draw_rect(Rect2(p.x - w * 0.5, p.y - 22, w, 14), Color(0.08, 0.08, 0.16, 0.75))
	draw_string(ui_font, Vector2(p.x - w * 0.5 + 4, p.y - 13), label_name, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)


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
		var n = _nearest_npc()
		if n != null:
			if n.revealed:
				msg = "E 互动（已懂·" + EMOTIONS[n.real].name + "）"
			else:
				msg = "E 互动（揭示真实情绪）"
		elif charge_shard != null:
			msg = "E 采集碎片"
		elif _at_home():
			msg = "E 创作（消耗碎片累积声波）"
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
	for n in npcs:
		draw_rect(Rect2(mx + n.pos.x / TILE * cw - 1.5, my + n.pos.y / TILE * ch - 1.5, 3, 3), Color("7fb2c9"))
	for s in shards:
		if s.picked:
			continue
		draw_rect(Rect2(mx + s.pos.x / TILE * cw - 1, my + s.pos.y / TILE * ch - 1, 2, 2), Color(EMOTIONS[s.type].color))
	var pc := Vector2(mx + player.pos.x / TILE * cw, my + player.pos.y / TILE * ch)
	draw_circle(pc, 3.0, Color("f4a8c8"))
	draw_arc(pc, 3.0, 0.0, TAU, 16, Color.WHITE, 1.0)
	draw_string(ui_font, Vector2(mx, my + mh + 12), "小地图", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)


func _draw_hud() -> void:
	var base := float(H) + 8.0
	var bw := 190.0
	var bh := 10.0
	_bar(Vector2(10, base), bw, bh, G.energy / 100.0, Color("d85a30"), "精力 " + str(int(G.energy)))
	_bar(Vector2(10, base + 20), bw, bh, G.mood / 100.0, Color("0f6e56"), "情绪 " + str(int(G.mood)))
	_bar(Vector2(10, base + 40), bw, bh, minf(1.0, G.wave / 100.0), Color("e6a817"), "声波 " + str(int(G.wave)))
	var sc := _scene(G.cur)
	var inv := ""
	for k in G.inv.keys():
		if int(G.inv[k]) > 0:
			inv += EMOTIONS[k].icon + "×" + str(int(G.inv[k])) + " "
	var line1: String = "第" + str(G.act) + "幕·" + ACTS[G.act - 1].name + "   " + sc.name
	if inv != "":
		line1 += "   " + inv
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


func _draw_observe_ui() -> void:
	draw_rect(Rect2(0, 0, W, VIEW_H), Color(0.08, 0.08, 0.12, 0.55))
	var n = observe_npcs[observe_idx]
	var card := Rect2(90, 120, 500, 200)
	draw_rect(card, Color(1.0, 0.97, 0.86, 0.95))
	draw_rect(card, Color("e6a817"), false, 3.0)
	var ax := card.position.x + 50.0
	var ay := card.position.y + 60.0
	draw_circle(Vector2(ax, ay), 28.0, Color("7fb2c9"))
	draw_arc(Vector2(ax, ay), 28.0, 0.0, TAU, 32, Color("5b8ca6"), 2.0)
	draw_circle(Vector2(ax - 10, ay - 6), 4.0, Color.WHITE)
	draw_circle(Vector2(ax + 10, ay - 6), 4.0, Color.WHITE)
	draw_circle(Vector2(ax - 10, ay - 6), 2.0, Color("333333"))
	draw_circle(Vector2(ax + 10, ay - 6), 2.0, Color("333333"))
	var label: String = n.sur
	var label_name: String = EMOTIONS[label].name
	var line: String = n.line
	var lc := Color(EMOTIONS[label].color)
	var lw := ui_font.get_string_size(label_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 20.0
	draw_rect(Rect2(ax - lw * 0.5, ay + 36, lw, 26), lc)
	draw_string(ui_font, Vector2(ax - lw * 0.5 + 10, ay + 54), label_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
	draw_string(ui_font, Vector2(ax + 50, ay - 24), "它头顶写着「" + label_name + "」", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("26215c"))
	draw_string(ui_font, Vector2(ax + 50, ay), line, HORIZONTAL_ALIGNMENT_LEFT, 380.0, 13, Color("5f5e5a"))
	var from := Vector2(card.position.x + card.size.x * 0.5, card.position.y + card.size.y)
	var to: Vector2 = n.pos
	draw_line(from, to, Color("e6a817"), 3.0)
	_draw_arrow(from, to)
	var rx := 340.0
	var ry := 400.0
	draw_circle(Vector2(rx, ry), 30.0, Color("f4c542"))
	draw_arc(Vector2(rx, ry), 30.0, 0.0, TAU, 32, Color("c060a0"), 2.0)
	draw_circle(Vector2(rx - 10, ry - 6), 6.0, Color.WHITE)
	draw_circle(Vector2(rx + 10, ry - 6), 6.0, Color.WHITE)
	draw_circle(Vector2(rx - 10, ry - 6), 3.0, Color("333333"))
	draw_circle(Vector2(rx + 10, ry - 6), 3.0, Color("333333"))
	draw_arc(Vector2(rx, ry + 4), 10.0, 0.15, PI - 0.15, 16, Color("a04080"), 2.0)
	draw_string(ui_font, Vector2(rx, ry + 44), "奶龙想更靠近一点", HORIZONTAL_ALIGNMENT_CENTER, 200.0, 12, Color("26215c"))
	if observe_npcs.size() > 1:
		draw_string(ui_font, Vector2(10, VIEW_H - 52), "附近还有 " + str(observe_npcs.size() - 1) + " 个人（←→ 切换）", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("e6a817"))
	draw_string(ui_font, Vector2(10, VIEW_H - 28), "E 揭示真实情绪 · ESC 关闭", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)


func _draw_craft_ui() -> void:
	draw_rect(Rect2(0, 0, W, VIEW_H), Color(0.08, 0.08, 0.12, 0.55))
	draw_string(ui_font, Vector2(60, 70), "今晚创作 · 笑计划表", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("e6a817"))
	draw_rect(_craft_grid_rect(), Color(1.0, 1.0, 1.0, 0.08))
	draw_rect(_craft_grid_rect(), Color("e6a817"), false, 2.0)
	for i in 5:
		var r := _craft_slot_rect(i)
		draw_rect(r, Color(1.0, 1.0, 1.0, 0.05))
		draw_rect(r, Color(1.0, 1.0, 1.0, 0.25), false, 1.0)
	for i in craft_seq.size():
		var r := _craft_slot_rect(i)
		draw_circle(r.get_center(), 30.0, Color("f4c542"))
		draw_arc(r.get_center(), 30.0, 0.0, TAU, 32, Color("c060a0"), 2.0)
		draw_string(ui_font, r.get_center() + Vector2(0, 6), craft_icons[craft_seq[i]], HORIZONTAL_ALIGNMENT_CENTER, 60.0, 14, Color("26215c"))
	for i in craft_icons.size():
		var r := _craft_belt_rect(i)
		var hover := drag_from == i
		draw_rect(r, Color(1.0, 0.97, 0.86, 0.95))
		draw_rect(r, Color("e6a817") if hover else Color("cecbf6"), false, 2.0)
		draw_string(ui_font, r.get_center() + Vector2(0, 4), craft_icons[i], HORIZONTAL_ALIGNMENT_CENTER, 80.0, 16, Color("26215c"))
	draw_string(ui_font, Vector2(60, 340), "创作带（拖到上方编排区）", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("5f5e5a"))
	if drag_from >= 0:
		draw_circle(drag_pos, 30.0, Color("f4c542"))
		draw_arc(drag_pos, 30.0, 0.0, TAU, 32, Color("c060a0"), 2.0)
		draw_string(ui_font, drag_pos + Vector2(0, 6), craft_icons[drag_from], HORIZONTAL_ALIGNMENT_CENTER, 60.0, 14, Color("26215c"))
	var total := 0
	for k in G.inv.keys():
		total += int(G.inv[k])
	draw_string(ui_font, Vector2(60, VIEW_H - 44), "碎片：" + str(total) + " ｜ 排满 3 个以上有灵感加成", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("26215c"))
	draw_string(ui_font, Vector2(60, VIEW_H - 24), "E 创作 · ESC 取消 · 鼠标拖拽笑动作到编排区", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)


func _draw_choice_ui() -> void:
	draw_rect(Rect2(0, 0, W, VIEW_H), Color(0.08, 0.08, 0.12, 0.55))
	var cx := 340.0
	var cy := 250.0
	draw_circle(Vector2(cx, cy), 34.0, Color("f4c542"))
	draw_arc(Vector2(cx, cy), 34.0, 0.0, TAU, 32, Color("c060a0"), 2.5)
	draw_circle(Vector2(cx - 12, cy - 6), 6.0, Color.WHITE)
	draw_circle(Vector2(cx + 12, cy - 6), 6.0, Color.WHITE)
	draw_circle(Vector2(cx - 12, cy - 6), 3.0, Color("333333"))
	draw_circle(Vector2(cx + 12, cy - 6), 3.0, Color("333333"))
	draw_arc(Vector2(cx, cy + 6), 12.0, 0.15, PI - 0.15, 16, Color("a04080"), 2.0)
	draw_string(ui_font, Vector2(cx, cy - 50), "笑，是一种选择", HORIZONTAL_ALIGNMENT_CENTER, 300.0, 16, Color("26215c"))
	var radius := 130.0
	var n := choices.size()
	for i in n:
		var ang := -PI / 2.0 + i * (TAU / n)
		var pos := Vector2(cx, cy) + Vector2(cos(ang), sin(ang)) * radius
		var selected := i == choice_idx
		var cw := 150.0 if selected else 130.0
		var ch := 70.0 if selected else 60.0
		var card := Rect2(pos.x - cw * 0.5, pos.y - ch * 0.5, cw, ch)
		var icon: String = choices[i].icon
		var text: String = choices[i].text
		if selected:
			draw_circle(pos, cw * 0.5 + 10.0, Color(1.0, 0.85, 0.4, 0.25))
		draw_rect(card, Color(1.0, 0.97, 0.86, 0.95))
		draw_rect(card, Color("e6a817") if selected else Color("cecbf6"), false, 3.0 if selected else 2.0)
		draw_string(ui_font, Vector2(card.position.x, card.position.y + 24), icon, HORIZONTAL_ALIGNMENT_CENTER, cw, 20, Color("c060a0"))
		draw_string(ui_font, Vector2(card.position.x, card.position.y + 50), text, HORIZONTAL_ALIGNMENT_CENTER, cw, 12, Color("26215c"))
	draw_string(ui_font, Vector2(10, VIEW_H - 24), "↑↓←→ 选择 · E 确认 · ESC 关闭", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
