extends Node

const HUB_SCENE_PATH: String = "res://vn/hub_screen.tscn"
const SHOP_SCENE_PATH: String = "res://ui/shop_screen.tscn"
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


func go_to_shop() -> void:
	_change_scene_safe(SHOP_SCENE_PATH)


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
		return {"gold": 0, "env_id": ""}
	var first_clear: bool = not SaveManager.defeated_bosses.has(boss.id)
	var earned_gold: int = boss.reward_gold if first_clear else maxi(15, roundi(float(boss.reward_gold) * 0.35))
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

	SaveManager.gold += earned_gold
	SaveManager.save_game()
	last_battle_reward = {
		"gold": earned_gold,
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
	elif cmd == "open_shop":
		go_to_shop()
	elif cmd == "go_hub":
		go_to_hub()
	elif cmd.begins_with("give_gold:"):
		var parts: PackedStringArray = cmd.split(":")
		if parts.size() >= 2 and parts[1].is_valid_int():
			var amount: int = int(parts[1])
			var once_flag: String = parts[2] if parts.size() >= 3 else "dialog_gold_" + str(amount)
			if not SaveManager.story_flags.has(once_flag):
				SaveManager.story_flags[once_flag] = true
				SaveManager.gold += amount
				SaveManager.save_game()
	elif cmd.begins_with("flag:"):
		var flag_name: String = cmd.get_slice(":", 1)
		SaveManager.story_flags[flag_name] = true
		SaveManager.save_game()
