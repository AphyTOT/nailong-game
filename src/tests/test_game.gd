extends SceneTree
## 运行：godot --headless --path src --script res://tests/test_game.gd

var failures: int = 0
var checks: int = 0
var game = null


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("TEST FAILED: " + message)


func _find_practice(event_id: String):
	for node in game.practice_nodes:
		if node.data.id == event_id:
			return node
	return null


func _find_observe_scene() -> String:
	for scene_id in game.daily_observe_scenes:
		game._gen_scene(scene_id)
		if not game.observe_nodes.is_empty():
			return scene_id
	return ""


func _snapshot_practice_positions() -> Array:
	var positions := []
	for node in game.practice_nodes:
		positions.append(node.pos)
	return positions


func _run() -> void:
	root.size = Vector2i(680, 520)
	var scene: PackedScene = load("res://main.tscn")
	game = scene.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	_check(game.G.phase == "hub", "启动进入出租屋")
	_check(game.game_ui.pages.hub.visible, "出租屋 UI 可见")
	_check(game.explore_limit >= 30.0 and game.explore_limit <= 40.0, "探索时长在 30-40 秒")
	_check(game.W > 680 and game.H > 520, "地图大于初始镜头视野")
	_check(game.daily_observe_scenes.size() == 3, "每天恰好生成 3 个观察场景")
	_check(_unique_count(game.daily_observe_scenes) == 3, "每日观察场景互不重复")

	game.game_ui.explore_button.pressed.emit()
	_check(game.G.phase == "explore", "出租屋探索按钮真实触发探索")
	_check(is_equal_approx(game.G.explore_time, game.explore_limit), "探索倒计时使用配置值")
	_check(game.camera.position.is_equal_approx(game.player.pos), "进入场景后镜头定位到奶龙")
	_check(game.camera.limit_right == game.W and game.camera.limit_bottom == game.H, "镜头边界限制覆盖整张地图")
	var cam_before: Vector2 = game.camera.position
	game.player.pos += Vector2(120, 0)
	game._update_camera(0.5)
	_check(game.camera.position.distance_to(game.player.pos) < cam_before.distance_to(game.player.pos), "探索时镜头平滑跟随奶龙")

	game.G.explore_time = 10.0
	game._open_world_map()
	game._sync_ui()
	_check(not game.game_ui.pages.explore.visible, "世界地图打开时隐藏探索 HUD")
	_check(bool(game.game_ui.map_overlay.data.get("world_map_open", false)), "世界地图由屏幕空间浮层绘制")
	game._process(0.5)
	_check(is_equal_approx(game.G.explore_time, 10.0), "世界地图打开时暂停探索")
	game._close_world_map()
	game.minimap = true
	game._sync_ui()
	_check(bool(game.game_ui.map_overlay.data.get("minimap_open", false)), "小地图由屏幕空间浮层绘制")
	game.G.explore_time = 10.0
	game._process(0.5)
	_check(game.G.explore_time < 10.0, "小地图打开时不暂停探索")
	game.minimap = false

	game._gen_scene("office")
	var day_positions: Array = _snapshot_practice_positions()
	game._gen_scene("home")
	game._gen_scene("office")
	_check(_arrays_equal(day_positions, _snapshot_practice_positions()), "同一天重进场景不刷新事件位置")

	var programmer = _find_practice("programmer")
	_check(programmer != null and not programmer.completed, "程序员实践点初始可互动")
	game._start_practice(programmer)
	_check(is_zero_approx(game.practice_progress), "实践从 0 进度开始")
	game.game_ui.qte_button.clicked.emit()
	_check(game.practice_progress >= game.qte_click_boost, "点击 QTE 推进进度")
	_check(game.qte_clicks == 1 and game.qte_cooldown_left > 0.0, "QTE 点击后进入冷却")
	var after_first: float = game.practice_progress
	game.game_ui.qte_button.clicked.emit()
	_check(is_equal_approx(game.practice_progress, after_first), "冷却期间重复点击不加速")
	game._update_practice(game.qte_cooldown + 0.01)
	_check(game.qte_ready, "冷却结束按钮再次可用")
	game._attempt_qte()
	_check(game.qte_clicks == 2, "冷却后可再次点击 QTE")
	var loop_guard := 0
	while game.G.phase == "practice" and loop_guard < 40:
		loop_guard += 1
		game._update_practice(0.6)
		if game.G.phase == "practice" and game.qte_ready:
			game._attempt_qte()
	_check(int(game.G.inv.rare) == 1, "多次点击只结算一枚稀有碎片")
	_check(game.qte_clicks >= 2, "实践完成前确实允许多次点击")
	_check(programmer.completed, "完成状态写入当天记录")
	game._start_practice(programmer)
	_check(int(game.G.inv.rare) == 1 and game.G.phase == "explore", "当天不可重复触发")

	var observe_scene := _find_observe_scene()
	_check(observe_scene != "", "每日观察点确实落在某张地图")
	_check(game.observe_nodes.size() == 1, "被选中的地图只有 1 个观察点")
	var observe = game.observe_nodes[0]
	game._start_observe(observe)
	game._close_observe()
	_check(int(game.G.notes) == 0 and game.G.phase == "explore", "观察卡片可关闭且不误发记录")
	game._start_observe(observe)
	game._confirm_observe()
	_check(int(game.G.notes) == 1, "确认观察获得一次性记录")
	game._start_observe(observe)
	_check(game.G.phase == "explore", "同一观察点当天不能再次触发")

	game.G.inv.common = 3
	var day_before: int = int(game.G.day)
	var old_seed: int = game.day_seed
	game._end_explore()
	_check(int(game.G.day) == day_before + 1, "回出租屋进入下一天")
	_check(game.G.completed_practices.is_empty(), "新一天重置实践完成状态")
	_check(game.done_observes.is_empty(), "新一天重置观察完成状态")
	_check(int(game.G.inv.common) == 3, "每日刷新不清空累积碎片")
	_check(game.day_seed != old_seed, "新一天生成新的地图种子")
	_check(game.daily_observe_scenes.size() == 3, "新一天重新生成 3 个观察场景")
	game._start_explore()
	game._gen_scene("office")
	programmer = _find_practice("programmer")
	_check(programmer != null and not programmer.completed, "新一天实践点恢复可做")
	_check(not _arrays_equal(day_positions, _snapshot_practice_positions()), "新一天刷新实践点位置")

	game._start_practice(programmer)
	game._attempt_qte()
	var rare_before: int = int(game.G.inv.rare)
	day_before = int(game.G.day)
	game.G.explore_time = 0.01
	game._process(0.02)
	_check(game.G.phase == "hub" and game.practice_active == null, "探索超时强制关闭实践并回出租屋")
	_check(int(game.G.day) == day_before + 1, "实践超时进入下一天")
	_check(int(game.G.inv.rare) == rare_before, "超时中断的实践不给碎片")

	game._start_explore()
	game._gen_scene("home")
	game._request_scene_switch("office")
	game._update_transition(0.2)
	_check(game.G.cur == "office", "淡出完成后切换场景")
	_check(game.transition_stage == "in", "切换后进入淡入阶段")
	game._update_transition(0.25)
	_check(not game.transitioning and is_zero_approx(game.transition_alpha), "淡入完成恢复操作")
	_check(game.camera.position.is_equal_approx(game.player.pos), "切换场景后镜头重新定位奶龙")

	game._gen_scene("office")
	programmer = _find_practice("programmer")
	game._start_practice(programmer)
	game._update_camera(1.0)
	_check(game.camera.zoom.x > 1.05, "实践时镜头轻微拉近")
	# 底部面板占据下半屏幕，镜头中心下移让人物落在面板上方。
	_check(game.camera.position.y > programmer.pos.y + 90.0, "实践时镜头下移，避免人物被底部面板遮住")
	_check(absf(game.camera.position.x - programmer.pos.x) < 30.0, "实践时镜头横向对准实践点")
	game.practice_active = null
	game.G.phase = "explore"

	game.G.inv.common = 2
	game.G.inv.rare = 1
	game.G.notes = 1
	game._open_craft()
	game._sync_ui()
	game.game_ui.craft_note_check.button_pressed = true
	_check(game.craft_use_note, "创作复选框真实切换观察记录加成")
	game._do_craft()
	_check(int(game.G.money) == 30 and int(game.G.fame) == 30, "创作正确结算观察记录百分比加成")
	_check(int(game.G.notes) == 0 and int(game.G.inv.common) == 0 and int(game.G.inv.rare) == 0, "创作消耗主素材与观察记录")

	await _layout_checks()
	print("TEST SUMMARY: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _unique_count(values: Array) -> int:
	var seen := {}
	for value in values:
		seen[value] = true
	return seen.size()


func _arrays_equal(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if a[i] != b[i]:
			return false
	return true


func _layout_checks() -> void:
	var sizes := [Vector2i(680, 520), Vector2i(1024, 768), Vector2i(1440, 900)]
	for viewport_size in sizes:
		root.size = viewport_size
		for phase in ["hub", "explore", "practice", "observe", "craft", "shop"]:
			_prepare_phase(phase)
			game._sync_ui()
			await process_frame
			await process_frame
			_check(game.game_ui.pages[phase].visible, "%s 页面在 %s 下可见" % [phase, str(viewport_size)])
			_check_visible_layout(game.game_ui.pages[phase], str(viewport_size) + "/" + phase)
			if phase == "practice":
				var qte_rect: Rect2 = game.game_ui.qte_button.get_global_rect()
				var ui_size: Vector2 = game.game_ui.size
				_check(qte_rect.position.x >= -1.0 and qte_rect.end.x <= ui_size.x + 1.0, "QTE 按钮不超出屏幕宽度")
				_check(qte_rect.position.y >= -1.0 and qte_rect.end.y <= ui_size.y + 1.0, "QTE 按钮不超出屏幕高度")
			elif phase == "observe":
				var observe_rect: Rect2 = game.game_ui.observe_panel.get_global_rect()
				var ui_size: Vector2 = game.game_ui.size
				_check(observe_rect.position.x >= -1.0 and observe_rect.end.x <= ui_size.x + 1.0, "观察卡片不超出屏幕宽度")
				_check(observe_rect.position.y >= -1.0 and observe_rect.end.y <= ui_size.y + 1.0, "观察卡片不超出屏幕高度")
		game.world_map_open = true
		game._sync_ui()
		await process_frame
		_check(game.game_ui.map_overlay.visible and game.game_ui.map_overlay.data.get("world_map_open", false), "世界地图浮层在 %s 下可绘制" % str(viewport_size))
		game.world_map_open = false


func _prepare_phase(phase: String) -> void:
	game.world_map_open = false
	game.paused = false
	game.transitioning = false
	game.transition_alpha = 0.0
	if phase == "hub":
		game.G.phase = "hub"
	elif phase == "explore":
		game.G.phase = "explore"
		game.G.explore_time = 35.0
		game._gen_scene("office")
		game._update_camera(1.0)
	elif phase == "practice":
		game.G.phase = "explore"
		game._gen_scene("office")
		game._start_practice(_find_practice("receptionist"))
		game._update_camera(1.0)
	elif phase == "observe":
		game.G.phase = "explore"
		var scene_id := _find_observe_scene()
		game._start_observe(game.observe_nodes[0])
		game._update_camera(1.0)
	elif phase == "craft":
		game.G.phase = "craft"
		game.G.inv.common = 2
		game.G.notes = 1
	elif phase == "shop":
		game.G.phase = "shop"


func _check_visible_layout(node: Node, context: String) -> void:
	if node is Control and node.is_visible_in_tree():
		if node is Label:
			_check(node.size.y + 2.0 >= node.get_minimum_size().y, context + " 文本未裁切：" + node.text.left(24))
		if node is Button:
			_check(node.size.x + 2.0 >= node.get_minimum_size().x and node.size.y + 2.0 >= node.get_minimum_size().y, context + " 按钮尺寸足够：" + node.text)
	for child in node.get_children():
		_check_visible_layout(child, context)
