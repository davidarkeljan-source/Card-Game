class_name CollectionScreen
extends Control

enum Tab { CARDS, SPELLS, CHARACTERS }

const PAGE_SIZE: int = 8
const SEARCH_DEBOUNCE_SEC: float = 0.15
const RIGHT_PANEL_WIDTH: float = 340.0

const SCHOOL_FILTERS: Array[int] = [
	CollectionFilter.ALL_FILTER,
	CardDefinition.School.NONE,
	CardDefinition.School.DESTRUCTION,
	CardDefinition.School.WRATH,
	CardDefinition.School.LUST,
	CardDefinition.School.GREED,
	CardDefinition.School.GLUTTONY
]

const EFFECT_FILTERS: Array[int] = [
	CollectionFilter.ALL_FILTER,
	SpellDefinition.EffectType.DAMAGE,
	SpellDefinition.EffectType.HEAL_LIFESTEAL,
	SpellDefinition.EffectType.DRAW_CARDS,
	SpellDefinition.EffectType.STUN_CONTROL,
	SpellDefinition.EffectType.BUFF_STATS
]

const MANA_FILTERS: Array[int] = [
	CollectionFilter.ALL_FILTER,
	0, 1, 2, 3, 4, 5, 6, 7
]

const CHAR_MODES: Array[String] = ["all", "met", "bosses"]

var current_tab: Tab = Tab.CARDS
var selected_school: int = CollectionFilter.ALL_FILTER
var selected_effect_type: int = CollectionFilter.ALL_FILTER
var selected_mana_bucket: int = CollectionFilter.ALL_FILTER
var selected_char_mode: String = "all"
var search_query: String = ""
var current_page: int = 1
var total_pages: int = 1

var _filtered_creatures: Array[CardDefinition] = []
var _filtered_spells: Array[SpellDefinition] = []
var _filtered_characters: Array[CharacterDefinition] = []
var _school_buttons: Dictionary = {}
var _mana_buttons: Dictionary = {}

var tab_cards_btn: Button
var tab_spells_btn: Button
var tab_chars_btn: Button
var school_filter_bar: HBoxContainer
var grid_container: GridContainer
var empty_label: Label
var prev_btn: Button
var page_label: Label
var next_btn: Button
var mana_filter_bar: HBoxContainer
var mana_title_label: Label
var search_edit: LineEdit
var search_debounce_timer: Timer
var back_btn: Button
var right_panel_vbox: VBoxContainer
var inspect_overlay: Control = null


