extends Node

const HUB_SCENE_PATH: String = "res://vn/hub_screen.tscn"
const COLLECTION_SCENE_PATH: String = "res://ui/collection_screen.tscn"
const BATTLE_SCENE_PATH: String = "res://boss_view/battle_screen.tscn"

var selected_boss_id: String = "BOSS_CHICKEN_LORD"
var last_battle_reward: Dictionary = {}
var _is_changing_scene: bool = false


func _ready() -> void:
	if not Dialogic.is_node_ready():
		await Dialogic.ready
	Dialogic.signal_event.connect(_on_dialogic_signal)


func select_boss(boss_id: String) -> void:
	selected_boss_id = boss_id


func get_current_boss() -> BossDefinition:
	return GameData.get_boss(selected_boss_id)


func go_to_hub() -> void:
	_change_scene_safe(HUB_SCENE_PATH)


func go_to_collection() -> void:
	_change_scene_safe(COLLECTION_SCENE_PATH)


func go_to_battle(boss_id: String = "") -> void:
	if boss_id != "":
		selected_boss_id = boss_id
	last_battle_reward.clear()
	_change_scene_safe(BATTLE_SCENE_PATH)


func _change_scene_safe(scene_path: String) -> void:
	if _is_changing_scene:
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	_is_changing_scene = true
	var cur: Node = tree.current_scene
	if cur != null and cur.has_method("disable_subviewport_input"):
		cur.call("disable_subviewport_input")
	call_deferred("_do_change_scene", scene_path)


func _do_change_scene(scene_path: String) -> void:
	var tree: SceneTree = get_tree()
	if tree != null:
		var err: Error = tree.change_scene_to_file(scene_path)
		if err != OK:
			push_error("GameDirector: failed to change scene to %s (err=%d)" % [scene_path, err])
		await tree.process_frame
	_is_changing_scene = false


func claim_boss_victory(boss: BossDefinition) -> Dictionary:
	if boss == null:
		return {"env_id": "", "first_clear": false}
	var first_clear: bool = not SaveManager.defeated_bosses.has(boss.id)
	var unlocked_env: String = ""

	if first_clear:
		SaveManager.defeated_bosses.append(boss.id)
		SaveManager.story_flags["defeated_" + boss.id] = true

	if boss.reward_env_id != "":
		var env_obj: ZoneEffect = GameData.get_environment(boss.reward_env_id)
		var canonical_id: String = env_obj.id if env_obj != null else boss.reward_env_id
		if not SaveManager.unlocked_env_ids.has(canonical_id):
			SaveManager.unlocked_env_ids.append(canonical_id)
			unlocked_env = canonical_id

	SaveManager.save_game()
	last_battle_reward = {
		"env_id": unlocked_env,
		"first_clear": first_clear
	}
	return last_battle_reward


func _on_dialogic_signal(argument: Variant) -> void:
	var cmd: String = str(argument).strip_edges()
	if cmd == "start_battle":
		go_to_battle()
	elif cmd.begins_with("start_battle:"):
		go_to_battle(cmd.get_slice(":", 1))
	elif cmd == "open_collection":
		go_to_collection()
	elif cmd == "go_hub":
		go_to_hub()
	elif cmd.begins_with("flag:"):
		var flag_name: String = cmd.get_slice(":", 1)
		SaveManager.story_flags[flag_name] = true
		SaveManager.save_game()
	elif cmd.begins_with("choice:"):
		var choice_payload: String = cmd.substr("choice:".length())
		var choice_sep: int = choice_payload.find(":")
		if choice_sep <= 0:
			push_warning("GameDirector: некорректный сигнал choice '%s'" % cmd)
			return
		var group_name: String = choice_payload.substr(0, choice_sep).strip_edges()
		var choice_val: String = choice_payload.substr(choice_sep + 1).strip_edges()
		if group_name == "" or choice_val == "":
			push_warning("GameDirector: пустые поля в сигнале choice '%s'" % cmd)
			return
		if SaveManager.record_choice(group_name, choice_val):
			EventBus.character_lore_updated.emit("")
	elif cmd.begins_with("lore_unlock:"):
		var lore_payload: String = cmd.substr("lore_unlock:".length())
		var lore_sep: int = lore_payload.find(":")
		if lore_sep <= 0:
			push_warning("GameDirector: некорректный сигнал lore_unlock '%s'" % cmd)
			return
		var char_id: String = lore_payload.substr(0, lore_sep).strip_edges()
		var lore_id: String = lore_payload.substr(lore_sep + 1).strip_edges()
		if char_id == "" or lore_id == "":
			push_warning("GameDirector: пустые поля в сигнале lore_unlock '%s'" % cmd)
			return
		if SaveManager.unlock_lore(lore_id, char_id):
			EventBus.character_lore_updated.emit(char_id)
