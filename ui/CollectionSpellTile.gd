class_name CollectionSpellTile
extends PanelContainer

signal inspect_requested(sp: SpellDefinition)

var spell_def: SpellDefinition = null

var _built: bool = false
var _card_panel: PanelContainer
var _hit_btn: Button
var _mana_label: Label
var _name_label: Label
var _school_label: Label
var _accent_bar: ColorRect
var _effect_label: Label
var _desc_label: Label
var _cooldown_label: Label
var _carriers_label: Label


static func get_effect_type_key(effect_type: SpellDefinition.EffectType) -> String:
	match effect_type:
		SpellDefinition.EffectType.HEAL_LIFESTEAL:
			return "UI_COL_EFFECT_HEAL_LIFESTEAL"
		SpellDefinition.EffectType.DRAW_CARDS:
			return "UI_COL_EFFECT_DRAW_CARDS"
		SpellDefinition.EffectType.STUN_CONTROL:
			return "UI_COL_EFFECT_STUN_CONTROL"
		SpellDefinition.EffectType.BUFF_STATS:
			return "UI_COL_EFFECT_BUFF_STATS"
		_:
			return "UI_COL_EFFECT_DAMAGE"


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
	card_margin.add_theme_constant_override("margin_top", 10)
	card_margin.add_theme_constant_override("margin_bottom", 10)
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

	_mana_label = Label.new()
	_mana_label.add_theme_font_size_override("font_size", 16)
	_mana_label.modulate = Color(0.56, 0.84, 1.0, 1.0)
	_mana_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(_mana_label)

	_name_label = Label.new()
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_label.add_theme_font_size_override("font_size", 16)
	_name_label.clip_text = true
	_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(_name_label)

	_school_label = Label.new()
	_school_label.add_theme_font_size_override("font_size", 13)
	_school_label.modulate = Color(0.86, 0.88, 0.92, 0.90)
	_school_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(_school_label)

	_accent_bar = ColorRect.new()
	_accent_bar.custom_minimum_size = Vector2(0, 6)
	_accent_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(_accent_bar)

	_effect_label = Label.new()
	_effect_label.add_theme_font_size_override("font_size", 14)
	_effect_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_effect_label.modulate = Color(0.95, 0.86, 0.56, 0.96)
	_effect_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(_effect_label)

	_desc_label = Label.new()
	_desc_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_desc_label.add_theme_font_size_override("font_size", 12)
	_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_label.max_lines_visible = 3
	_desc_label.clip_text = true
	_desc_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_desc_label.modulate = Color(0.84, 0.87, 0.92, 0.88)
	_desc_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(_desc_label)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(footer)

	_cooldown_label = Label.new()
	_cooldown_label.add_theme_font_size_override("font_size", 13)
	_cooldown_label.modulate = Color(0.88, 0.90, 0.94, 0.92)
	_cooldown_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(_cooldown_label)

	_carriers_label = Label.new()
	_carriers_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_carriers_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_carriers_label.add_theme_font_size_override("font_size", 13)
	_carriers_label.modulate = Color(0.68, 0.92, 0.74, 0.95)
	_carriers_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(_carriers_label)

	_hit_btn = Button.new()
	_hit_btn.flat = true
	_hit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hit_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hit_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_hit_btn.pressed.connect(func() -> void:
		if spell_def != null:
			inspect_requested.emit(spell_def)
	)
	_card_panel.add_child(_hit_btn)


func setup(sp: SpellDefinition) -> void:
	if not _built:
		_build_ui()
	spell_def = sp
	if sp == null:
		visible = false
		return
	visible = true

	var school_col: Color = SchoolMeta.get_color(sp.school)
	var style := StyleBoxFlat.new()
	style.bg_color = school_col.darkened(0.66)
	style.border_color = school_col.lightened(0.24)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	_card_panel.add_theme_stylebox_override("panel", style)

	_mana_label.text = tr("UI_COL_TILE_MANA") % sp.mana_cost
	_name_label.text = tr(sp.name_key)
	_school_label.text = tr(SchoolMeta.get_name_key(sp.school))
	_accent_bar.color = school_col.lightened(0.18)
	_effect_label.text = tr(get_effect_type_key(sp.effect_type))

	if sp.desc_key != "":
		var desc_text: String = tr(sp.desc_key)
		_desc_label.text = "" if desc_text == sp.desc_key else desc_text
	else:
		_desc_label.text = ""

	var carriers: Array[CardDefinition] = GameData.get_creatures_by_spell(sp.id)
	_cooldown_label.text = tr("UI_COL_TILE_COOLDOWN") % sp.cooldown_turns
	_carriers_label.text = tr("UI_COL_TILE_CARRIERS") % carriers.size()
