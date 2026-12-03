extends Control
## 经营原型的容器式 UI。世界与地图仍由 main.gd 绘制。

signal explore_requested
signal craft_requested
signal shop_requested
signal craft_note_toggled(enabled: bool)
signal craft_confirmed
signal observe_confirmed
signal observe_closed
signal qte_attempted
signal returned_to_hub

const QTERRing = preload("res://ui/qte_ring.gd")
const INK := Color("403d38")
const MUTED := Color("6f706b")
const WARM := Color("9b7025")
const LIGHT := Color("fffaf0")

var pages: Dictionary = {}
var explore_button: Button
var hub_title: Label
var hub_resources: Label
var hub_inventory: Label
var hub_notes: Label
var hub_story: Label
var explore_title: Label
var explore_time: Label
var explore_bar: ProgressBar
var explore_inventory: Label
var explore_hint: Label
var practice_title: Label
var practice_clock: Label
var practice_description: Label
var practice_quality: Label
var practice_hint: Label
var practice_progress: ProgressBar
var practice_icon: TextureRect
var qte_ring: Control
var observe_title: Label
var observe_description: Label
var observe_emotion: Label
var observe_icon: TextureRect
var craft_inventory: Label
var craft_value: Label
var craft_note_check: CheckBox
var craft_preview: Label
var craft_confirm: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = load("res://ui/theme.tres")
	_build_hub()
	_build_explore_hud()
	_build_practice()
	_build_observe()
	_build_craft()
	_build_shop()


func _full_rect(control: Control) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _label(text: String, font_size: int = 16, color: Color = INK) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _texture_style(path: String, margins: int = 18) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = load(path)
	style.texture_margin_left = margins
	style.texture_margin_top = margins
	style.texture_margin_right = margins
	style.texture_margin_bottom = margins
	style.content_margin_left = margins
	style.content_margin_top = margins
	style.content_margin_right = margins
	style.content_margin_bottom = margins
	return style


func _panel(parent: Control, warm: bool = false) -> PanelContainer:
	var panel := PanelContainer.new()
	var path: String = "res://assets/ui/panel_warm.svg" if warm else "res://assets/ui/panel_neutral.svg"
	panel.add_theme_stylebox_override("panel", _texture_style(path, 18))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	return panel


func _button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 54)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", INK)
	button.add_theme_color_override("font_hover_color", INK)
	button.add_theme_color_override("font_pressed_color", INK)
	button.add_theme_color_override("font_disabled_color", Color("85837d"))
	button.add_theme_stylebox_override("normal", _texture_style("res://assets/ui/button_primary_normal.svg", 14))
	button.add_theme_stylebox_override("hover", _texture_style("res://assets/ui/button_primary_hover.svg", 14))
	button.add_theme_stylebox_override("pressed", _texture_style("res://assets/ui/button_primary_pressed.svg", 14))
	button.add_theme_stylebox_override("disabled", _texture_style("res://assets/ui/button_primary_disabled.svg", 14))
	button.pressed.connect(callback)
	return button


func _page(key: String, overlay: bool = true) -> Control:
	var page := Control.new()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE if not overlay else Control.MOUSE_FILTER_STOP
	add_child(page)
	_full_rect(page)
	if overlay:
		var shade := ColorRect.new()
		shade.color = Color(0.12, 0.15, 0.16, 0.64)
		page.add_child(shade)
		_full_rect(shade)
	page.visible = false
	pages[key] = page
	return page


