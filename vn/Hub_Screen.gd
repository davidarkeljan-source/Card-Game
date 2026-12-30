class_name HubScreen
extends Control

var title_label: Label
var info_label: Label
var boss_desc_label: Label
var talk_btn: Button
var collection_btn: Button
var select_boss_btn: Button
var battle_btn: Button
var lang_btn: Button


func _ready() -> void:
	GameData.ensure_loaded()
	TranslationServer.set_locale(SaveManager.locale)
	_build_ui()
	if not EventBus.character_lore_updated.is_connected(_on_character_lore_updated):
		EventBus.character_lore_updated.connect(_on_character_lore_updated)
	_refresh_info()


func _exit_tree() -> void:
	if EventBus.character_lore_updated.is_connected(_on_character_lore_updated):
		EventBus.character_lore_updated.disconnect(_on_character_lore_updated)


func _on_character_lore_updated(_character_id: String) -> void:
	_refresh_info()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.10, 0.13, 0.17, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(center)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	center.add_child(vbox)

	title_label = Label.new()
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(title_label)

	info_label = Label.new()
	info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_label.custom_minimum_size = Vector2(440, 56)
	info_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(info_label)

	talk_btn = Button.new()
	talk_btn.custom_minimum_size = Vector2(360, 48)
	talk_btn.pressed.connect(_on_talk_pressed)
	vbox.add_child(talk_btn)

	collection_btn = Button.new()
	collection_btn.custom_minimum_size = Vector2(360, 48)
	collection_btn.pressed.connect(func() -> void:
		if Dialogic.current_timeline == null:
			GameDirector.go_to_collection()
	)
	vbox.add_child(collection_btn)

	select_boss_btn = Button.new()
	select_boss_btn.custom_minimum_size = Vector2(360, 48)
	select_boss_btn.pressed.connect(_on_cycle_boss)
	vbox.add_child(select_boss_btn)

	boss_desc_label = Label.new()
	boss_desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	boss_desc_label.custom_minimum_size = Vector2(440, 40)
	boss_desc_label.modulate = Color(0.82, 0.88, 0.95, 1.0)
	boss_desc_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(boss_desc_label)

	battle_btn = Button.new()
	battle_btn.custom_minimum_size = Vector2(360, 50)
	battle_btn.pressed.connect(func() -> void:
		if Dialogic.current_timeline == null:
			GameDirector.go_to_battle()
	)
	vbox.add_child(battle_btn)

	lang_btn = Button.new()
	lang_btn.custom_minimum_size = Vector2(360, 44)
	lang_btn.pressed.connect(_on_cycle_language)
	vbox.add_child(lang_btn)


func _on_cycle_boss() -> void:
	if Dialogic.current_timeline != null or GameData.boss_order.is_empty():
		return
	var idx: int = GameData.boss_order.find(GameDirector.selected_boss_id)
	var next_id: String = GameData.boss_order[(idx + 1) % GameData.boss_order.size()]
	GameDirector.select_boss(next_id)
	_refresh_info()


func _on_cycle_language() -> void:
	if Dialogic.current_timeline != null:
		return
	var locales: Array[String] = SaveManager.SUPPORTED_LOCALES
	var idx: int = locales.find(SaveManager.locale)
	var next_locale: String = locales[(idx + 1) % locales.size()]
	SaveManager.set_locale(next_locale)
	_refresh_info()


func _on_talk_pressed() -> void:
	if Dialogic.current_timeline != null:
		return
	if ResourceLoader.exists("res://vn/hub_intro.dtl"):
		Dialogic.start("res://vn/hub_intro.dtl")
		Dialogic.timeline_ended.connect(_refresh_info, CONNECT_ONE_SHOT)


func _refresh_info() -> void:
	title_label.text = tr("UI_HUB_TITLE")
	talk_btn.text = tr("UI_HUB_TALK")
	var unread_count: int = SaveManager.unread_lore_char_ids.size()
	collection_btn.text = tr("UI_HUB_COLLECTION") if unread_count == 0 else "%s (%d)" % [tr("UI_HUB_COLLECTION"), unread_count]
	battle_btn.text = tr("UI_HUB_BATTLE")
	lang_btn.text = tr("UI_HUB_LANG")

	var boss: BossDefinition = GameDirector.get_current_boss()
	if boss != null:
		var status_text: String = tr("UI_HUB_BOSS_DEFEATED") if SaveManager.defeated_bosses.has(boss.id) else (tr("UI_HUB_BOSS_ACTIVE") % boss.max_hp)
		select_boss_btn.text = tr("UI_HUB_BOSS_BTN") % [tr(boss.name_key), status_text]
		boss_desc_label.text = tr(boss.desc_key)

	var env_display: String = SaveManager.equipped_env_id
	var env_obj: ZoneEffect = GameData.get_environment(SaveManager.equipped_env_id)
	if env_obj != null:
		env_display = tr(env_obj.name_key)

	var flags_str: String = str(SaveManager.story_flags.keys()) if not SaveManager.story_flags.is_empty() else tr("UI_NONE")
	info_label.text = tr("UI_HUB_INFO") % [
		env_display,
		flags_str
	]
