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

var _env_header: Label
var _cr_header: Label
var _env_rows: Dictionary = {}
var _creature_rows: Dictionary = {}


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

	_env_header = Label.new()
	_env_header.text = tr("UI_SHOP_ENV_HEADER")
	_env_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list_vbox.add_child(_env_header)

	_cr_header = Label.new()
	_cr_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list_vbox.add_child(_cr_header)

	inspect_popup = CardInspectPopup.new()
	add_child(inspect_popup)


func _format_def_short_tags(def: CardDefinition) -> String:
	var tags: Array[String] = CardInspectPopup.collect_def_tags(def)
	if tags.is_empty():
		return tr("UI_NONE")
	var badges: Array[String] = TraitRegistry.format_short_badges(tags)
	return " ".join(badges) if not badges.is_empty() else tr("UI_NONE")


func _reconnect_pressed(btn: Button, cb: Callable) -> void:
	for conn in btn.pressed.get_connections():
		var callable: Callable = conn.get("callable", Callable())
		if callable.is_valid():
			btn.pressed.disconnect(callable)
	btn.pressed.connect(cb)


func _ensure_env_row(env_id: String) -> Dictionary:
	if _env_rows.has(env_id):
		return _env_rows[env_id] as Dictionary

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_PASS

	var lbl := Label.new()
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lbl)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(210, 42)
	row.add_child(btn)

	var insert_idx: int = _cr_header.get_index()
	list_vbox.add_child(row)
	list_vbox.move_child(row, insert_idx)

	var entry := {"row": row, "label": lbl, "btn": btn}
	_env_rows[env_id] = entry
	return entry


func _ensure_creature_row(cid_str: String) -> Dictionary:
	if _creature_rows.has(cid_str):
		return _creature_rows[cid_str] as Dictionary

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	list_vbox.add_child(panel)

	var row_flow := HFlowContainer.new()
	row_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_flow.add_theme_constant_override("h_separation", 8)
	row_flow.add_theme_constant_override("v_separation", 6)
	row_flow.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_child(row_flow)

	var info_vbox := VBoxContainer.new()
	info_vbox.custom_minimum_size = Vector2(230, 0)
	info_vbox.add_theme_constant_override("separation", 2)
	info_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row_flow.add_child(info_vbox)

	var info := Label.new()
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_vbox.add_child(info)

	var tags_lbl := Label.new()
	tags_lbl.add_theme_font_size_override("font_size", 11)
	tags_lbl.modulate = Color(1.0, 0.90, 0.55, 0.95)
	tags_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_vbox.add_child(tags_lbl)

	var inspect_btn := Button.new()
	inspect_btn.text = tr("UI_SHOP_INSPECT")
	inspect_btn.custom_minimum_size = Vector2(92, 42)
	row_flow.add_child(inspect_btn)

	var unlock_cr_btn := Button.new()
	unlock_cr_btn.custom_minimum_size = Vector2(220, 42)
	row_flow.add_child(unlock_cr_btn)

	var deck_btn := Button.new()
	deck_btn.custom_minimum_size = Vector2(145, 42)
	row_flow.add_child(deck_btn)

	var spell_btns: Array[Button] = []
	var upg_btn := Button.new()
	upg_btn.custom_minimum_size = Vector2(205, 42)
	row_flow.add_child(upg_btn)

	var entry := {
		"panel": panel,
		"flow": row_flow,
		"info": info,
		"tags": tags_lbl,
		"inspect_btn": inspect_btn,
		"unlock_btn": unlock_cr_btn,
		"deck_btn": deck_btn,
		"spell_btns": spell_btns,
		"upg_btn": upg_btn
	}
	_creature_rows[cid_str] = entry
	return entry