func _margin(page: Control, left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var margin := MarginContainer.new()
	page.add_child(margin)
	_full_rect(margin)
	margin.add_theme_constant_override("margin_left", left)
	margin.add_theme_constant_override("margin_top", top)
	margin.add_theme_constant_override("margin_right", right)
	margin.add_theme_constant_override("margin_bottom", bottom)
	return margin


func _center_panel(page: Control, width: float, warm: bool = false) -> VBoxContainer:
	var center := CenterContainer.new()
	page.add_child(center)
	_full_rect(center)
	var panel := _panel(center, warm)
	panel.custom_minimum_size = Vector2(width, 0)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	return box


func _build_hub() -> void:
	var page := _page("hub", false)
	var background := ColorRect.new()
	background.color = Color("e9e5dc")
	page.add_child(background)
	_full_rect(background)
	var margin := _margin(page, 42, 28, 42, 24)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)
	hub_title = _label("第 1 天 · 出租屋", 26, INK)
	hub_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hub_title)
	var subtitle := _label("暖黄的灯下，规划今天的行动。", 15, MUTED)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(subtitle)
	var resources_panel := _panel(box)
	var resources := VBoxContainer.new()
	resources.add_theme_constant_override("separation", 8)
	resources_panel.add_child(resources)
	hub_resources = _label("金钱  ¥0      人气  0", 18, INK)
	resources.add_child(hub_resources)
	hub_inventory = _label("碎片：暂无", 16, MUTED)
	resources.add_child(hub_inventory)
	hub_notes = _label("观察记录：0 张", 16, MUTED)
	resources.add_child(hub_notes)
	var mascot := TextureRect.new()
	mascot.texture = load("res://assets/ui/nailong_face.svg")
	mascot.custom_minimum_size = Vector2(120, 94)
	mascot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mascot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mascot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mascot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(mascot)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 14)
	box.add_child(actions)
	explore_button = _button("外出探索", func() -> void: explore_requested.emit())
	actions.add_child(explore_button)
	actions.add_child(_button("创作", func() -> void: craft_requested.emit()))
	actions.add_child(_button("商店", func() -> void: shop_requested.emit()))
	hub_story = _label("", 14, WARM)
	hub_story.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hub_story.custom_minimum_size = Vector2(0, 44)
	box.add_child(hub_story)
	var footer := _label("E 探索 · C 创作 · B 商店", 13, MUTED)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(footer)


func _build_explore_hud() -> void:
	var page := _page("explore", false)
	var margin := MarginContainer.new()
	page.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	margin.offset_top = -126.0
	margin.offset_left = 12.0
	margin.offset_right = -12.0
	margin.offset_bottom = -8.0
	var panel := _panel(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	explore_title = _label("第 1 天 · 出租屋", 15, INK)
	row.add_child(explore_title)
	explore_time = _label("探索剩余 35 秒", 18, WARM)
	explore_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	explore_time.custom_minimum_size = Vector2(180, 0)
	explore_time.size_flags_horizontal = Control.SIZE_SHRINK_END
	row.add_child(explore_time)
	explore_bar = ProgressBar.new()
	explore_bar.custom_minimum_size = Vector2(0, 9)
	explore_bar.show_percentage = false
	explore_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(explore_bar)
	explore_inventory = _label("碎片：暂无 · 观察记录：0 张", 13, MUTED)
	box.add_child(explore_inventory)
	explore_hint = _label("", 13, WARM)
	box.add_child(explore_hint)


func _person_icon(parent: Control) -> TextureRect:
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(92, 112)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	parent.add_child(icon)
	return icon


func _build_practice() -> void:
	var page := _page("practice")
	var box := _center_panel(page, 570.0)
	practice_title = _label("正在帮助", 22, INK)
	practice_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(practice_title)
	practice_clock = _label("外出剩余 35 秒 · 实践剩余 0 秒", 14, WARM)
	practice_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(practice_clock)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	box.add_child(row)
	practice_icon = _person_icon(row)
	qte_ring = QTERRing.new()
	row.add_child(qte_ring)
	qte_ring.gui_input.connect(_on_qte_gui_input)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 10)
	row.add_child(side)
	practice_description = _label("", 15, MUTED)
	side.add_child(practice_description)
	practice_quality = _label("", 14, WARM)
	side.add_child(practice_quality)
	practice_hint = _label("指针进入绿色区域时\n点击圆环，或按 E / 空格。", 15, INK)
	side.add_child(practice_hint)
	practice_progress = ProgressBar.new()
	practice_progress.custom_minimum_size = Vector2(0, 12)
	practice_progress.show_percentage = false
	box.add_child(practice_progress)
	var note := _label("判定只影响完成耗时，不会改变碎片品质。", 13, MUTED)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(note)


