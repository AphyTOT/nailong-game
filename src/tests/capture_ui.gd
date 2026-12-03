extends SceneTree
## 实际渲染并保存六个界面的验收截图，不修改游戏状态资源。

var game = null
var output_dir: String = OS.get_temp_dir().path_join("nailong-ui-check")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(output_dir)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	await process_frame
	for viewport_size in [Vector2i(1024, 768), Vector2i(680, 520)]:
		root.size = viewport_size
		for phase in ["hub", "explore", "explore_completed", "world_map", "practice", "qte_success", "qte_fail", "observe", "craft", "shop"]:
			_prepare(phase)
			game._sync_ui()
			game.queue_redraw()
			await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			var image: Image = root.get_texture().get_image()
			var path: String = output_dir + "/" + phase + "_" + str(viewport_size.x) + "x" + str(viewport_size.y) + ".png"
			var error: Error = image.save_png(path)
			print("CAPTURE ", phase, " ", error, " ", path)
	quit()


func _prepare(phase: String) -> void:
	game.world_map_open = false
	game.G.completed_practices.erase("office:receptionist")
	game.G.phase = phase
	game.G.day = 3
	game.G.money = 45
	game.G.fame = 60
	game.G.notes = 2
	game.G.inv.common = 3
	game.G.inv.rare = 1
	game.hint_text = "靠近具体的人或事，按 E 互动。"
	game.story_text = "你回到出租屋，把今天的看见整理成作品。"
	if phase == "explore":
		game.G.phase = "explore"
		game.G.explore_time = 27.0
		game._gen_scene("office")
	elif phase == "explore_completed":
		game.G.phase = "explore"
		game.G.explore_time = 27.0
		game.G.completed_practices["office:receptionist"] = true
		game._gen_scene("office")
	elif phase == "world_map":
		game.G.phase = "explore"
		game.G.explore_time = 27.0
		game._gen_scene("office")
		game._open_world_map()
	elif phase == "practice" or phase == "qte_success" or phase == "qte_fail":
		game._gen_scene("office")
		game._start_practice(game.practice_nodes[0])
		game.qte_pointer_deg = 5.0
		if phase == "qte_success":
			game.qte_pointer_deg = 0.0
			game._attempt_qte()
		elif phase == "qte_fail":
			game.qte_pointer_deg = 180.0
			game._attempt_qte()
	elif phase == "observe":
		game._gen_scene("office")
		game._start_observe(game.observe_nodes[0])
	elif phase == "craft":
		game.craft_use_note = true
