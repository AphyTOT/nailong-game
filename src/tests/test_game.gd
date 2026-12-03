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

	game._start_explore()
	_check(game.G.phase == "explore", "可以开始探索")
	_check(is_equal_approx(game.G.explore_time, game.explore_limit), "探索倒计时使用配置值")
	game.G.explore_time = 10.0
	game._open_world_map()
	game._sync_ui()
	_check(not game.game_ui.pages.explore.visible, "世界地图打开时隐藏探索 HUD")
	game._process(0.5)
	_check(is_equal_approx(game.G.explore_time, 10.0), "世界地图打开时暂停探索")
	game._close_world_map()
	game.G.phase = "hub"
	game._sync_ui()
	game.game_ui.explore_button.pressed.emit()
	_check(game.G.phase == "explore", "出租屋探索按钮真实触发探索")

	game.qte_green_start_deg = 315.0
	game.qte_green_arc_deg = 70.0
	_check(game._angle_in_green(0.0), "绿色区包含 0 度")
	_check(game._angle_in_green(350.0), "绿色区跨界起点有效")
	_check(game._angle_in_green(25.0), "绿色区终点有效")
	_check(not game._angle_in_green(26.0), "绿色区外判定失败")
	_check(game._angle_in_green(-45.0), "负角度等价于 315 度")
	_check(not game._angle_in_green(-46.0), "绿色区起点之外失败")

	game._gen_scene("office")
	var programmer = _find_practice("programmer")
	_check(programmer != null and not programmer.completed, "程序员实践点初始可互动")
	game._start_practice(programmer)
	game.qte_pointer_deg = 0.0
	game._attempt_qte()
	_check(game.qte_resolved and game.qte_success, "绿色区点击成功且只判定一次")
	game._update_practice(0.7)
	_check(int(game.G.inv.rare) == 1, "成功结算获得一枚稀有碎片")
	_check(programmer.completed and game.G.completed_practices.get("office:programmer", false), "完成状态写入长期运行状态")
	game._attempt_qte()
	game._start_practice(programmer)
	_check(int(game.G.inv.rare) == 1 and game.G.phase == "explore", "重复触发不重复产出")

	game._gen_scene("station")
	var flyer = _find_practice("flyer_youth")
	game._start_practice(flyer)
	game.qte_pointer_deg = 180.0
	game._attempt_qte()
	_check(game.qte_resolved and not game.qte_success, "绿色区外点击失败")
	var before_fail: float = game.practice_time
	game._update_practice(0.7)
	_check(game.practice_time > before_fail and game.G.phase == "practice", "失败只增加耗时不立即给碎片")
	_check(int(game.G.inv.common) == 0, "失败反馈期间未提前结算")
	game._update_practice(game.practice_time + 0.1)
	_check(int(game.G.inv.common) == 1, "实践完成后正常结算普通碎片")

	var day_before: int = int(game.G.day)
	game._end_explore()
	game._start_explore()
	game._gen_scene("office")
	programmer = _find_practice("programmer")
	_check(int(game.G.day) == day_before + 1, "回出租屋进入下一天")
	_check(programmer.completed, "完成状态跨出门和跨天保留")
	game._start_practice(programmer)
	_check(int(game.G.inv.rare) == 1 and game.G.phase == "explore", "跨天后仍不能重复触发")

	game._gen_scene("shop")
	var student = _find_practice("student")
	game._start_practice(student)
	game.qte_pointer_deg = 0.0
	game._attempt_qte()
	_check(game.qte_success, "超时测试前先取得 QTE 成功")
	var common_before: int = int(game.G.inv.common)
	day_before = int(game.G.day)
	game.G.explore_time = 0.01
	game._process(0.02)
	_check(game.G.phase == "hub" and game.practice_active == null, "探索超时强制关闭 QTE 并回出租屋")
	_check(int(game.G.day) == day_before + 1, "QTE 超时进入下一天")
	_check(int(game.G.inv.common) == common_before, "超时中断的实践不给碎片")

	game._start_explore()
	game._gen_scene("office")
	var observe = game.observe_nodes[0]
	game._start_observe(observe)
	game._close_observe()
	_check(int(game.G.notes) == 0 and game.G.phase == "explore", "观察卡片可关闭且不误发记录")
	game._start_observe(observe)
	game._confirm_observe()
	_check(int(game.G.notes) == 1, "确认观察获得一次性记录")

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
			_check_visible_layout(game.game_ui, str(viewport_size) + "/" + phase)


func _prepare_phase(phase: String) -> void:
	game.world_map_open = false
	if phase == "hub":
		game.G.phase = "hub"
	elif phase == "explore":
		game.G.phase = "explore"
		game.G.explore_time = 35.0
	elif phase == "practice":
		game._gen_scene("bridge")
		var vendor = _find_practice("vendor")
		game._start_practice(vendor)
	elif phase == "observe":
		game._gen_scene("bridge")
		game._start_observe(game.observe_nodes[0])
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
