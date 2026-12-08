class_name CardWidget
extends PanelContainer

signal card_clicked(widget: CardWidget)

const SCHOOL_KEYS: Dictionary = {
	CardDefinition.School.NONE: "SCHOOL_NONE",
	CardDefinition.School.DESTRUCTION: "SCHOOL_DESTRUCTION",
	CardDefinition.School.WRATH: "SCHOOL_WRATH",
	CardDefinition.School.LUST: "SCHOOL_LUST",
	CardDefinition.School.GREED: "SCHOOL_GREED",
	CardDefinition.School.GLUTTONY: "SCHOOL_GLUTTONY"
}

const TAG_KEYS: Dictionary = {
	"divine_shield": "TAG_DIVINE_SHIELD",
	"taunt": "TAG_TAUNT",
	"deathrattle_draw": "TAG_DEATHRATTLE_DRAW",
	"lifesteal": "TAG_LIFESTEAL"
}

var hand_index: int = 0
var card: CardInstance = null
var is_selected: bool = false

@onready var info_label: Label = $Label


func _ready() -> void:
	custom_minimum_size = Vector2(122, 178)
	info_label.custom_minimum_size = Vector2(110, 0)


func setup_card(p_index: int, p_card: CardInstance) -> void:
	hand_index = p_index
	card = p_card
	var school_str: String = tr(SCHOOL_KEYS.get(card.creature_def.school, "SCHOOL_NONE"))
	var trait_lines: Array[String] = []
	for t in card.creature_def.tags:
		if TAG_KEYS.has(t):
			trait_lines.append("[%s]" % tr(TAG_KEYS[t]))
	var trait_block: String = ("\n" + "\n".join(trait_lines)) if not trait_lines.is_empty() else ""

	var spell_line: String = ""
	if card.bound_spell != null:
		spell_line = "\n" + (tr("UI_CARD_SPELL_LINE") % [tr(card.bound_spell.name_key), card.bound_spell.mana_cost])

	info_label.text = tr("UI_CARD_TEXT") % [
		card.current_mana_cost,
		tr(card.creature_def.name_key),
		school_str,
		card.current_attack,
		card.current_health,
		trait_block + spell_line
	]
	self_modulate = Color(1.0, 0.95, 0.85, 1.0)


func set_selected(selected: bool) -> void:
	is_selected = selected
	offset_transform_visual_only = false
	offset_transform_enabled = true
	offset_transform_position = Vector2(0.0, -22.0) if selected else Vector2.ZERO
	if selected:
		self_modulate = Color(1.0, 0.9, 0.4, 1.0)
	elif card != null:
		setup_card(hand_index, card)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			card_clicked.emit(self)
			accept_event()
