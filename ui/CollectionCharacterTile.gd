class_name CollectionCharacterTile
extends PanelContainer

signal inspect_requested(char_def: CharacterDefinition)

var character_def: CharacterDefinition = null

var _built: bool = false
var _card_panel: PanelContainer
var _hit_btn: Button
var _portrait_rect: TextureRect
var _portrait_placeholder: ColorRect
var _name_label: Label
var _unread_badge: PanelContainer
var _unread_label: Label
var _role_label: Label
var _status_label: Label
var _entries_label: Label


static func get_role_label(role: String) -> String:
	if role.strip_edges().to_lower() == "boss":
		return TranslationServer.translate("UI_COL_ROLE_BOSS")
	return TranslationServer.translate("UI_COL_ROLE_NPC")


static func get_character_lore_stats(char_def: CharacterDefinition) -> Dictionary:
	if char_def == null:
		return {
			"is_open": false,
			"is_defeated": false,
			"unlocked_count": 0,
			"hidden_count": 0,
			"total_count": 0,
			"entries": []
		}
	var chrono: Dictionary = LoreEvaluator.build_chronology(
		char_def,
		SaveManager.story_flags,
		SaveManager.story_choices,
		SaveManager.defeated_bosses,
		SaveManager.unlocked_lore_ids
	)
	var unlocked_entries: Array = chrono.get("entries", []) as Array
	var is_defeated: bool = char_def.boss_id != "" and SaveManager.defeated_bosses.has(char_def.boss_id)
	var is_open: bool = is_defeated or not unlocked_entries.is_empty()
	return {
		"is_open": is_open,
		"is_defeated": is_defeated,
		"unlocked_count": unlocked_entries.size(),
		"hidden_count": int(chrono.get("hidden_count", 0)),
		"total_count": int(chrono.get("total_count", char_def.lore_entries.size())),
		"entries": unlocked_entries
	}


func _ready() -> void:
	if not _built:
		_build_ui()


func _build_ui() -> void:
	if _built:
		return
	_built = true

	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(200, 210)
	mouse_filter = Control.MOUSE_FILTER_PASS

	var root_margin := MarginContainer.new()
	root_margin.add_theme_constant_override("margin_left", 6)
	root_margin.add_theme_constant_override("margin_right", 6)
	root_margin.add_theme_constant_override("margin_top", 6)
	root_margin.add_theme_constant_override("margin_bottom", 6)
	root_margin.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(root_margin)

	_card_panel = PanelContainer.new()
	_card_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_card_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	root_margin.add_child(_card_panel)

	var card_margin := MarginContainer.new()
	card_margin.add_theme_constant_override("margin_left", 10)
	card_margin.add_theme_constant_override("margin_right", 10)
	card_margin.add_theme_constant_override("margin_top", 8)
	card_margin.add_theme_constant_override("margin_bottom", 8)
	card_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_panel.add_child(card_margin)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_margin.add_child(content)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(header)

	_name_label = Label.new()
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_label.add_theme_font_size_override("font_size", 15)
	_name_label.clip_text = true
	_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(_name_label)

	_unread_badge = PanelContainer.new()
	_unread_badge.visible = false
	_unread_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge_style := StyleBoxFlat.new()
	badge_style.bg_color = Color(0.76, 0.22, 0.16, 1.0)
	badge_style.set_corner_radius_all(4)
	badge_style.content_margin_left = 6
	badge_style.content_margin_right = 6
	badge_style.content_margin_top = 2
	badge_style.content_margin_bottom = 2
	_unread_badge.add_theme_stylebox_override("panel", badge_style)
	header.add_child(_unread_badge)

	_unread_label = Label.new()
	_unread_label.add_theme_font_size_override("font_size", 11)
	_unread_label.modulate = Color(1.0, 0.96, 0.90, 1.0)
	_unread_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unread_badge.add_child(_unread_label)

	_portrait_rect = TextureRect.new()
	_portrait_rect.custom_minimum_size = Vector2(0, 96)
	_portrait_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_rect.visible = false
	_portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(_portrait_rect)

	_portrait_placeholder = ColorRect.new()
	_portrait_placeholder.custom_minimum_size = Vector2(0, 96)
	_portrait_placeholder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_portrait_placeholder.color = Color(0.22, 0.24, 0.30, 1.0)
	_portrait_placeholder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(_portrait_placeholder)

	var meta_row := HBoxContainer.new()
	meta_row.add_theme_constant_override("separation", 6)
	meta_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(meta_row)

	_role_label = Label.new()
	_role_label.add_theme_font_size_override("font_size", 12)
	_role_label.modulate = Color(0.84, 0.86, 0.92, 0.88)
	_role_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meta_row.add_child(_role_label)

	_status_label = Label.new()
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_label.add_theme_font_size_override("font_size", 12)
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meta_row.add_child(_status_label)

	_entries_label = Label.new()
	_entries_label.add_theme_font_size_override("font_size", 12)
	_entries_label.modulate = Color(0.82, 0.86, 0.94, 0.88)
	_entries_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(_entries_label)

	_hit_btn = Button.new()
	_hit_btn.flat = true
	_hit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hit_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hit_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_hit_btn.pressed.connect(func() -> void:
		if character_def != null:
			inspect_requested.emit(character_def)
	)
	_card_panel.add_child(_hit_btn)


func setup(char_def: CharacterDefinition) -> void:
	if not _built:
		_build_ui()
	character_def = char_def
	if char_def == null:
		visible = false
		return
	visible = true

	var stats: Dictionary = get_character_lore_stats(char_def)
	var is_open: bool = bool(stats.get("is_open", false))
	var is_unread: bool = SaveManager.unread_lore_char_ids.has(char_def.id)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.16, 0.19, 0.25, 1.0) if is_open else Color(0.13, 0.14, 0.18, 1.0)
	style.border_color = Color(0.82, 0.42, 0.28, 1.0) if is_unread else (Color(0.46, 0.56, 0.72, 1.0) if is_open else Color(0.28, 0.30, 0.36, 1.0))
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	_card_panel.add_theme_stylebox_override("panel", style)

	_name_label.text = tr(char_def.name_key)
	_role_label.text = get_role_label(char_def.role)
	_status_label.text = tr("UI_COL_CHAR_STATUS_OPEN") if is_open else tr("UI_COL_CHAR_STATUS_LOCKED")
	_status_label.modulate = Color(0.55, 0.94, 0.64, 1.0) if is_open else Color(0.72, 0.74, 0.80, 0.78)
	_entries_label.text = tr("UI_COL_CHARS_LORE_SUMMARY") % [
		int(stats.get("unlocked_count", 0)),
		int(stats.get("total_count", 0))
	]

	_unread_label.text = tr("UI_COL_TILE_UNREAD")
	_unread_badge.visible = is_unread

	var portrait_tex: Texture2D = null
	if char_def.portrait_path != "" and ResourceLoader.exists(char_def.portrait_path):
		portrait_tex = load(char_def.portrait_path) as Texture2D

	if portrait_tex != null:
		_portrait_rect.texture = portrait_tex
		_portrait_rect.modulate = Color(1.0, 1.0, 1.0, 1.0) if is_open else Color(0.58, 0.62, 0.70, 0.85)
		_portrait_rect.visible = true
		_portrait_placeholder.visible = false
	else:
		_portrait_rect.visible = false
		_portrait_placeholder.visible = true
