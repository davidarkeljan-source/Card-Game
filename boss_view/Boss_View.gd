class_name BossView
extends Control

const DEFAULT_PORTRAIT_PATH: String = "res://assets/portraits/boss_default.webp"
const MOOD_PORTRAITS: Dictionary = {
	"CALM": "res://assets/portraits/boss_default.webp",
	"AGGRESSIVE": "res://assets/portraits/boss_aggresive.webp",
	"NERVOUS": "res://assets/portraits/boss_nervous.webp",
	"PANIC": "res://assets/portraits/boss_panic.webp",
	"SMUG": "res://assets/portraits/boss_smug.webp"
}

var current_boss: BossDefinition = null
var current_mood_id: String = "CALM"
var title_label: Label
var portrait_panel: PanelContainer
var portrait_rect: TextureRect
var mood_label: Label
var reason_label: Label
var stats_label: Label
var back_btn: Button
var _mood_tween: Tween = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	EventBus.boss_mood_changed.connect(_on_mood_changed)


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.10, 0.15, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var top_accent := ColorRect.new()
	top_accent.color = Color(0.24, 0.16, 0.28, 0.55)
	top_accent.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_accent.custom_minimum_size = Vector2(0, 88)
	top_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_accent)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(center)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	center.add_child(vbox)

	title_label = Label.new()
	title_label.text = tr("UI_BOSS_TITLE")
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 28)
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(title_label)

	portrait_panel = PanelContainer.new()
	portrait_panel.custom_minimum_size = Vector2(420, 440)
	portrait_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	portrait_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(portrait_panel)

	var portrait_vbox := VBoxContainer.new()
	portrait_vbox.add_theme_constant_override("separation", 12)
	portrait_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	portrait_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	portrait_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	portrait_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_panel.add_child(portrait_vbox)

	portrait_rect = TextureRect.new()
	portrait_rect.custom_minimum_size = Vector2(360, 340)
	portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(DEFAULT_PORTRAIT_PATH):
		portrait_rect.texture = load(DEFAULT_PORTRAIT_PATH) as Texture2D
	portrait_rect.visible = portrait_rect.texture != null
	portrait_vbox.add_child(portrait_rect)

	mood_label = Label.new()
	mood_label.text = tr("UI_BOSS_MOOD_FMT") % tr("MOOD_CALM")
	mood_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mood_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mood_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mood_label.custom_minimum_size = Vector2(380, 0)
	mood_label.add_theme_font_size_override("font_size", 20)
	mood_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_vbox.add_child(mood_label)

	reason_label = Label.new()
	reason_label.text = tr("REASON_CALM")
	reason_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reason_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reason_label.custom_minimum_size = Vector2(780, 0)
	reason_label.add_theme_font_size_override("font_size", 18)
	reason_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(reason_label)

	stats_label = Label.new()
	stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats_label.add_theme_font_size_override("font_size", 18)
	stats_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(stats_label)

	back_btn = Button.new()
	back_btn.text = tr("UI_BOSS_BACK")
	back_btn.custom_minimum_size = Vector2(420, 64)
	back_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back_btn.add_theme_font_size_override("font_size", 20)
	back_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	back_btn.pressed.connect(func() -> void:
		if Dialogic.current_timeline == null:
			EventBus.toggle_boss_view_requested.emit(false)
	)
	vbox.add_child(back_btn)


func _update_portrait_texture(mood_id: String) -> void:
	if portrait_rect == null:
		return
	var path: String = str(MOOD_PORTRAITS.get(mood_id, DEFAULT_PORTRAIT_PATH))
	if not ResourceLoader.exists(path):
		path = DEFAULT_PORTRAIT_PATH
	if ResourceLoader.exists(path):
		portrait_rect.texture = load(path) as Texture2D


func set_boss(boss: BossDefinition) -> void:
	current_boss = boss
	current_mood_id = "CALM"
	_update_portrait_texture("CALM")
	if title_label == null:
		return
	if current_boss != null and current_boss.name_key != "":
		var hdr_fmt: String = tr("UI_BOSS_VIEW_HEADER")
		if hdr_fmt.contains("%s"):
			title_label.text = hdr_fmt % tr(current_boss.name_key)
		else:
			title_label.text = "%s — %s" % [tr("UI_BOSS_TITLE"), tr(current_boss.name_key)]
	else:
		title_label.text = tr("UI_BOSS_TITLE")


func set_dialogue_mode(active: bool) -> void:
	if portrait_panel != null:
		portrait_panel.visible = not active
	if back_btn != null:
		back_btn.visible = not active

func refresh_stats(state: BattleState) -> void:
	if stats_label != null and state != null:
		var fmt: String = tr("UI_BOSS_STATS")
		var placeholder_count: int = fmt.count("%")
		if placeholder_count == 5:
			stats_label.text = fmt % [
				state.enemy_hp,
				state.enemy_max_hp,
				state.enemy_mana,
				state.enemy_max_mana,
				state.enemy_hand.size()
			]
		elif placeholder_count == 4:
			stats_label.text = fmt % [
				state.enemy_hp,
				state.enemy_mana,
				state.enemy_max_mana,
				state.enemy_hand.size()
			]
		else:
			stats_label.text = "%d | %d/%d | %d" % [
				state.enemy_hp,
				state.enemy_mana,
				state.enemy_max_mana,
				state.enemy_hand.size()
			]


func _on_mood_changed(mood_id: String, reason_key: String) -> void:
	current_mood_id = mood_id
	_update_portrait_texture(mood_id)
	if mood_label == null:
		return
	mood_label.text = tr("UI_BOSS_MOOD_FMT") % tr("MOOD_" + mood_id)
	reason_label.text = tr(reason_key)

	var target_color: Color
	match mood_id:
		"PANIC":
			target_color = Color(1.0, 0.36, 0.36, 1.0)
		"NERVOUS":
			target_color = Color(1.0, 0.86, 0.38, 1.0)
		"SMUG":
			target_color = Color(0.82, 0.55, 1.0, 1.0)
		"AGGRESSIVE":
			target_color = Color(1.0, 0.52, 0.28, 1.0)
		_:
			target_color = Color(0.72, 0.86, 1.0, 1.0)

	if _mood_tween != null and _mood_tween.is_valid():
		_mood_tween.kill()
	if is_inside_tree():
		_mood_tween = create_tween()
		_mood_tween.tween_property(portrait_panel, "self_modulate", target_color, 0.25)
	else:
		portrait_panel.self_modulate = target_color