func _ready() -> void:
	GameData.ensure_loaded()
	TranslationServer.set_locale(SaveManager.locale)
	_build_ui()
	refresh_ui()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo and key_ev.keycode == KEY_ESCAPE:
			if inspect_overlay != null and inspect_overlay.visible:
				inspect_overlay.visible = false
			else:
				_on_back_pressed()
			get_viewport().set_input_as_handled()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.10, 0.11, 0.14, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var margin := _make_margin(20, 16)
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(margin)

	var root_vbox := _make_vbox(12)
	margin.add_child(root_vbox)

	# 1. Верхняя панель: вкладки со счётчиками и фильтры школ
	var top_vbox := _make_vbox(8)
	root_vbox.add_child(top_vbox)

	var tab_bar := _make_hbox(10)
	top_vbox.add_child(tab_bar)

	tab_cards_btn = _make_toggle_btn(Vector2(180, 42), _on_tab_selected.bind(Tab.CARDS))
	tab_spells_btn = _make_toggle_btn(Vector2(190, 42), _on_tab_selected.bind(Tab.SPELLS))
	tab_chars_btn = _make_toggle_btn(Vector2(190, 42), _on_tab_selected.bind(Tab.CHARACTERS))
	tab_bar.add_child(tab_cards_btn)
	tab_bar.add_child(tab_spells_btn)
	tab_bar.add_child(tab_chars_btn)

	school_filter_bar = _make_hbox(8)
	top_vbox.add_child(school_filter_bar)
	for school_id: int in SCHOOL_FILTERS:
		var sbtn: Button = _make_toggle_btn(Vector2(112, 34), _on_school_selected.bind(school_id))
		school_filter_bar.add_child(sbtn)
		_school_buttons[school_id] = sbtn

	# 2 + 3. Центральная область (сетка 4x2 + пагинация) и правая контекстная панель
	var mid_hbox := _make_hbox(16)
	mid_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(mid_hbox)

	var center_vbox := _make_vbox(10)
	center_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_hbox.add_child(center_vbox)

	var grid_host := _make_vbox(0)
	grid_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_vbox.add_child(grid_host)

	grid_container = GridContainer.new()
	grid_container.columns = 4
	grid_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_container.add_theme_constant_override("h_separation", 12)
	grid_container.add_theme_constant_override("v_separation", 12)
	grid_container.mouse_filter = Control.MOUSE_FILTER_PASS
	grid_host.add_child(grid_container)

	empty_label = _make_label("", 18, true)
	empty_label.visible = false
	empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	empty_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	empty_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_host.add_child(empty_label)

	var pager_bar := _make_hbox(18)
	pager_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	center_vbox.add_child(pager_bar)

	prev_btn = Button.new()
	prev_btn.custom_minimum_size = Vector2(160, 40)
	prev_btn.pressed.connect(_on_prev_page)
	pager_bar.add_child(prev_btn)

	page_label = _make_label("", 16, false)
	page_label.custom_minimum_size = Vector2(170, 0)
	page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pager_bar.add_child(page_label)

	next_btn = Button.new()
	next_btn.custom_minimum_size = Vector2(160, 40)
	next_btn.pressed.connect(_on_next_page)
	pager_bar.add_child(next_btn)

	var right_panel := PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(RIGHT_PANEL_WIDTH, 0)
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	mid_hbox.add_child(right_panel)

	var right_margin := _make_margin(14, 12)
	right_panel.add_child(right_margin)
	right_panel_vbox = _make_vbox(10)
	right_margin.add_child(right_panel_vbox)

	# 4. Нижняя панель: корзины маны (Все, 0-6, 7+), поиск (debounce 0.15с), «Назад»
	var bottom_bar := _make_hbox(12)
	root_vbox.add_child(bottom_bar)

	mana_filter_bar = _make_hbox(6)
	bottom_bar.add_child(mana_filter_bar)
	mana_title_label = _make_label("", 15, false)
	mana_filter_bar.add_child(mana_title_label)
	for bucket: int in MANA_FILTERS:
		var m_width: float = 54.0 if bucket == CollectionFilter.ALL_FILTER else 42.0
		var mbtn: Button = _make_toggle_btn(Vector2(m_width, 38), _on_mana_selected.bind(bucket))
		mana_filter_bar.add_child(mbtn)
		_mana_buttons[bucket] = mbtn

	search_edit = LineEdit.new()
	search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search_edit.custom_minimum_size = Vector2(220, 38)
	search_edit.clear_button_enabled = true
	search_edit.text_changed.connect(_on_search_text_changed)
	bottom_bar.add_child(search_edit)

	search_debounce_timer = Timer.new()
	search_debounce_timer.one_shot = true
	search_debounce_timer.wait_time = SEARCH_DEBOUNCE_SEC
	search_debounce_timer.timeout.connect(_on_search_debounce_timeout)
	add_child(search_debounce_timer)

	back_btn = Button.new()
	back_btn.custom_minimum_size = Vector2(150, 40)
	back_btn.pressed.connect(_on_back_pressed)
	bottom_bar.add_child(back_btn)


