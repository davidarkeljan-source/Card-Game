class_name ShopScreen
extends Control

const SPELL_UNLOCK_COST: int = 40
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
	cr_header.text = "\n" + tr("UI_SHOP_CR_HEADER")
	cr_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list_vbox.add_child(cr_header)

	for cid in GameData.creatures.keys():
		var def: CardDefinition = GameData.creatures[cid]
		var entry: Dictionary = SaveManager.owned_creatures.get(cid, {})
		var equipped_id: String = str(entry.get("equipped_spell_id", def.default_spell_id))
		var unlocked_list: Array = entry.get("unlocked_spells", [def.default_spell_id])
		var sp_level: int = int(entry.get("spell_level", 1))

		var panel := PanelContainer.new()
		panel.mouse_filter = Control.MOUSE_FILTER_PASS
		list_vbox.add_child(panel)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 10)
		hbox.mouse_filter = Control.MOUSE_FILTER_PASS
		panel.add_child(hbox)

		var info := Label.new()
		info.text = tr("UI_SHOP_CR_ROW") % [tr(def.name_key), def.mana_cost, def.attack, def.health]
		info.custom_minimum_size = Vector2(220, 0)
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(info)

		var inspect_btn := Button.new()
		inspect_btn.text = tr("UI_SHOP_INSPECT")
		inspect_btn.custom_minimum_size = Vector2(100, 42)
		inspect_btn.pressed.connect(func() -> void:
			inspect_popup.show_creature(def, equipped_id, sp_level)
		)
		hbox.add_child(inspect_btn)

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
			sp_btn.custom_minimum_size = Vector2(220, 42)
			if equipped_id == sid:
				sp_btn.text = tr("UI_SHOP_SPELL_ACTIVE") % sp_name
				sp_btn.disabled = true
			elif unlocked_list.has(sid):
				sp_btn.text = tr("UI_SHOP_SPELL_EQUIP") % sp_name
				sp_btn.pressed.connect(_on_equip_spell.bind(cid, sid))
			else:
				sp_btn.text = tr("UI_SHOP_SPELL_UNLOCK") % [sp_name, SPELL_UNLOCK_COST]
				sp_btn.disabled = SaveManager.gold < SPELL_UNLOCK_COST
				sp_btn.pressed.connect(_on_buy_spell.bind(cid, sid))
			hbox.add_child(sp_btn)


func _format_env_condition(z: ZoneEffect) -> String:
	match z.condition_type:
		ZoneEffect.ConditionType.ENEMY_KILLS:
			return tr_n("PLURAL_KILLS", "PLURAL_KILLS", z.target_count) % z.target_count
		ZoneEffect.ConditionType.TURNS_PASSED:
			return tr_n("PLURAL_TURNS", "PLURAL_TURNS", z.target_count) % z.target_count
		_:
			return tr_n("PLURAL_DAMAGE", "PLURAL_DAMAGE", z.target_count) % z.target_count


func _on_buy_env(env_id: String) -> void:
	if SaveManager.gold < ENV_UNLOCK_COST:
		return
	SaveManager.gold -= ENV_UNLOCK_COST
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
	var entry: Dictionary = SaveManager.owned_creatures[creature_id]
	var unlocked_list: Array = entry["unlocked_spells"]
	if not unlocked_list.has(spell_id):
		unlocked_list.append(spell_id)
	entry["equipped_spell_id"] = spell_id
	SaveManager.save_game()
	var def: CardDefinition = GameData.get_creature(creature_id)
	status_label.text = tr("UI_SHOP_MSG_SPELL_BOUGHT") % (tr(def.name_key) if def != null else creature_id)
	refresh_ui()


func _on_equip_spell(creature_id: String, spell_id: String) -> void:
	var entry: Dictionary = SaveManager.owned_creatures[creature_id]
	entry["equipped_spell_id"] = spell_id
	SaveManager.save_game()
	var def: CardDefinition = GameData.get_creature(creature_id)
	status_label.text = tr("UI_SHOP_MSG_SPELL_EQUIPPED") % (tr(def.name_key) if def != null else creature_id)
	refresh_ui()
