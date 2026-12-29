class_name LoreEntry
extends RefCounted

var id: String = ""
var order: int = 0
var group: String = ""
var priority: int = 0
var text_key: String = ""
var required_flags: Array[String] = []
var required_choices: Dictionary = {}
var required_defeated_bosses: Array[String] = []
var required_lore_ids: Array[String] = []
var is_spoiler: bool = false
