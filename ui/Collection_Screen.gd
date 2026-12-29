class_name CollectionScreen
extends Control

var title_label: Label
var deck_status_label: Label
var env_title_label: Label
var env_container: HBoxContainer
var cards_vbox: VBoxContainer
var back_btn: Button
var inspect_popup: CardInspectPopup


func _ready() -> void:
	GameData.ensure_loaded()
	TranslationServer.set_locale(SaveManager.locale)
	_build_ui()
	_refresh_all()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.11, 0.15, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	margin.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 12)
	root_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	margin.add_child(root_vbox)

	# Верхняя панель
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 16)
	top_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(top_bar)

	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 24)
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(title_label)

	deck_status_label = Label.new()
	deck_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	deck_status_label.add_theme_font_size_override("font_size", 18)
	deck_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(deck_status_label)

	back_btn = Button.new()
	back_btn.custom_minimum_size = Vector2(160, 44)
	back_btn.pressed.connect(func() -> void:
		GameDirector.go_to_hub()
	)
	top_bar.add_child(back_btn)

	# Секция выбора окружения (Алтарь)
	env_title_label = Label.new()
	env_title_label.add_theme_font_size_override("font_size", 16)
	env_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(env_title_label)

	env_container = HBoxContainer.new()
	env_container.add_theme_constant_override("separation", 10)
	env_container.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(env_container)

	# Список карт коллекции
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(scroll)

	cards_vbox = VBoxContainer.new()
	cards_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_vbox.add_theme_constant_override("separation", 8)
	cards_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(cards_vbox)

	inspect_popup = CardInspectPopup.new()
	add_child(inspect_popup)


func _refresh_all() -> void:
	title_label.text = tr("UI_COLLECTION_TITLE")
	back_btn.text = tr("UI_COLLECTION_BACK")
	env_title_label.text = tr("UI_COLLECTION_ENV_TITLE")

	_refresh_deck_status()
	_refresh_envs()
	_refresh_cards()


func _refresh_deck_status() -> void:
	var count: int = SaveManager.get_active_deck_size()
	var valid: bool = count >= SaveManager.MIN_DECK_SIZE and count <= SaveManager.MAX_DECK_SIZE
	deck_status_label.text = tr("UI_COLLECTION_DECK_COUNT") % [count, SaveManager.MIN_DECK_SIZE, SaveManager.MAX_DECK_SIZE]
	deck_status_label.modulate = Color(0.45, 0.95, 0.60, 1.0) if valid else Color(1.0, 0.45, 0.35, 1.0)


func _refresh_envs() -> void:
	for child in env_container.get_children():
		child.queue_free()

	for raw_eid in SaveManager.unlocked_env_ids:
		var eid: String = str(raw_eid)
		var env_obj: ZoneEffect = GameData.get_environment(eid)
		var env_name: String = tr(env_obj.name_key) if env_obj != null else eid
		var is_equipped: bool = SaveManager.equipped_env_id == eid

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(200, 42)
		btn.text = (tr("UI_COLLECTION_ENV_EQUIPPED") % env_name) if is_equipped else env_name
		btn.disabled = is_equipped
		btn.pressed.connect(func() -> void:
			SaveManager.equipped_env_id = eid
			SaveManager.save_game()
			_refresh_envs()
		)
		env_container.add_child(btn)


func _refresh_cards() -> void:
	for child in cards_vbox.get_children():
		child.queue_free()

	var sorted_ids: Array[String] = []
	for cid in GameData.creatures.keys():
		sorted_ids.append(str(cid))
	sorted_ids.sort()

	for cid in sorted_ids:
		var def: CardDefinition = GameData.get_creature(cid)
		if def == null:
			continue
		cards_vbox.add_child(_build_card_row(def))


func _build_card_row(def: CardDefinition) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	margin.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	hbox.mouse_filter = Control.MOUSE_FILTER_PASS
	margin.add_child(hbox)

	var school_name: String = tr(SchoolMeta.get_name_key(def.school))
	var info := Label.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.text = tr("UI_COLLECTION_CARD_ROW") % [
		tr(def.name_key),
		school_name,
		def.mana_cost,
		def.attack,
		def.health
	]
	info.add_theme_font_size_override("font_size", 16)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(info)

	var inspect_btn := Button.new()
	inspect_btn.custom_minimum_size = Vector2(110, 38)
	inspect_btn.text = tr("UI_COLLECTION_INSPECT")
	inspect_btn.pressed.connect(func() -> void:
		inspect_popup.show_creature(def, def.default_spell_id)
	)
	hbox.add_child(inspect_btn)

	var copies: int = SaveManager.get_deck_copies(def.id)

	var minus_btn := Button.new()
	minus_btn.custom_minimum_size = Vector2(44, 38)
	minus_btn.text = "-"
	minus_btn.disabled = copies <= 0
	minus_btn.pressed.connect(func() -> void:
		SaveManager.set_deck_copies(def.id, copies - 1)
		_refresh_deck_status()
		_refresh_cards()
	)
	hbox.add_child(minus_btn)

	var count_lbl := Label.new()
	count_lbl.custom_minimum_size = Vector2(46, 0)
	count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_lbl.text = "%d/%d" % [copies, SaveManager.MAX_COPIES_PER_CREATURE]
	count_lbl.add_theme_font_size_override("font_size", 16)
	count_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(count_lbl)

	var plus_btn := Button.new()
	plus_btn.custom_minimum_size = Vector2(44, 38)
	plus_btn.text = "+"
	plus_btn.disabled = copies >= SaveManager.MAX_COPIES_PER_CREATURE or SaveManager.get_active_deck_size() >= SaveManager.MAX_DECK_SIZE
	plus_btn.pressed.connect(func() -> void:
		SaveManager.set_deck_copies(def.id, copies + 1)
		_refresh_deck_status()
		_refresh_cards()
	)
	hbox.add_child(plus_btn)

	return panel