func _build_observe() -> void:
	var page := _page("observe")
	var box := _center_panel(page, 550.0, true)
	observe_title = _label("社会观察", 22, INK)
	box.add_child(observe_title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	box.add_child(row)
	observe_icon = _person_icon(row)
	var text_box := VBoxContainer.new()
	text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_box.add_theme_constant_override("separation", 12)
	row.add_child(text_box)
	observe_description = _label("", 16, MUTED)
	text_box.add_child(observe_description)
	observe_emotion = _label("", 17, WARM)
	text_box.add_child(observe_emotion)
	var reaction := _label("奶龙想：也许，它需要被认真看见。", 14, WARM)
	box.add_child(reaction)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	box.add_child(actions)
	actions.add_child(_button("记住这份看见", func() -> void: observe_confirmed.emit()))
	actions.add_child(_button("关闭", func() -> void: observe_closed.emit()))


func _build_craft() -> void:
	var page := _page("craft")
	var box := _center_panel(page, 570.0, true)
	var title := _label("创作配置", 24, INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var material_panel := _panel(box)
	var material_box := VBoxContainer.new()
	material_box.add_theme_constant_override("separation", 8)
	material_panel.add_child(material_box)
	craft_inventory = _label("主素材：暂无碎片", 17, INK)
	material_box.add_child(craft_inventory)
	craft_value = _label("基础价值：0", 15, MUTED)
	material_box.add_child(craft_value)
	var note_row := HBoxContainer.new()
	note_row.add_theme_constant_override("separation", 12)
	box.add_child(note_row)
	var slot := TextureRect.new()
	slot.texture = load("res://assets/ui/slot_empty.svg")
	slot.custom_minimum_size = Vector2(58, 58)
	slot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	note_row.add_child(slot)
	craft_note_check = CheckBox.new()
	craft_note_check.text = "使用 1 张社会观察记录（本次价值 ×1.5）"
	craft_note_check.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	craft_note_check.focus_mode = Control.FOCUS_NONE
	craft_note_check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	craft_note_check.toggled.connect(func(enabled: bool) -> void: craft_note_toggled.emit(enabled))
	craft_note_check.add_theme_font_size_override("font_size", 16)
	craft_note_check.add_theme_color_override("font_color", INK)
	craft_note_check.add_theme_color_override("font_hover_color", INK)
	craft_note_check.add_theme_color_override("font_pressed_color", INK)
	craft_note_check.add_theme_color_override("font_disabled_color", MUTED)
	note_row.add_child(craft_note_check)
	craft_preview = _label("预计获得：金钱 +0，人气 +0", 17, WARM)
	box.add_child(craft_preview)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	box.add_child(actions)
	craft_confirm = _button("确认创作", func() -> void: craft_confirmed.emit())
	actions.add_child(craft_confirm)
	actions.add_child(_button("返回出租屋", func() -> void: returned_to_hub.emit()))
	var footer := _label("E 确认 · 空格切换观察记录 · ESC 返回", 13, MUTED)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(footer)


func _build_shop() -> void:
	var page := _page("shop")
	var box := _center_panel(page, 500.0)
	var title := _label("街角商店", 24, INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var description := _label("这里以后会摆放商品。\n当前仅保留入口，商品与货币体系尚未设计。", 16, MUTED)
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(description)
	box.add_child(_button("返回出租屋", func() -> void: returned_to_hub.emit()))


func _on_qte_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		qte_attempted.emit()
		accept_event()


func sync_ui(data: Dictionary) -> void:
	var phase: String = str(data.get("phase", "hub"))
	for key in pages.keys():
		pages[key].visible = key == phase
	hub_title.text = "第 %d 天 · 出租屋" % int(data.get("day", 1))
	hub_resources.text = "金钱  ¥%d      人气  %d" % [int(data.get("money", 0)), int(data.get("fame", 0))]
	hub_inventory.text = "碎片：" + str(data.get("inv_text", "暂无"))
	hub_notes.text = "观察记录：%d 张（创作时一次性加成）" % int(data.get("notes", 0))
	hub_story.text = str(data.get("story_text", ""))
	explore_title.text = "第 %d 天 · %s" % [int(data.get("day", 1)), str(data.get("scene_name", ""))]
	explore_time.text = "探索剩余 %d 秒" % int(ceilf(float(data.get("explore_time", 0.0))))
	explore_bar.max_value = float(data.get("explore_limit", 35.0))
	explore_bar.value = float(data.get("explore_time", 0.0))
	explore_inventory.text = "碎片：%s · 观察记录：%d 张" % [str(data.get("inv_text", "暂无")), int(data.get("notes", 0))]
	explore_hint.text = str(data.get("hint_text", ""))
	practice_title.text = "正在帮助「%s」" % str(data.get("practice_name", ""))
	practice_clock.text = "外出剩余 %d 秒 · 实践剩余 %d 秒" % [int(ceilf(float(data.get("explore_time", 0.0)))), int(ceilf(float(data.get("practice_time", 0.0))))]
	practice_description.text = str(data.get("practice_desc", ""))
	practice_quality.text = "完成后获得：%s碎片" % str(data.get("quality_name", ""))
	practice_progress.max_value = float(data.get("practice_total", 1.0))
	practice_progress.value = float(data.get("practice_total", 1.0)) - float(data.get("practice_time", 0.0))
	var practice_path: String = str(data.get("practice_icon", ""))
	if practice_path != "":
		practice_icon.texture = load(practice_path)
	qte_ring.pointer_angle_deg = float(data.get("qte_pointer", 0.0))
	qte_ring.green_start_deg = float(data.get("qte_green_start", 315.0))
	qte_ring.green_arc_deg = float(data.get("qte_green_arc", 70.0))
	qte_ring.result_text = str(data.get("qte_result", ""))
	qte_ring.result_success = bool(data.get("qte_success", false))
	var qte_done: bool = bool(data.get("qte_resolved", false))
	if not qte_done:
		practice_hint.text = "指针进入绿色区域时\n点击圆环，或按 E / 空格。"
	elif bool(data.get("qte_success", false)):
		practice_hint.text = "命中！实践加速完成。"
	else:
		practice_hint.text = "未命中，本次耗时增加 %.1f 秒。" % float(data.get("qte_fail_penalty", 1.0))
	observe_title.text = "你看见了「%s」" % str(data.get("observe_name", ""))
	observe_description.text = str(data.get("observe_desc", ""))
	observe_emotion.text = "表面之下，藏着「%s」" % str(data.get("observe_emotion", ""))
	var observe_path: String = str(data.get("observe_icon", ""))
	if observe_path != "":
		observe_icon.texture = load(observe_path)
	craft_inventory.text = "主素材：" + str(data.get("inv_text", "暂无"))
	craft_value.text = "基础价值：%d" % int(data.get("craft_value", 0))
	craft_note_check.set_pressed_no_signal(bool(data.get("craft_use_note", false)))
	craft_note_check.disabled = int(data.get("notes", 0)) <= 0
	craft_note_check.text = "使用 1 张社会观察记录（现有 %d 张，本次价值 ×1.5）" % int(data.get("notes", 0))
	craft_preview.text = "预计获得：金钱 +%d，人气 +%d" % [int(data.get("craft_preview", 0)), int(data.get("craft_preview", 0))]
	craft_confirm.disabled = int(data.get("craft_value", 0)) <= 0
