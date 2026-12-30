extends GutTest


func _load_json_dict(path: String) -> Dictionary:
	var text: String = FileAccess.get_file_as_string(path)
	var json := JSON.new()
	var err: Error = json.parse(text)
	assert_eq(err, OK, "JSON parse error in %s" % path)
	return json.data as Dictionary if err == OK and typeof(json.data) == TYPE_DICTIONARY else {}


func _load_csv_keys(path: String) -> Dictionary:
	var keys: Dictionary = {}
	var f := FileAccess.open(path, FileAccess.READ)
	assert_not_null(f, "Cannot open %s" % path)
	if f == null:
		return keys
	var first_row: bool = true
	while not f.eof_reached():
		var row: PackedStringArray = f.get_csv_line(",")
		if first_row:
			first_row = false
			continue
		if row.size() > 0 and row[0].strip_edges() != "":
			keys[row[0].strip_edges()] = true
	return keys


func _make_def(id: String, cost: int, atk: int, hp: int, tags: Array[String] = []) -> CardDefinition:
	var d := CardDefinition.new()
	d.id = id
	d.name_key = id
	d.mana_cost = cost
	d.attack = atk
	d.health = hp
	d.tags = tags.duplicate()
	return d


func _make_spell(id: String, cost: int, pwr: int, target: SpellDefinition.TargetType, effect: SpellDefinition.EffectType) -> SpellDefinition:
	var sp := SpellDefinition.new()
	sp.id = id
	sp.name_key = id
	sp.mana_cost = cost
	sp.cooldown_turns = 2
	sp.base_power = pwr
	sp.escalation_multiplier = 1.0
	sp.max_escalation_turns = 3
	sp.target_type = target
	sp.effect_type = effect
	return sp


func _make_sys(seed_val: int = 12345) -> ActionSystem:
	var cfg := BattleConfig.new()
	var st := BattleState.new()
	var empty_deck: Array[CardDefinition] = []
	st.setup(cfg, empty_deck, empty_deck, 30, seed_val)
	return ActionSystem.new(st)


func test_json_tags_and_localization_integrity() -> void:
	var loc_keys: Dictionary = _load_csv_keys("res://translations/localization.csv")
	var strip_rx := RegEx.create_from_string("^(.+)_\\d+$")

	var csv_file := FileAccess.open("res://translations/localization.csv", FileAccess.READ)
	assert_not_null(csv_file, "Cannot open localization.csv")
	if csv_file != null:
		var line_idx: int = 0
		while not csv_file.eof_reached():
			var row: PackedStringArray = csv_file.get_csv_line(",")
			line_idx += 1
			if row.size() == 0 or (row.size() == 1 and row[0].strip_edges() == ""):
				continue
			assert_eq(row.size(), 5, "localization.csv line %d must have 5 columns (keys,?plural,ru,en,fr), got %d" % [line_idx, row.size()])

	var creatures_data: Dictionary = _load_json_dict("res://data/creatures.json")
	for item_v: Variant in creatures_data.get("creatures", []):
		var c: Dictionary = item_v as Dictionary
		assert_false(c.has("unlock_cost"), "creatures.json must not contain unlock_cost (%s)" % str(c.get("id", "")))
		assert_false(c.has("alt_spell_ids"), "creatures.json must not contain alt_spell_ids (%s)" % str(c.get("id", "")))
		var nk: String = str(c.get("name_key", ""))
		assert_true(loc_keys.has(nk), "Missing creature loc key: %s" % nk)
		for tag_v: Variant in c.get("tags", []):
			var t: String = str(tag_v)
			var m: RegExMatch = strip_rx.search(t) if strip_rx != null else null
			var base_t: String = m.get_string(1) if m != null else t
			assert_true(
				TraitRegistry.TRAITS.has(t) or TraitRegistry.TRAITS.has(base_t),
				"Unregistered tag '%s' on %s" % [t, str(c.get("id", ""))]
			)

	for trait_id_v: Variant in TraitRegistry.TRAITS.keys():
		var tinfo: Dictionary = TraitRegistry.TRAITS[trait_id_v] as Dictionary
		for field_name: String in ["name_key", "desc_key", "badge_key"]:
			if tinfo.has(field_name) and str(tinfo[field_name]) != "":
				var lk: String = str(tinfo[field_name])
				assert_true(loc_keys.has(lk), "Missing TraitRegistry key %s (%s)" % [lk, str(trait_id_v)])

	for spec: Array in [
		["res://data/spells.json", "spells", ["name_key", "desc_key"]],
		["res://data/environments.json", "environments", ["name_key"]],
		["res://data/bosses.json", "bosses", ["name_key", "desc_key"]]
	]:
		var data: Dictionary = _load_json_dict(str(spec[0]))
		var list_key: String = str(spec[1])
		var fields: Array = spec[2]
		for row_v: Variant in data.get(list_key, []):
			var row: Dictionary = row_v as Dictionary
			if list_key == "bosses":
				assert_false(row.has("reward_gold"), "bosses.json must not contain reward_gold (%s)" % str(row.get("id", "")))
			for f_v: Variant in fields:
				var f_name: String = str(f_v)
				if row.has(f_name) and str(row[f_name]) != "":
					var key: String = str(row[f_name])
					assert_true(loc_keys.has(key), "Missing %s loc key: %s" % [list_key, key])

	var chars_data: Dictionary = _load_json_dict("res://data/characters.json")
	assert_gt(chars_data.get("characters", []).size(), 0, "data/characters.json must not be empty")
	for ch_v: Variant in chars_data.get("characters", []):
		var ch: Dictionary = ch_v as Dictionary
		for kfield: String in ["name_key", "title_key", "role_key"]:
			if ch.has(kfield) and str(ch[kfield]) != "":
				assert_true(loc_keys.has(str(ch[kfield])), "Missing character loc key: %s" % str(ch[kfield]))

	var required_keys: Array[String] = [
		"CARD_ABYSSAL_CURSE", "CARD_ABYSSAL_CURSE_DESC",
		"CARD_SOUL_AGONY", "CARD_SOUL_AGONY_DESC",
		"LOG_STEALTH_BROKEN", "LOG_ABILITY_TRIGGERED",
		"LOG_CARD_CORRUPTED", "LOG_CARD_INFUSED",
		"LOG_CURSE_ADDED", "LOG_TRAP_TRIGGERED", "LOG_MANA_LOCKED",
		"UI_STATUS_DORMANT", "UI_STATUS_STEALTH", "UI_ALTAR_CHARGE"
	]
	for req: String in required_keys:
		assert_true(loc_keys.has(req), "Missing required loc key: %s" % req)

