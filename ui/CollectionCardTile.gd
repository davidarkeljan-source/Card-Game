class_name CollectionCardTile
extends PanelContainer

signal inspect_requested(def: CardDefinition)
signal deck_change_requested(creature_id: String, delta: int)

var card_def: CardDefinition = null
var copies_count: int = 0
var is_deck_full: bool = false

var _built: bool = false
var _card_panel: PanelContainer
var _hit_btn: Button
var _mana_label: Label
var _name_label: Label
var _school_label: Label
var _art_rect: TextureRect
var _art_placeholder: ColorRect
var _stats_label: Label
var _spell_label: Label
var _traits_label: Label
var _minus_btn: Button
var _copies_label: Label
var _plus_btn: Button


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

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 6)
	root_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	root_margin.add_child(root_vbox)

	# Кликабельная область карты
	_card_panel = PanelContainer.new()
	_card_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_card_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(_card_panel)

	var card_margin := MarginContainer.new()
	card_margin.add_theme_constant_override("margin_left", 8)
	card_margin.add_theme_constant_override("margin_right", 8)
	card_margin.add_theme_constant_override("margin_top", 8)
	card_margin.add_theme_constant_override("margin_bottom", 8)
	card_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_panel.add_child(card_margin)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 4)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_margin.add_child(content)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(header)

	_mana_label = Label.new()
	_mana_label.add_theme_font_size_override("font_size", 16)
	_mana_label.modulate = Color(0.98, 0.85, 0.42, 1.0)
	_mana_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(_mana_label)

	_name_label = Label.new()
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_label.add_theme_font_size_override("font_size", 15)
	_name_label.clip_text = true
	_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(_name_label)

	_school_label = Label.new()
	_school_label.add_theme_font_size_override("font_size", 12)
	_school_label.modulate = Color(0.84, 0.86, 0.90, 0.85)
	_school_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(_school_label)

	_art_rect = TextureRect.new()
	_art_rect.custom_minimum_size = Vector2(0, 52)
	_art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_art_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_art_rect.visible = false
	_art_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(_art_rect)

	_art_placeholder = ColorRect.new()
	_art_placeholder.custom_minimum_size = Vector2(0, 40)
	_art_placeholder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_art_placeholder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(_art_placeholder)

	_traits_label = Label.new()
	_traits_label.add_theme_font_size_override("font_size", 12)
	_traits_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_traits_label.max_lines_visible = 2
	_traits_label.clip_text = true
	_traits_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_traits_label.modulate = Color(0.88, 0.90, 0.94, 0.92)
	_traits_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(_traits_label)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 6)
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(footer)

	_stats_label = Label.new()
	_stats_label.add_theme_font_size_override("font_size", 15)
	_stats_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(_stats_label)

	_spell_label = Label.new()
	_spell_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spell_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_spell_label.add_theme_font_size_override("font_size", 12)
	_spell_label.clip_text = true
	_spell_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_spell_label.modulate = Color(0.76, 0.86, 0.98, 0.95)
	_spell_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(_spell_label)

	_hit_btn = Button.new()
	_hit_btn.flat = true
	_hit_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_hit_btn.pressed.connect(func() -> void:
		if card_def != null:
			inspect_requested.emit(card_def)
	)
	_card_panel.add_child(_hit_btn)

	# Строка управления копиями под картой
	var controls_row := HBoxContainer.new()
	controls_row.add_theme_constant_override("separation", 6)
	controls_row.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(controls_row)

	_minus_btn = Button.new()
	_minus_btn.text = "-"
	_minus_btn.custom_minimum_size = Vector2(44, 34)
	_minus_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_minus_btn.pressed.connect(func() -> void:
		if card_def != null:
			deck_change_requested.emit(card_def.id, -1)
	)
	controls_row.add_child(_minus_btn)

	_copies_label = Label.new()
	_copies_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_copies_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_copies_label.add_theme_font_size_override("font_size", 15)
	_copies_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls_row.add_child(_copies_label)

	_plus_btn = Button.new()
	_plus_btn.text = "+"
	_plus_btn.custom_minimum_size = Vector2(44, 34)
	_plus_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_plus_btn.pressed.connect(func() -> void:
		if card_def != null:
			deck_change_requested.emit(card_def.id, 1)
	)
	controls_row.add_child(_plus_btn)


func setup(def: CardDefinition, copies: int, deck_full: bool) -> void:
	if not _built:
		_build_ui()
	card_def = def
	if def == null:
		visible = false
		return
	visible = true

	var school_col: Color = SchoolMeta.get_color(def.school)
	var style := StyleBoxFlat.new()
	style.bg_color = school_col.darkened(0.68)
	style.border_color = school_col.lightened(0.20)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.corner_radius_top_left = 6
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_left = 6
	style.corner_radius_bottom_right = 6
	_card_panel.add_theme_stylebox_override("panel", style)

	_mana_label.text = tr("UI_COL_TILE_MANA") % def.mana_cost
	_name_label.text = tr(def.name_key)
	_school_label.text = tr(SchoolMeta.get_name_key(def.school))
	_stats_label.text = tr("UI_COL_TILE_STATS") % [def.attack, def.health]

	if def.art_path != "" and ResourceLoader.exists(def.art_path):
		var tex := load(def.art_path) as Texture2D
		if tex != null:
			_art_rect.texture = tex
			_art_rect.visible = true
			_art_placeholder.visible = false
		else:
			_art_rect.visible = false
			_art_placeholder.color = school_col.darkened(0.35)
			_art_placeholder.visible = true
	else:
		_art_rect.visible = false
		_art_placeholder.color = school_col.darkened(0.35)
		_art_placeholder.visible = true

	var tags: Array[String] = TraitRegistry.collect_def_tags(def)
	var badges: Array[String] = TraitRegistry.format_short_badges(tags)
	_traits_label.text = tr("UI_CARD_NO_TRAITS") if badges.is_empty() else " · ".join(badges)

	var sp: SpellDefinition = GameData.get_spell(def.default_spell_id)
	if sp != null:
		_spell_label.text = tr("UI_CARD_SPELL_LINE") % [tr(sp.name_key), sp.mana_cost]
	else:
		_spell_label.text = tr("UI_INSPECT_NO_SPELL").strip_edges()

	update_deck_state(copies, deck_full)


func update_deck_state(copies: int, deck_full: bool) -> void:
	if not _built:
		_build_ui()
	copies_count = clampi(copies, 0, SaveManager.MAX_COPIES_PER_CREATURE)
	is_deck_full = deck_full

	_copies_label.text = "×%d" % copies_count
	_copies_label.modulate = Color(0.55, 0.95, 0.65, 1.0) if copies_count > 0 else Color(0.75, 0.78, 0.84, 0.75)
	_minus_btn.disabled = copies_count <= 0
	_plus_btn.disabled = copies_count >= SaveManager.MAX_COPIES_PER_CREATURE or is_deck_full