func _make_margin(lr: int, tb: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", lr)
	m.add_theme_constant_override("margin_right", lr)
	m.add_theme_constant_override("margin_top", tb)
	m.add_theme_constant_override("margin_bottom", tb)
	m.mouse_filter = Control.MOUSE_FILTER_PASS
	return m


func _make_vbox(sep: int) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	return v


func _make_hbox(sep: int) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	return h


func _make_label(text: String, font_size: int, wrap: bool) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	if wrap:
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl


func _make_toggle_btn(min_size: Vector2, callback: Callable) -> Button:
	var btn := Button.new()
	btn.toggle_mode = true
	btn.custom_minimum_size = min_size
	btn.pressed.connect(callback)
	return btn


func _reset_page_and_refresh() -> void:
	current_page = 1
	refresh_ui()


func _on_tab_selected(tab: Tab) -> void:
	current_tab = tab
	_reset_page_and_refresh()


func _on_school_selected(school_id: int) -> void:
	selected_school = school_id
	_reset_page_and_refresh()


func _on_effect_selected(effect_id: int) -> void:
	selected_effect_type = effect_id
	_reset_page_and_refresh()


func _on_mana_selected(bucket: int) -> void:
	selected_mana_bucket = bucket
	_reset_page_and_refresh()


func _on_char_mode_selected(mode: String) -> void:
	selected_char_mode = mode
	_reset_page_and_refresh()


func _on_search_text_changed(_new_text: String) -> void:
	search_debounce_timer.start()


func _on_search_debounce_timeout() -> void:
	if not is_inside_tree():
		return
	search_query = search_edit.text
	_reset_page_and_refresh()


func _on_prev_page() -> void:
	if current_page > 1:
		current_page -= 1
		refresh_ui()


func _on_next_page() -> void:
	if current_page < total_pages:
		current_page += 1
		refresh_ui()


func _on_equip_env(env_id: String) -> void:
	SaveManager.equipped_env_id = env_id
	SaveManager.save_game()
	_rebuild_right_panel_cards()


func _on_back_pressed() -> void:
	GameDirector.go_to_hub()


func refresh_ui() -> void:
	var all_creatures: Array[CardDefinition] = _collect_creatures()
	var all_spells: Array[SpellDefinition] = _collect_spells()
	var all_chars: Array[CharacterDefinition] = _collect_characters()
	var visible_chars: Array[CharacterDefinition] = CollectionFilter.filter_characters(all_chars, "all", "")

	tab_cards_btn.text = tr("UI_COL_TAB_CARDS") % all_creatures.size()
	tab_spells_btn.text = tr("UI_COL_TAB_SPELLS") % all_spells.size()
	tab_chars_btn.text = tr("UI_COL_TAB_CHARACTERS") % visible_chars.size()
	tab_cards_btn.set_pressed_no_signal(current_tab == Tab.CARDS)
	tab_spells_btn.set_pressed_no_signal(current_tab == Tab.SPELLS)
	tab_chars_btn.set_pressed_no_signal(current_tab == Tab.CHARACTERS)

	var show_card_spell_filters: bool = current_tab != Tab.CHARACTERS
	school_filter_bar.visible = show_card_spell_filters
	mana_filter_bar.visible = show_card_spell_filters

	for school_id: int in SCHOOL_FILTERS:
		var sbtn: Button = _school_buttons[school_id] as Button
		sbtn.text = tr("UI_COL_FILTER_ALL") if school_id == CollectionFilter.ALL_FILTER else tr(SchoolMeta.get_name_key(school_id as CardDefinition.School))
		sbtn.set_pressed_no_signal(selected_school == school_id)

	mana_title_label.text = tr("UI_COL_MANA_LABEL")
	for bucket: int in MANA_FILTERS:
		var mbtn: Button = _mana_buttons[bucket] as Button
		if bucket == CollectionFilter.ALL_FILTER:
			mbtn.text = tr("UI_COL_FILTER_ALL")
		elif bucket >= CollectionFilter.MANA_MAX_BUCKET:
			mbtn.text = tr("UI_COL_MANA_7_PLUS")
		else:
			mbtn.text = str(bucket)
		mbtn.set_pressed_no_signal(selected_mana_bucket == bucket)

	search_edit.placeholder_text = tr("UI_COL_SEARCH_PLACEHOLDER")
	prev_btn.text = tr("UI_COL_PREV")
	next_btn.text = tr("UI_COL_NEXT")
	back_btn.text = tr("UI_COLLECTION_BACK")
	empty_label.text = tr("UI_COL_EMPTY")

	var page_data: Dictionary = {}
	match current_tab:
		Tab.CARDS:
			_filtered_creatures = CollectionFilter.filter_creatures(all_creatures, selected_school, selected_mana_bucket, search_query)
			page_data = CollectionFilter.paginate(_filtered_creatures, current_page, PAGE_SIZE)
			_rebuild_right_panel_cards(all_creatures)
		Tab.SPELLS:
			_filtered_spells = CollectionFilter.filter_spells(all_spells, selected_school, selected_effect_type, selected_mana_bucket, search_query)
			page_data = CollectionFilter.paginate(_filtered_spells, current_page, PAGE_SIZE)
			_rebuild_right_panel_spells()
		Tab.CHARACTERS:
			_filtered_characters = CollectionFilter.filter_characters(
				all_chars,
				selected_char_mode,
				search_query,
				SaveManager.story_flags,
				SaveManager.story_choices,
				SaveManager.defeated_bosses,
				SaveManager.unlocked_lore_ids
			)
			page_data = CollectionFilter.paginate(_filtered_characters, current_page, PAGE_SIZE)
			_rebuild_right_panel_characters(visible_chars)

	current_page = int(page_data.get("page", 1))
	total_pages = int(page_data.get("total_pages", 1))
	page_label.text = tr("UI_COL_PAGE") % [current_page, total_pages]
	prev_btn.disabled = current_page <= 1
	next_btn.disabled = current_page >= total_pages
	_populate_grid(page_data.get("items", []) as Array)


func _populate_grid(page_items: Array) -> void:
	for child: Node in grid_container.get_children():
		child.queue_free()

	var is_empty: bool = page_items.is_empty()
	grid_container.visible = not is_empty
	empty_label.visible = is_empty
	if is_empty:
		return

	for item: Variant in page_items:
		match current_tab:
			Tab.CARDS:
				grid_container.add_child(_build_stub_tile_card(item as CardDefinition))
			Tab.SPELLS:
				grid_container.add_child(_build_stub_tile_spell(item as SpellDefinition))
			Tab.CHARACTERS:
				grid_container.add_child(_build_stub_tile_character(item as CharacterDefinition))

	for _i: int in range(PAGE_SIZE - page_items.size()):
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid_container.add_child(spacer)


func _build_stub_tile_base(lines: Array[String]) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_PASS

	var margin := _make_margin(10, 10)
	panel.add_child(margin)
	var vbox := _make_vbox(6)
	margin.add_child(vbox)
	for i: int in range(lines.size()):
		vbox.add_child(_make_label(lines[i], 18 if i == 0 else 15, true))
	return panel


func _build_stub_tile_card(def: CardDefinition) -> PanelContainer:
	var lines: Array[String] = [
		tr(def.name_key),
		tr(SchoolMeta.get_name_key(def.school)),
		"%s | %s" % [tr("UI_COL_TILE_MANA") % def.mana_cost, tr("UI_COL_TILE_STATS") % [def.attack, def.health]]
	]
	return _build_stub_tile_base(lines)


func _build_stub_tile_spell(sp: SpellDefinition) -> PanelContainer:
	var carriers: int = GameData.get_creatures_by_spell(sp.id).size()
	var lines: Array[String] = [
		tr(sp.name_key),
		"%s | %s" % [tr(SchoolMeta.get_name_key(sp.school)), tr(_get_effect_type_key(int(sp.effect_type)))],
		"%s | %s" % [tr("UI_COL_TILE_MANA") % sp.mana_cost, tr("UI_COL_TILE_COOLDOWN") % sp.cooldown_turns],
		tr("UI_COL_TILE_CARRIERS") % carriers
	]
	return _build_stub_tile_base(lines)


func _build_stub_tile_character(ch: CharacterDefinition) -> PanelContainer:
	var lines: Array[String] = [tr(ch.name_key)]
	if ch.title_key != "":
		lines.append(tr(ch.title_key))
	if ch.role == "boss":
		lines.append(tr("UI_COL_ROLE_BOSS"))
	if SaveManager.unread_lore_char_ids.has(ch.id):
		lines.append(tr("UI_COL_TILE_UNREAD"))
	return _build_stub_tile_base(lines)


func _clear_right_panel() -> void:
	for child: Node in right_panel_vbox.get_children():
		child.queue_free()


func _rebuild_right_panel_cards(all_creatures: Array[CardDefinition] = []) -> void:
	_clear_right_panel()
	right_panel_vbox.add_child(_make_label(tr("UI_COL_DECK_TITLE"), 18, true))

	var creatures_src: Array[CardDefinition] = _collect_creatures() if all_creatures.is_empty() else all_creatures
	var deck_size: int = SaveManager.get_active_deck_size()
	var progress_lbl: Label = _make_label(
		tr("UI_COL_DECK_PROGRESS") % [deck_size, SaveManager.MAX_DECK_SIZE, SaveManager.MIN_DECK_SIZE],
		15,
		true
	)
	var is_valid: bool = deck_size >= SaveManager.MIN_DECK_SIZE and deck_size <= SaveManager.MAX_DECK_SIZE
	progress_lbl.modulate = Color(0.55, 0.90, 0.65, 1.0) if is_valid else Color(1.0, 0.55, 0.45, 1.0)
	right_panel_vbox.add_child(progress_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	right_panel_vbox.add_child(scroll)

	var list_vbox := _make_vbox(4)
	list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list_vbox)

	var any_entry: bool = false
	for def: CardDefinition in creatures_src:
		var copies: int = SaveManager.get_deck_copies(def.id)
		if copies > 0:
			any_entry = true
			list_vbox.add_child(_make_label(tr("UI_COL_DECK_ENTRY") % [tr(def.name_key), copies], 15, true))
	if not any_entry:
		list_vbox.add_child(_make_label(tr("UI_COL_DECK_EMPTY"), 15, true))

	right_panel_vbox.add_child(_make_label(tr("UI_COL_ALTAR_TITLE"), 16, true))
	for raw_eid: String in SaveManager.unlocked_env_ids:
		var env_obj: ZoneEffect = GameData.get_environment(raw_eid)
		var env_name: String = tr(env_obj.name_key) if env_obj != null else raw_eid
		var is_eq: bool = SaveManager.equipped_env_id == raw_eid
		var ebtn := Button.new()
		ebtn.text = (tr("UI_COLLECTION_ENV_EQUIPPED") % env_name) if is_eq else env_name
		ebtn.disabled = is_eq
		ebtn.pressed.connect(_on_equip_env.bind(raw_eid))
		right_panel_vbox.add_child(ebtn)


func _rebuild_right_panel_spells() -> void:
	_clear_right_panel()
	right_panel_vbox.add_child(_make_label(tr("UI_COL_SPELLS_PANEL_TITLE"), 18, true))
	for eff_id: int in EFFECT_FILTERS:
		var btn: Button = _make_toggle_btn(Vector2(0, 36), _on_effect_selected.bind(eff_id))
		btn.text = tr(_get_effect_type_key(eff_id))
		btn.set_pressed_no_signal(selected_effect_type == eff_id)
		right_panel_vbox.add_child(btn)
	right_panel_vbox.add_child(_make_label(tr("UI_COL_SPELLS_COUNT") % _filtered_spells.size(), 15, true))


func _rebuild_right_panel_characters(visible_chars: Array[CharacterDefinition]) -> void:
	_clear_right_panel()
	right_panel_vbox.add_child(_make_label(tr("UI_COL_CHARS_PANEL_TITLE"), 18, true))
	for mode: String in CHAR_MODES:
		var btn: Button = _make_toggle_btn(Vector2(0, 36), _on_char_mode_selected.bind(mode))
		btn.text = tr(_get_char_mode_key(mode))
		btn.set_pressed_no_signal(selected_char_mode == mode)
		right_panel_vbox.add_child(btn)

	var unlocked_total: int = 0
	var all_total: int = 0
	for ch: CharacterDefinition in visible_chars:
		var chrono: Dictionary = LoreEvaluator.build_chronology(
			ch,
			SaveManager.story_flags,
			SaveManager.story_choices,
			SaveManager.defeated_bosses,
			SaveManager.unlocked_lore_ids
		)
		unlocked_total += (chrono.get("entries", []) as Array).size()
		all_total += int(chrono.get("total_count", 0))
	right_panel_vbox.add_child(_make_label(tr("UI_COL_CHARS_LORE_SUMMARY") % [unlocked_total, all_total], 15, true))


func _get_effect_type_key(effect_id: int) -> String:
	match effect_id:
		SpellDefinition.EffectType.DAMAGE: return "UI_COL_EFFECT_DAMAGE"
		SpellDefinition.EffectType.HEAL_LIFESTEAL: return "UI_COL_EFFECT_HEAL_LIFESTEAL"
		SpellDefinition.EffectType.DRAW_CARDS: return "UI_COL_EFFECT_DRAW_CARDS"
		SpellDefinition.EffectType.STUN_CONTROL: return "UI_COL_EFFECT_STUN_CONTROL"
		SpellDefinition.EffectType.BUFF_STATS: return "UI_COL_EFFECT_BUFF_STATS"
		_: return "UI_COL_EFFECT_ALL"


func _get_char_mode_key(mode: String) -> String:
	match mode:
		"met": return "UI_COL_CHAR_MODE_MET"
		"bosses": return "UI_COL_CHAR_MODE_BOSSES"
		_: return "UI_COL_CHAR_MODE_ALL"


func _collect_creatures() -> Array[CardDefinition]:
	var list: Array[CardDefinition] = []
	for cid: Variant in GameData.creatures.keys():
		var def: CardDefinition = GameData.creatures[cid] as CardDefinition
		if def != null:
			list.append(def)
	return list


func _collect_spells() -> Array[SpellDefinition]:
	var list: Array[SpellDefinition] = []
	for sid: Variant in GameData.spells.keys():
		var sp: SpellDefinition = GameData.spells[sid] as SpellDefinition
		if sp != null:
			list.append(sp)
	return list


func _collect_characters() -> Array[CharacterDefinition]:
	var list: Array[CharacterDefinition] = []
	for chid: Variant in GameData.characters.keys():
		var ch: CharacterDefinition = GameData.characters[chid] as CharacterDefinition
		if ch != null:
			list.append(ch)
	return list
