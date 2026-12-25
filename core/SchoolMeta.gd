class_name SchoolMeta
extends RefCounted

const SCHOOL_KEYS: Dictionary = {
	CardDefinition.School.NONE: "SCHOOL_NONE",
	CardDefinition.School.DESTRUCTION: "SCHOOL_DESTRUCTION",
	CardDefinition.School.WRATH: "SCHOOL_WRATH",
	CardDefinition.School.LUST: "SCHOOL_LUST",
	CardDefinition.School.GREED: "SCHOOL_GREED",
	CardDefinition.School.GLUTTONY: "SCHOOL_GLUTTONY"
}

const SCHOOL_COLORS: Dictionary = {
	CardDefinition.School.NONE: Color(0.24, 0.26, 0.30, 1.0),
	CardDefinition.School.DESTRUCTION: Color(0.50, 0.18, 0.15, 1.0),
	CardDefinition.School.WRATH: Color(0.54, 0.26, 0.11, 1.0),
	CardDefinition.School.LUST: Color(0.46, 0.18, 0.38, 1.0),
	CardDefinition.School.GREED: Color(0.48, 0.38, 0.12, 1.0),
	CardDefinition.School.GLUTTONY: Color(0.17, 0.38, 0.24, 1.0)
}

const SCHOOL_CARD_ART_TINTS: Dictionary = {
	CardDefinition.School.NONE: Color(0.76, 0.75, 0.72, 1.0),
	CardDefinition.School.DESTRUCTION: Color(0.84, 0.62, 0.58, 1.0),
	CardDefinition.School.WRATH: Color(0.86, 0.68, 0.54, 1.0),
	CardDefinition.School.LUST: Color(0.82, 0.62, 0.76, 1.0),
	CardDefinition.School.GREED: Color(0.86, 0.78, 0.56, 1.0),
	CardDefinition.School.GLUTTONY: Color(0.62, 0.78, 0.66, 1.0)
}

const SCHOOL_SLOT_ART_TINTS: Dictionary = {
	CardDefinition.School.NONE: Color(0.32, 0.34, 0.38, 1.0),
	CardDefinition.School.DESTRUCTION: Color(0.58, 0.28, 0.24, 1.0),
	CardDefinition.School.WRATH: Color(0.62, 0.36, 0.22, 1.0),
	CardDefinition.School.LUST: Color(0.56, 0.28, 0.48, 1.0),
	CardDefinition.School.GREED: Color(0.60, 0.50, 0.24, 1.0),
	CardDefinition.School.GLUTTONY: Color(0.26, 0.50, 0.34, 1.0)
}


static func get_name_key(school: CardDefinition.School) -> String:
	return str(SCHOOL_KEYS.get(school, "SCHOOL_NONE"))


static func get_color(school: CardDefinition.School) -> Color:
	return SCHOOL_COLORS.get(school, SCHOOL_COLORS[CardDefinition.School.NONE]) as Color


static func get_card_art_tint(school: CardDefinition.School) -> Color:
	return SCHOOL_CARD_ART_TINTS.get(school, SCHOOL_CARD_ART_TINTS[CardDefinition.School.NONE]) as Color


static func get_slot_art_tint(school: CardDefinition.School) -> Color:
	return SCHOOL_SLOT_ART_TINTS.get(school, SCHOOL_SLOT_ART_TINTS[CardDefinition.School.NONE]) as Color
