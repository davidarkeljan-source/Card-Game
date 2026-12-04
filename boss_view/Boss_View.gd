class_name BossView
extends Control

var portrait_panel: PanelContainer
var mood_label: Label
var reason_label: Label
var stats_label: Label

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	EventBus.boss_mood_changed.connect(_on_mood_changed)

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.14, 0.11, 0.16, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(center)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	center.add_child(vbox)

	var title := Label.new()
	title.text = tr("UI_BOSS_TITLE")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(title)

	portrait_panel = PanelContainer.new()
	portrait_panel.custom_minimum_size = Vector2(260, 260)
	portrait_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(portrait_panel)

	mood_label = Label.new()
	mood_label.text = tr("UI_BOSS_MOOD_FMT") % tr("MOOD_CALM")
	mood_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mood_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mood_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mood_label.custom_minimum_size = Vector2(240, 0)
	mood_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_panel.add_child(mood_label)

	reason_label = Label.new()
	reason_label.text = tr("REASON_CALM")
	reason_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reason_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(reason_label)

	stats_label = Label.new()
	stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(stats_label)

	var back_btn := Button.new()
	back_btn.text = tr("UI_BOSS_BACK")
	back_btn.custom_minimum_size = Vector2(260, 50)
	back_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	back_btn.pressed.connect(func() -> void:
		if Dialogic.current_timeline == null:
			EventBus.toggle_boss_view_requested.emit(false)
	)
	vbox.add_child(back_btn)

func refresh_stats(state: BattleState) -> void:
	if stats_label != null and state != null:
		stats_label.text = tr("UI_BOSS_STATS") % [
			state.enemy_hp, state.enemy_mana, state.enemy_max_mana, state.enemy_hand.size()
		]

func _on_mood_changed(mood_id: String, reason_key: String) -> void:
	if mood_label == null:
		return
	mood_label.text = tr("UI_BOSS_MOOD_FMT") % tr("MOOD_" + mood_id)
	reason_label.text = tr(reason_key)
	match mood_id:
		"PANIC":
			portrait_panel.self_modulate = Color(1.0, 0.4, 0.4, 1.0)
		"NERVOUS":
			portrait_panel.self_modulate = Color(1.0, 0.85, 0.4, 1.0)
		"SMUG":
			portrait_panel.self_modulate = Color(0.75, 0.5, 1.0, 1.0)
		"AGGRESSIVE":
			portrait_panel.self_modulate = Color(1.0, 0.55, 0.3, 1.0)
		_:
			portrait_panel.self_modulate = Color(0.7, 0.85, 1.0, 1.0)