func refresh_ui() -> void:
	gold_label.text = tr("UI_SHOP_TITLE") % SaveManager.gold
	_env_header.text = tr("UI_SHOP_ENV_HEADER")

	var active_env_ids: Dictionary = {}
	for env_id in GameData.environments.keys():
		var env_key: String = str(env_id)
		active_env_ids[env_key] = true
		var z: ZoneEffect = GameData.environments[env_id]
		var row_data: Dictionary = _ensure_env_row(env_key)
		var row: HBoxContainer = row_data["row"] as HBoxContainer
		var lbl: Label = row_data["label"] as Label
		var btn: Button = row_data["btn"] as Button

		var env_name: String = tr(z.name_key) if z.name_key != "" else z.id
		var cond_str: String = _format_env_condition(z)
		lbl.text = tr("UI_SHOP_ENV_ROW") % [env_name, cond_str]

		if SaveManager.equipped_env_id == z.id:
			btn.text = tr("UI_SHOP_EQUIPPED")
			btn.disabled = true
			_reconnect_pressed(btn, Callable())
		elif SaveManager.unlocked_env_ids.has(z.id):
			btn.text = tr("UI_SHOP_EQUIP_FREE")
			btn.disabled = false
			_reconnect_pressed(btn, _on_equip_env.bind(z.id))
		else:
			btn.text = tr("UI_SHOP_UNLOCK_ENV") % ENV_UNLOCK_COST
			btn.disabled = SaveManager.gold < ENV_UNLOCK_COST
			_reconnect_pressed(btn, _on_buy_env.bind(z.id))
		row.visible = true

	for existing_env_id in _env_rows.keys():
		if not active_env_ids.has(existing_env_id):
			((_env_rows[existing_env_id] as Dictionary)["row"] as Control).visible = false

	_cr_header.text = "\n" + (tr("UI_SHOP_CR_HEADER") % [SaveManager.get_active_deck_size(), SaveManager.MAX_DECK_SIZE])

	var active_creature_ids: Dictionary = {}
	for cid in GameData.creatures.keys():
		var cid_str: String = str(cid)
		active_creature_ids[cid_str] = true
		var def: CardDefinition = GameData.creatures[cid]
		var entry: Dictionary = SaveManager.ensure_creature_entry(cid_str)
		var is_unlocked: bool = bool(entry.get("unlocked", false))
		var equipped_id: String = str(entry.get("equipped_spell_id", def.default_spell_id))
		var unlocked_list: Array = entry.get("unlocked_spells", [def.default_spell_id])
		var sp_level: int = int(entry.get("spell_level", 1))

		var row_data: Dictionary = _ensure_creature_row(cid_str)
		var panel: PanelContainer = row_data["panel"] as PanelContainer
		var flow: HFlowContainer = row_data["flow"] as HFlowContainer
		var info: Label = row_data["info"] as Label
		var tags_lbl: Label = row_data["tags"] as Label
		var inspect_btn: Button = row_data["inspect_btn"] as Button
		var unlock_cr_btn: Button = row_data["unlock_btn"] as Button
		var deck_btn: Button = row_data["deck_btn"] as Button
		var spell_btns: Array[Button] = row_data["spell_btns"] as Array[Button]
		var upg_btn: Button = row_data["upg_btn"] as Button

		info.text = tr("UI_SHOP_CR_ROW") % [tr(def.name_key), def.mana_cost, def.attack, def.health]
		tags_lbl.text = tr("UI_SHOP_CR_TAGS") % _format_def_short_tags(def)
		inspect_btn.text = tr("UI_SHOP_INSPECT")
		_reconnect_pressed(inspect_btn, func() -> void:
			inspect_popup.show_creature(def, equipped_id, sp_level)
		)

		if not is_unlocked:
			unlock_cr_btn.visible = true
			unlock_cr_btn.text = tr("UI_SHOP_CREATURE_UNLOCK") % def.unlock_cost
			unlock_cr_btn.disabled = SaveManager.gold < def.unlock_cost
			_reconnect_pressed(unlock_cr_btn, _on_buy_creature.bind(cid_str))
			deck_btn.visible = false
			upg_btn.visible = false
			for sb in spell_btns:
				sb.visible = false
			panel.visible = true
			continue

		unlock_cr_btn.visible = false

		var copies: int = SaveManager.get_deck_copies(cid_str)
		deck_btn.visible = true
		deck_btn.text = tr("UI_SHOP_DECK_COPIES") % [copies, SaveManager.MAX_COPIES_PER_CREATURE]
		_reconnect_pressed(deck_btn, _on_cycle_deck_copies.bind(cid_str))

		var all_spell_ids: Array[String] = []
		if def.default_spell_id != "":
			all_spell_ids.append(def.default_spell_id)
		for alt_id in def.alt_spell_ids:
			if not all_spell_ids.has(alt_id):
				all_spell_ids.append(alt_id)

		while spell_btns.size() < all_spell_ids.size():
			var new_btn := Button.new()
			new_btn.custom_minimum_size = Vector2(185, 42)
			flow.add_child(new_btn)
			flow.move_child(new_btn, upg_btn.get_index())
			spell_btns.append(new_btn)

		for i in range(spell_btns.size()):
			var sp_btn: Button = spell_btns[i]
			if i >= all_spell_ids.size():
				sp_btn.visible = false
				continue
			var sid: String = all_spell_ids[i]
			var sp: SpellDefinition = GameData.get_spell(sid)
			var sp_name: String = tr(sp.name_key) if sp != null else sid
			sp_btn.visible = true
			if equipped_id == sid:
				sp_btn.text = tr("UI_SHOP_SPELL_ACTIVE") % sp_name
				sp_btn.disabled = true
				_reconnect_pressed(sp_btn, Callable())
			elif unlocked_list.has(sid):
				sp_btn.text = tr("UI_SHOP_SPELL_EQUIP") % sp_name
				sp_btn.disabled = false
				_reconnect_pressed(sp_btn, _on_equip_spell.bind(cid_str, sid))
			else:
				sp_btn.text = tr("UI_SHOP_SPELL_UNLOCK") % [sp_name, SPELL_UNLOCK_COST]
				sp_btn.disabled = SaveManager.gold < SPELL_UNLOCK_COST
				_reconnect_pressed(sp_btn, _on_buy_spell.bind(cid_str, sid))

		if sp_level < MAX_SPELL_LEVEL:
			var upg_cost: int = SPELL_UPGRADE_BASE_COST * sp_level
			upg_btn.visible = true
			upg_btn.text = tr("UI_SHOP_UPGRADE_SPELL") % [sp_level + 1, upg_cost]
			upg_btn.disabled = SaveManager.gold < upg_cost
			_reconnect_pressed(upg_btn, _on_upgrade_spell.bind(cid_str, upg_cost))
		else:
			upg_btn.visible = false

		panel.visible = true

	for existing_cid in _creature_rows.keys():
		if not active_creature_ids.has(existing_cid):
			((_creature_rows[existing_cid] as Dictionary)["panel"] as Control).visible = false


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
	var entry: Dictionary = SaveManager.ensure_creature_entry(creature_id)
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
	var entry: Dictionary = SaveManager.ensure_creature_entry(creature_id)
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
	var entry: Dictionary = SaveManager.ensure_creature_entry(creature_id)
	entry["equipped_spell_id"] = spell_id
	SaveManager.save_game()
	var def: CardDefinition = GameData.get_creature(creature_id)
	status_label.text = tr("UI_SHOP_MSG_SPELL_EQUIPPED") % (tr(def.name_key) if def != null else creature_id)
	refresh_ui()


func _on_upgrade_spell(creature_id: String, cost: int) -> void:
	if SaveManager.gold < cost:
		return
	var entry: Dictionary = SaveManager.ensure_creature_entry(creature_id)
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