func test_boss_narrative_and_scene_assets() -> void:
	var bosses_data: Dictionary = _load_json_dict("res://data/bosses.json")
	for b_v: Variant in bosses_data.get("bosses", []):
		var b: Dictionary = b_v as Dictionary
		var events: Dictionary = b.get("events", {}) as Dictionary
		for ev_k: Variant in events.keys():
			var ev_path: String = str(events[ev_k])
			assert_true(FileAccess.file_exists(ev_path), "Missing .dtl: %s" % ev_path)
		var post_dtl: String = str(b.get("post_victory_dtl", ""))
		if post_dtl != "":
			assert_true(FileAccess.file_exists(post_dtl), "Missing post_victory_dtl: %s" % post_dtl)
		var cfg_path: String = str(b.get("scene_config_path", ""))
		if cfg_path != "":
			assert_true(ResourceLoader.exists(cfg_path), "Missing scene_config_path: %s" % cfg_path)

	var dch_text: String = FileAccess.get_file_as_string("res://vn/boss.dch")
	assert_true(dch_text.contains("\"default_portrait\": \"Default\""), "boss.dch default_portrait must be Default")
	assert_false(dch_text.contains("Aggresive"), "boss.dch still contains typo Aggresive")
	assert_false(FileAccess.file_exists("res://vn/Босс.dch"), "Legacy vn/Босс.dch should be removed")

	var scene_cfg: BossSceneConfig = load("res://data/boss_scenes/chicken_lord_scene.tres") as BossSceneConfig
	assert_not_null(scene_cfg, "chicken_lord_scene.tres must load as BossSceneConfig")
	if scene_cfg != null:
		assert_gt(scene_cfg.emotion_textures.size(), 0, "emotion_textures must not be empty")
		assert_true(scene_cfg.emotion_textures.has("PANIC"), "chicken_lord_scene.tres emotion_textures must contain PANIC")

func test_state_setup_reset_and_seed_determinism() -> void:
	var cfg := BattleConfig.new()
	var deck: Array[CardDefinition] = []
	for i in range(12):
		deck.append(_make_def("T_%d" % i, 1, 1, 1))

	var s1 := BattleState.new()
	s1.player_locked_mana = 3
	s1.enemy_locked_mana = 2
	s1.cards_played_this_turn = 4
	s1.spells_cast_this_turn = 2
	s1.setup(cfg, deck, deck, 30, 777)

	assert_eq(s1.player_locked_mana, 0)
	assert_eq(s1.enemy_locked_mana, 0)
	assert_eq(s1.cards_played_this_turn, 0)
	assert_eq(s1.spells_cast_this_turn, 0)

	var s2 := BattleState.new()
	s2.setup(cfg, deck, deck, 30, 777)
	var ids1: Array[String] = []
	var ids2: Array[String] = []
	for i in range(deck.size()):
		ids1.append(s1.player_deck[i].id)
		ids2.append(s2.player_deck[i].id)
	assert_eq(ids1, ids2, "Same seed must produce identical shuffled order")


