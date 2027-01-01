class_name AssetCache
extends RefCounted

static var _shared_textures: Dictionary = {}
static var _battle_textures: Dictionary = {}


static func get_texture(path: String, battle_scoped: bool = false) -> Texture2D:
	if path == "":
		return null

	if _shared_textures.has(path):
		return _shared_textures[path] as Texture2D

	if _battle_textures.has(path):
		var cached_battle: Texture2D = _battle_textures[path] as Texture2D
		if not battle_scoped:
			_shared_textures[path] = cached_battle
			_battle_textures.erase(path)
		return cached_battle

	var resolved: Texture2D = null
	if ResourceLoader.exists(path):
		resolved = load(path) as Texture2D

	if battle_scoped:
		_battle_textures[path] = resolved
	else:
		_shared_textures[path] = resolved
	return resolved


static func clear_battle_cache() -> void:
	_battle_textures.clear()


static func clear_all() -> void:
	_shared_textures.clear()
	_battle_textures.clear()
