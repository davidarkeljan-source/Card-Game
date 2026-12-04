class_name BoardSlot
extends PanelContainer

signal slot_clicked(slot: BoardSlot)
signal spell_button_clicked(slot: BoardSlot)

var slot_index: int = 0
var is_player_side: bool = true
var unit: CardInstance = null
var last_available_mana: int = 0

@onready var info_label: Label = $Label
var spell_btn: Button


func _ready() -> void:
	custom_minimum_size = Vector2(122, 172)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(vbox)

	info_label.reparent(vbox)
	info_label.custom_minimum_size = Vector2(110, 0)
	info_label.size_flags_vertical = Control.SIZE_EXPAND_FILL

	spell_btn = Button.new()
	spell_btn.custom_minimum_size = Vector2(110, 34)
	spell_btn.clip_text = true
	spell_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	spell_btn.visible = false
	spell_btn.pressed.connect(func() -> void:
		spell_button_clicked.emit(self)
	)
	vbox.add_child(spell_btn)


func set_unit(p_unit: CardInstance, available_mana: int = 0) -> void:
	unit = p_unit
	last_available_mana = available_mana
	if unit == null:
		info_label.text = tr("UI_SLOT_EMPTY")
		spell_btn.visible = false
		self_modulate = Color(0.55, 0.55, 0.6, 0.7)
		return

	var status_key: String = "UI_STATUS_READY" if (unit.actions_left > 0 and not unit.is_stunned) else "UI_STATUS_WAIT"
	if unit.is_stunned:
		status_key = "UI_STATUS_STUNNED"

	var badges: Array[String] = []
	if unit.has_divine_shield:
		badges.append("[%s]" % tr("TAG_DIVINE_SHIELD"))
	if unit.has_taunt():
		badges.append("[%s]" % tr("TAG_TAUNT"))
	if unit.has_lifesteal():
		badges.append("[%s]" % tr("TAG_LIFESTEAL"))
	if unit.has_deathrattle():
		badges.append("[%s]" % tr("TAG_DEATHRATTLE_DRAW"))
	var badges_line: String = ("\n" + " ".join(badges)) if not badges.is_empty() else ""

	info_label.text = tr("UI_SLOT_STATS") % [
		tr(unit.creature_def.name_key),
		unit.current_attack,
		unit.current_health,
		badges_line,
		unit.turns_on_board,
		tr(status_key)
	]

	if unit.bound_spell != null:
		spell_btn.visible = true
		var sp_name: String = tr(unit.bound_spell.name_key)
		var pwr: int = unit.get_bound_spell_power()
		if unit.spell_cooldown_left > 0:
			var turns_str: String = tr_n("PLURAL_TURNS", "PLURAL_TURNS", unit.spell_cooldown_left) % unit.spell_cooldown_left
			spell_btn.text = tr("UI_SLOT_CD_BTN") % [unit.spell_cooldown_left, sp_name]
			spell_btn.tooltip_text = tr("UI_SLOT_CD_TIP") % [sp_name, turns_str]
			spell_btn.disabled = true
		else:
			spell_btn.text = tr("UI_SLOT_SPELL_BTN") % [unit.bound_spell.mana_cost, pwr, sp_name]
			spell_btn.tooltip_text = tr("UI_SLOT_SPELL_TIP") % [sp_name, unit.bound_spell.mana_cost, pwr]
			spell_btn.disabled = not (is_player_side and unit.can_cast_bound_spell(available_mana))
	else:
		spell_btn.visible = false

	if unit.has_divine_shield:
		self_modulate = Color(1.0, 0.92, 0.55, 1.0)
	elif unit.has_taunt():
		self_modulate = Color(0.7, 0.88, 1.0, 1.0)
	elif is_player_side and unit.actions_left > 0 and not unit.is_stunned:
		self_modulate = Color(0.65, 1.0, 0.7, 1.0)
	else:
		self_modulate = Color(1.0, 1.0, 1.0, 1.0)


func set_highlighted(active: bool) -> void:
	if active:
		self_modulate = Color(1.0, 0.75, 0.35, 1.0)
	else:
		set_unit(unit, last_available_mana)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			slot_clicked.emit(self)
			accept_event()