func test_reborn_overheal_and_spell_lifesteal_regressions() -> void:
	var sys: ActionSystem = _make_sys()

	var rb_def: CardDefinition = _make_def("RB", 2, 3, 2, ["reborn"])
	var rb := CardInstance.create_creature(sys.state.allocate_id(), rb_def, true, null)
	rb.current_attack = 9
	rb.current_health = 0
	rb.reset_for_rebirth()
	assert_eq(rb.current_attack, 3)
	assert_eq(rb.current_health, 1)
	assert_false(rb.has_reborn)
	assert_true(rb.reborn_used)
	assert_false(TraitRegistry.collect_unit_tags(rb).has("reborn"))

	var oh_def: CardDefinition = _make_def("OH", 2, 2, 3, ["overheal"])
	var oh := CardInstance.create_creature(sys.state.allocate_id(), oh_def, true, null)
	sys._heal_unit(oh, 4, true)
	assert_eq(oh.current_attack, 3)
	assert_eq(oh.max_health, 4)
	assert_eq(oh.current_health, 4)

	var ls_def: CardDefinition = _make_def("LS", 2, 2, 2, ["lifesteal"])
	var ls_u := CardInstance.create_creature(sys.state.allocate_id(), ls_def, true, null)
	assert_false(ls_u.has_spell_lifesteal())

	var dmg_sp: SpellDefinition = _make_spell("SP_DMG", 1, 2, SpellDefinition.TargetType.ENEMY_UNIT, SpellDefinition.EffectType.DAMAGE)
	var sls_def: CardDefinition = _make_def("SLS", 2, 2, 5, ["spell_lifesteal"])
	var sls_u := CardInstance.create_creature(sys.state.allocate_id(), sls_def, true, dmg_sp)
	sls_u.current_health = 2
	sls_u.turns_on_board = 1
	sys.state.player_board[0] = sls_u
	sys.state.player_hp = 20
	sys.state.player_mana = 3
	assert_true(sys.cast_unit_spell(true, 0, -1))
	assert_eq(sys.state.player_hp, 20)
	assert_eq(sls_u.current_health, 4)
	assert_eq(sys.state.enemy_hp, 28)


func test_invest_mana_carry_and_trap_stop_and_guards() -> void:
	var sys: ActionSystem = _make_sys()
	sys.state.player_turns_taken = 2
	sys.state.player_max_mana = 2
	sys.state.player_mana = 2
	sys.state.player_hand.append(CardInstance.create_creature(sys.state.allocate_id(), _make_def("INV0", 2, 1, 1, ["future_mana"]), true, null))
	assert_true(sys.play_creature(true, 0, 0))
	sys.end_turn(true)
	sys.start_turn(true)
	assert_eq(sys.state.player_mana, 3, "Zero leftover mana must not grant bonus mana")

	sys.state.player_max_mana = 2
	sys.state.player_mana = 2
	sys.state.player_board[0] = null
	sys.state.player_hand.append(CardInstance.create_creature(sys.state.allocate_id(), _make_def("INV1", 1, 1, 1, ["future_mana"]), true, null))
	assert_true(sys.play_creature(true, 0, 0))
	sys.end_turn(true)
	sys.start_turn(true)
	assert_eq(sys.state.player_mana, 4, "One leftover mana must carry over +1")

	assert_false(sys.play_creature(false, 0, 0))
	assert_false(sys.cast_unit_spell(false, 0, -1))
	assert_false(sys.attack(false, 0, -1))
	assert_false(sys.activate_prepared_environment(false))

	sys.state.player_deck.clear()
	sys.state.player_discard.clear()
	sys.state.player_hp = 10
	for _i in range(5):
		sys.state.player_deck.append(ActionSystem.create_soul_agony_trap_def(10))
	sys.draw_card(true)
	assert_true(sys.state.game_over)
	assert_false(sys.state.player_won)
	assert_eq(sys.state.player_deck.size(), 4, "Trap loop must halt immediately after lethal damage")


func test_enemy_ai_elusive_rush_and_save_legacy_migration() -> void:
	var sys: ActionSystem = _make_sys()
	sys.state.is_player_turn = false
	var elusive_p := CardInstance.create_creature(sys.state.allocate_id(), _make_def("EL", 2, 2, 2, ["elusive"]), true, null)
	sys.state.player_board[0] = elusive_p
	var stun_sp: SpellDefinition = _make_spell("SP_STUN", 1, 0, SpellDefinition.TargetType.ENEMY_UNIT, SpellDefinition.EffectType.STUN_CONTROL)
	var caster := CardInstance.create_creature(sys.state.allocate_id(), _make_def("CS", 2, 1, 2), false, stun_sp)
	sys.state.enemy_board[0] = caster
	assert_eq(EnemyAI._pick_spell_target(sys, caster, stun_sp), -999)

	sys.state.player_board[0] = null
	var rush_e := CardInstance.create_creature(sys.state.allocate_id(), _make_def("RU", 2, 3, 2, ["rush"]), false, null)
	rush_e.turns_on_board = 0
	assert_eq(EnemyAI._pick_attack_target(sys, rush_e), -999)

	assert_eq(SaveManager._normalize_creature_id("Бес"), "CARD_01")
	assert_eq(SaveManager._normalize_creature_id("IMP"), "CARD_01")
	assert_eq(SaveManager._normalize_env_id("ENV_WINGS_HEAT"), "ENV_WING_HEAT")
	assert_eq(SaveManager._normalize_env_id("Арена Гнева"), "ENV_WRATH_ARENA")
