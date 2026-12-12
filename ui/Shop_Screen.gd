class_name ShopScreen
extends Control

const SPELL_UNLOCK_COST: int = 40
const SPELL_UPGRADE_BASE_COST: int = 50
const MAX_SPELL_LEVEL: int = 5
const ENV_UNLOCK_COST: int = 50

var gold_label: Label
var status_label: Label
var list_vbox: VBoxContainer
var inspect_popup: CardInspectPopup


func _ready() -> void:
	GameData.ensure_loaded()
	_build_ui()
	refresh_ui()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.12, 0.15, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var root_vbox := VBoxContainer.new()
	root_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_vbox.add_theme_constant_override("separation", 10)
	root_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(root_vbox)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	top_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(top_bar)

	gold_label = Label.new()
	gold_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gold_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(gold_label)

	if OS.is_debug_build():
		var add_gold_btn := Button.new()
		add_gold_btn.text = tr("UI_SHOP_ADD_GOLD")
		add_gold_btn.custom_minimum_size = Vector2(160, 42)
		add_gold_btn.pressed.connect(func() -> void:
			SaveManager.gold += 100
			SaveManager.save_game()
			status_label.text = tr("UI_SHOP_MSG_GOLD")
			refresh_ui()
		)
		top_bar.add_child(add_gold_btn)

		var reset_btn := Button.new()
		reset_btn.text = tr("UI_SHOP_RESET")
		reset_btn.custom_minimum_size = Vector2(140, 42)
		reset_btn.pressed.connect(func() -> void:
			SaveManager.reset_to_new_game()
			SaveManager.save_game()
			status_label.text = tr("UI_SHOP_MSG_RESET")
			refresh_ui()
		)
		top_bar.add_child(reset_btn)

	var hub_btn := Button.new()
	hub_btn.text = tr("UI_SHOP_TO_HUB")
	hub_btn.custom_minimum_size = Vector2(120, 42)
	hub_btn.pressed.connect(func() -> void:
		GameDirector.go_to_hub()
	)
	top_bar.add_child(hub_btn)

	status_label = Label.new()
	status_label.text = tr("UI_SHOP_SUBTITLE")
	status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(status_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(scroll)

	list_vbox = VBoxContainer.new()
	list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vbox.add_theme_constant_override("separation", 10)
	list_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(list_vbox)

	inspect_popup = CardInspectPopup.new()
	add_child(inspect_popup)


func _ensure_creature_entry(creature_id: String) -> Dictionary:
	if not SaveManager.owned_creatures.has(creature_id):
		var def: CardDefinition = GameData.get_creature(creature_id)
		var def_spell: String = def.default_spell_id if def != null else ""
		var unlocked_sp: Array[String] = [def_spell] if def_spell != "" else []
		var is_starter: bool = SaveManager.STARTER_CREATURE_IDS.has(creature_id)
		SaveManager.owned_creatures[creature_id] = {
			"unlocked": is_starter,
			"deck_copies": SaveManager.MAX_COPIES_PER_CREATURE if is_starter else 0,
			"equipped_spell_id": def_spell,
			"unlocked_spells": unlocked_sp,
			"spell_level": 1
		}
	return SaveManager.owned_creatures[creature_id]


func _format_def_short_tags(def: CardDefinition) -> String:
	var tags: Array[String] = CardInspectPopup.collect_def_tags(def)
	if tags.is_empty():
		return tr("UI_NONE")
	var badges: Array[String] = []
	for raw in tags:
		var base: String = raw.get_slice(":", 0)
		var param: String = raw.get_slice(":", 1) if raw.contains(":") else ""
		var key: String = BoardSlot.SHORT_TAG_KEYS.get(base, "")
		if key == "":
			continue
		var txt: String = tr(key)
		if txt.contains("%s"):
			txt = txt % param
		if not badges.has(txt):
			badges.append(txt)
	return " ".join(badges) if not badges.is_empty() else tr("UI_NONE")


func refresh_ui() -> void:
	gold_label.text = tr("UI_SHOP_TITLE") % SaveManager.gold

	for child in list_vbox.get_children():
		child.queue_free()

	var env_header := Label.new()
	env_header.text = tr("UI_SHOP_ENV_HEADER")
	env_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list_vbox.add_child(env_header)

	for env_id in GameData.environments.keys():
		var z: ZoneEffect = GameData.environments[env_id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		list_vbox.add_child(row)

		var env_name: String = tr(z.name_key) if z.name_key != "" else z.id
		var cond_str: String = _format_env_condition(z)

		var lbl := Label.new()
		lbl.text = tr("UI_SHOP_ENV_ROW") % [env_name, cond_str]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(lbl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(210, 42)
		if SaveManager.equipped_env_id == z.id:
			btn.text = tr("UI_SHOP_EQUIPPED")
			btn.disabled = true
		elif SaveManager.unlocked_env_ids.has(z.id):
			btn.text = tr("UI_SHOP_EQUIP_FREE")
			btn.pressed.connect(_on_equip_env.bind(z.id))
		else:
			btn.text = tr("UI_SHOP_UNLOCK_ENV") % ENV_UNLOCK_COST
			btn.disabled = SaveManager.gold < ENV_UNLOCK_COST
			btn.pressed.connect(_on_buy_env.bind(z.id))
		row.add_child(btn)

	var cr_header := Label.new()
	cr_header.text = "\n" + (tr("UI_SHOP_CR_HEADER") % [SaveManager.get_active_deck_size(), SaveManager.MAX_DECK_SIZE])
	cr_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list_vbox.add_child(cr_header)

	for cid in GameData.creatures.keys():
		var cid_str: String = str(cid)
		var def: CardDefinition = GameData.creatures[cid]
		var entry: Dictionary = _ensure_creature_entry(cid_str)
		var is_unlocked: bool = bool(entry.get("unlocked", false))
		var equipped_id: String = str(entry.get("equipped_spell_id", def.default_spell_id))
		var unlocked_list: Array = entry.get("unlocked_spells", [def.default_spell_id])
		var sp_level: int = int(entry.get("spell_level", 1))

		var panel := PanelContainer.new()
		panel.mouse_filter = Control.MOUSE_FILTER_PASS
		list_vbox.add_child(panel)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 8)
		hbox.mouse_filter = Control.MOUSE_FILTER_PASS
		panel.add_child(hbox)

		var info_vbox := VBoxContainer.new()
		info_vbox.custom_minimum_size = Vector2(230, 0)
		info_vbox.add_theme_constant_override("separation", 2)
		info_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(info_vbox)

		var info := Label.new()
		info.text = tr("UI_SHOP_CR_ROW") % [tr(def.name_key), def.mana_cost, def.attack, def.health]
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info_vbox.add_child(info)

		var tags_lbl := Label.new()
		tags_lbl.text = tr("UI_SHOP_CR_TAGS") % _format_def_short_tags(def)
		tags_lbl.add_theme_font_size_override("font_size", 11)
		tags_lbl.modulate = Color(1.0, 0.90, 0.55, 0.95)
		tags_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info_vbox.add_child(tags_lbl)

		var inspect_btn := Button.new()
		inspect_btn.text = tr("UI_SHOP_INSPECT")
		inspect_btn.custom_minimum_size = Vector2(92, 42)
		inspect_btn.pressed.connect(func() -> void:
			inspect_popup.show_creature(def, equipped_id, sp_level)
		)
		hbox.add_child(inspect_btn)

		if not is_unlocked:
			var unlock_cr_btn := Button.new()
			unlock_cr_btn.text = tr("UI_SHOP_CREATURE_UNLOCK") % def.unlock_cost
			unlock_cr_btn.custom_minimum_size = Vector2(220, 42)
			unlock_cr_btn.disabled = SaveManager.gold < def.unlock_cost
			unlock_cr_btn.pressed.connect(_on_buy_creature.bind(cid_str))
			hbox.add_child(unlock_cr_btn)
			continue

		var copies: int = SaveManager.get_deck_copies(cid_str)
		var deck_btn := Button.new()
		deck_btn.text = tr("UI_SHOP_DECK_COPIES") % [copies, SaveManager.MAX_COPIES_PER_CREATURE]
		deck_btn.custom_minimum_size = Vector2(145, 42)
		deck_btn.pressed.connect(_on_cycle_deck_copies.bind(cid_str))
		hbox.add_child(deck_btn)

		var all_spell_ids: Array[String] = []
		if def.default_spell_id != "":
			all_spell_ids.append(def.default_spell_id)
		for alt_id in def.alt_spell_ids:
			if not all_spell_ids.has(alt_id):
				all_spell_ids.append(alt_id)

		for sid in all_spell_ids:
			var sp: SpellDefinition = GameData.get_spell(sid)
			var sp_name: String = tr(sp.name_key) if sp != null else sid
			var sp_btn := Button.new()
			sp_btn.custom_minimum_size = Vector2(185, 42)
			if equipped_id == sid:
				sp_btn.text = tr("UI_SHOP_SPELL_ACTIVE") % sp_name
				sp_btn.disabled = true
			elif unlocked_list.has(sid):
				sp_btn.text = tr("UI_SHOP_SPELL_EQUIP") % sp_name
				sp_btn.pressed.connect(_on_equip_spell.bind(cid_str, sid))
			else:
				sp_btn.text = tr("UI_SHOP_SPELL_UNLOCK") % [sp_name, SPELL_UNLOCK_COST]
				sp_btn.disabled = SaveManager.gold < SPELL_UNLOCK_COST
				sp_btn.pressed.connect(_on_buy_spell.bind(cid_str, sid))
			hbox.add_child(sp_btn)

		if sp_level < MAX_SPELL_LEVEL:
			var upg_cost: int = SPELL_UPGRADE_BASE_COST * sp_level
			var upg_btn := Button.new()
			upg_btn.custom_minimum_size = Vector2(205, 42)
			upg_btn.text = tr("UI_SHOP_UPGRADE_SPELL") % [sp_level + 1, upg_cost]
			upg_btn.disabled = SaveManager.gold < upg_cost
			upg_btn.pressed.connect(_on_upgrade_spell.bind(cid_str, upg_cost))
			hbox.add_child(upg_btn)


func _format_env_condition(z: ZoneEffect) -> String:
	match z.condition_type:
		ZoneEffect.ConditionType.ENEMY_KILLS:
			return tr_n("PLURAL_KILLS", "PLURAL_KILLS", z.target_count) % z.target_count
		ZoneEffect.ConditionType.TURNS_PASSED:
			return tr_n("PLURAL_TURNS", "PLURAL_TURNS", z.target_count) % z.target_count
		_:
			return tr_n("PLURAL_DAMAGE", "PLURAL_DAMAGE", z.target_count) % z.target_count


func _on_buy_creature(creature_id: String) -> void:
	var def: CardDefinition = GameData.get_creature(creature_id)
	if def == null or SaveManager.gold < def.unlock_cost:
		return
	var entry: Dictionary = _ensure_creature_entry(creature_id)
	if bool(entry.get("unlocked", false)):
		return

	SaveManager.gold -= def.unlock_cost
	entry["unlocked"] = true
	var free_slots: int = maxi(0, SaveManager.MAX_DECK_SIZE - SaveManager.get_active_deck_size())
	entry["deck_copies"] = mini(SaveManager.MAX_COPIES_PER_CREATURE, free_slots)
	SaveManager.save_game()
	status_label.text = tr("UI_SHOP_MSG_CREATURE_BOUGHT") % tr(def.name_key)
	refresh_ui()


func _on_cycle_deck_copies(creature_id: String) -> void:
	var def: CardDefinition = GameData.get_creature(creature_id)
	if def == null:
		return
	var cur: int = SaveManager.get_deck_copies(creature_id)
	var next_copies: int = (cur + 1) % (SaveManager.MAX_COPIES_PER_CREATURE + 1)
	var projected_total: int = SaveManager.get_active_deck_size() - cur + next_copies

	if projected_total > SaveManager.MAX_DECK_SIZE:
		next_copies = 0
		projected_total = SaveManager.get_active_deck_size() - cur

	if projected_total < SaveManager.MIN_DECK_SIZE:
		status_label.text = tr("UI_SHOP_MSG_DECK_MIN") % SaveManager.MIN_DECK_SIZE
		return

	if SaveManager.set_deck_copies(creature_id, next_copies):
		status_label.text = tr("UI_SHOP_MSG_DECK_UPDATED") % [
			tr(def.name_key),
			next_copies,
			SaveManager.MAX_COPIES_PER_CREATURE,
			SaveManager.get_active_deck_size()
		]
		refresh_ui()


func _on_buy_env(env_id: String) -> void:
	if SaveManager.gold < ENV_UNLOCK_COST:
		return
	SaveManager.gold -= ENV_UNLOCK_COST
	if not SaveManager.unlocked_env_ids.has(env_id):
		SaveManager.unlocked_env_ids.append(env_id)
	SaveManager.equipped_env_id = env_id
	SaveManager.save_game()
	var z: ZoneEffect = GameData.get_environment(env_id)
	status_label.text = tr("UI_SHOP_MSG_ENV_BOUGHT") % (tr(z.name_key) if z != null else env_id)
	refresh_ui()


func _on_equip_env(env_id: String) -> void:
	SaveManager.equipped_env_id = env_id
	SaveManager.save_game()
	var z: ZoneEffect = GameData.get_environment(env_id)
	status_label.text = tr("UI_SHOP_MSG_ENV_EQUIPPED") % (tr(z.name_key) if z != null else env_id)
	refresh_ui()


func _on_buy_spell(creature_id: String, spell_id: String) -> void:
	if SaveManager.gold < SPELL_UNLOCK_COST:
		return
	SaveManager.gold -= SPELL_UNLOCK_COST
	var entry: Dictionary = _ensure_creature_entry(creature_id)
	var unlocked_list: Array = entry.get("unlocked_spells", [])
	if not unlocked_list.has(spell_id):
		unlocked_list.append(spell_id)
	entry["unlocked_spells"] = unlocked_list
	entry["equipped_spell_id"] = spell_id
	SaveManager.save_game()
	var def: CardDefinition = GameData.get_creature(creature_id)
	status_label.text = tr("UI_SHOP_MSG_SPELL_BOUGHT") % (tr(def.name_key) if def != null else creature_id)
	refresh_ui()


func _on_equip_spell(creature_id: String, spell_id: String) -> void:
	var entry: Dictionary = _ensure_creature_entry(creature_id)
	entry["equipped_spell_id"] = spell_id
	SaveManager.save_game()
	var def: CardDefinition = GameData.get_creature(creature_id)
	status_label.text = tr("UI_SHOP_MSG_SPELL_EQUIPPED") % (tr(def.name_key) if def != null else creature_id)
	refresh_ui()


func _on_upgrade_spell(creature_id: String, cost: int) -> void:
	if SaveManager.gold < cost:
		return
	var entry: Dictionary = _ensure_creature_entry(creature_id)
	var cur_lvl: int = int(entry.get("spell_level", 1))
	if cur_lvl >= MAX_SPELL_LEVEL:
		return
	SaveManager.gold -= cost
	entry["spell_level"] = cur_lvl + 1
	SaveManager.save_game()
	var equipped_id: String = str(entry.get("equipped_spell_id", ""))
	var sp: SpellDefinition = GameData.get_spell(equipped_id)
	var sp_name: String = tr(sp.name_key) if sp != null else equipped_id
	status_label.text = tr("UI_SHOP_MSG_SPELL_UPGRADED") % [sp_name, cur_lvl + 1]
	refresh_ui()
