class_name TableProjectionController
extends RefCounted

const TABLE_SHADER_PATH: String = "res://boss_view/table_perspective.gdshader"

const DEFAULT_QUAD_TL: Vector2 = Vector2(0.145, 0.590)
const DEFAULT_QUAD_TR: Vector2 = Vector2(0.855, 0.590)
const DEFAULT_QUAD_BR: Vector2 = Vector2(0.985, 0.995)
const DEFAULT_QUAD_BL: Vector2 = Vector2(0.015, 0.995)

const OPEN_QUAD_TL: Vector2 = Vector2(0.030, 0.440)
const OPEN_QUAD_TR: Vector2 = Vector2(0.970, 0.440)
const OPEN_QUAD_BR: Vector2 = Vector2(1.000, 1.000)
const OPEN_QUAD_BL: Vector2 = Vector2(0.000, 1.000)

var _table_rect: TextureRect = null
var _shader_mat: ShaderMaterial = null
var _board_view: BoardView = null
var _board_texture: Texture2D = null
var _config: BossSceneConfig = null

var _morph: float = 1.0
var _dirty: bool = true
var _inv_r0: Vector3 = Vector3(1.0, 0.0, 0.0)
var _inv_r1: Vector3 = Vector3(0.0, 1.0, 0.0)
var _inv_r2: Vector3 = Vector3(0.0, 0.0, 1.0)
var _crop_rect: Rect2 = Rect2(0.0, 0.0, 1.0, 1.0)
var _last_capture_rect: Rect2 = Rect2()
var _last_quad_points: Array[Vector2] = [DEFAULT_QUAD_TL, DEFAULT_QUAD_TR, DEFAULT_QUAD_BR, DEFAULT_QUAD_BL]
var _debug_quad_override: Array[Vector2] = []

var _base_tint: Color = Color(0.0, 0.0, 0.0, 0.0)
var _current_tint: Color = Color(0.0, 0.0, 0.0, 0.0)
var _flash_alpha: float = 0.0


func attach_view(table_rect: TextureRect) -> void:
	_table_rect = table_rect
	_shader_mat = null
	if _table_rect == null:
		return
	if ResourceLoader.exists(TABLE_SHADER_PATH):
		var sh: Shader = load(TABLE_SHADER_PATH) as Shader
		if sh != null:
			_shader_mat = ShaderMaterial.new()
			_shader_mat.shader = sh
			_table_rect.material = _shader_mat
	_table_rect.texture = _board_texture
	_table_rect.visible = _board_texture != null
	_dirty = true
	_update_tint()


func set_board_source(p_board_view: BoardView, p_texture: Texture2D) -> void:
	_board_view = p_board_view
	_board_texture = p_texture
	if _table_rect != null:
		_table_rect.texture = p_texture
		_table_rect.visible = p_texture != null
	_dirty = true


func set_config(p_config: BossSceneConfig) -> void:
	_config = p_config
	_debug_quad_override.clear()
	_dirty = true
	_update_tint()


func set_debug_quad_corner(index: int, normalized_pos: Vector2) -> bool:
	if index < 0 or index >= 4 or _morph < 0.999:
		return false
	if _debug_quad_override.size() != 4:
		if _config != null:
			_debug_quad_override = [
				_config.table_quad_tl,
				_config.table_quad_tr,
				_config.table_quad_br,
				_config.table_quad_bl
			]
		else:
			_debug_quad_override = [DEFAULT_QUAD_TL, DEFAULT_QUAD_TR, DEFAULT_QUAD_BR, DEFAULT_QUAD_BL]
	_debug_quad_override[index] = normalized_pos
	_dirty = true
	return true


func clear_debug_quad_override() -> void:
	if _debug_quad_override.is_empty():
		return
	_debug_quad_override.clear()
	_dirty = true


func set_morph(value: float) -> void:
	var clamped: float = clampf(value, 0.0, 1.0)
	if is_equal_approx(_morph, clamped):
		return
	_morph = clamped
	_dirty = true


func get_morph() -> float:
	return _morph


func mark_dirty() -> void:
	_dirty = true


func get_quad_points() -> Array[Vector2]:
	return _last_quad_points


func get_current_tint() -> Color:
	return _current_tint


func get_flash_alpha() -> float:
	return _flash_alpha


func set_base_tint(tint: Color) -> void:
	_base_tint = tint
	_update_tint()


func set_flash_alpha(alpha: float) -> void:
	_flash_alpha = alpha
	_update_tint()


func reset_flash() -> void:
	_flash_alpha = 0.0
	_update_tint()


func sync_if_dirty() -> bool:
	if not _dirty and _board_view != null and _board_view.size.x > 1.0 and _board_view.size.y > 1.0:
		if _board_view.get_table_capture_rect() != _last_capture_rect:
			_dirty = true
	if not _dirty:
		return false
	return sync()


func sync() -> bool:
	if _table_rect == null or _shader_mat == null:
		return false

	var target_tl: Vector2
	var target_tr: Vector2
	var target_br: Vector2
	var target_bl: Vector2
	if _debug_quad_override.size() == 4:
		target_tl = _debug_quad_override[0]
		target_tr = _debug_quad_override[1]
		target_br = _debug_quad_override[2]
		target_bl = _debug_quad_override[3]
	else:
		target_tl = _config.table_quad_tl if _config != null else DEFAULT_QUAD_TL
		target_tr = _config.table_quad_tr if _config != null else DEFAULT_QUAD_TR
		target_br = _config.table_quad_br if _config != null else DEFAULT_QUAD_BR
		target_bl = _config.table_quad_bl if _config != null else DEFAULT_QUAD_BL

	var p0: Vector2 = OPEN_QUAD_TL.lerp(target_tl, _morph)
	var p1: Vector2 = OPEN_QUAD_TR.lerp(target_tr, _morph)
	var p2: Vector2 = OPEN_QUAD_BR.lerp(target_br, _morph)
	var p3: Vector2 = OPEN_QUAD_BL.lerp(target_bl, _morph)
	_last_quad_points = [p0, p1, p2, p3]

	if not _compute_inverse_homography(p0, p1, p2, p3):
		return false
	_shader_mat.set_shader_parameter("inv_r0", _inv_r0)
	_shader_mat.set_shader_parameter("inv_r1", _inv_r1)
	_shader_mat.set_shader_parameter("inv_r2", _inv_r2)

	if _board_view != null and _board_view.size.x > 1.0 and _board_view.size.y > 1.0:
		var cap: Rect2 = _board_view.get_table_capture_rect()
		_last_capture_rect = cap
		var bv_sz: Vector2 = _board_view.size
		var x0: float = clampf(cap.position.x / bv_sz.x, 0.0, 1.0)
		var y0: float = clampf(cap.position.y / bv_sz.y, 0.0, 1.0)
		var x1: float = clampf(cap.end.x / bv_sz.x, x0 + 0.01, 1.0)
		var y1: float = clampf(cap.end.y / bv_sz.y, y0 + 0.01, 1.0)
		_crop_rect = Rect2(x0, y0, x1 - x0, y1 - y0)
	else:
		_last_capture_rect = Rect2()
		_crop_rect = Rect2(0.0, 0.0, 1.0, 1.0)

	_shader_mat.set_shader_parameter("crop_rect", Vector4(_crop_rect.position.x, _crop_rect.position.y, _crop_rect.size.x, _crop_rect.size.y))
	_shader_mat.set_shader_parameter("table_tint", _current_tint)
	_dirty = false
	return true

func pick_unit_at_local_pos(local_pos: Vector2) -> CardInstance:
	if _table_rect == null or _board_view == null:
		return null
	var uv := Vector2(
		local_pos.x / maxf(1.0, _table_rect.size.x),
		local_pos.y / maxf(1.0, _table_rect.size.y)
	)
	var p := Vector3(uv.x, uv.y, 1.0)
	var qz: float = _inv_r2.dot(p)
	if absf(qz) < 0.0001:
		return null
	var q := Vector2(_inv_r0.dot(p) / qz, _inv_r1.dot(p) / qz)
	if q.x < 0.0 or q.x > 1.0 or q.y < 0.0 or q.y > 1.0:
		return null
	var board_uv: Vector2 = _crop_rect.position + q * _crop_rect.size
	var board_pt: Vector2 = board_uv * _board_view.size
	return _board_view.get_unit_at_local_point(board_pt)


func _update_tint() -> void:
	if _config == null:
		_current_tint = Color(0.0, 0.0, 0.0, 0.0)
	else:
		var flash_c: Color = _config.table_flash_tint
		_current_tint = _base_tint.lerp(
			Color(flash_c.r, flash_c.g, flash_c.b, maxf(_base_tint.a, flash_c.a)),
			clampf(_flash_alpha, 0.0, 1.0)
		)
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("table_tint", _current_tint)


func _compute_inverse_homography(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2) -> bool:
	var dx1: float = p1.x - p2.x
	var dy1: float = p1.y - p2.y
	var dx2: float = p3.x - p2.x
	var dy2: float = p3.y - p2.y
	var sx: float = p0.x - p1.x + p2.x - p3.x
	var sy: float = p0.y - p1.y + p2.y - p3.y
	var denom: float = dx1 * dy2 - dx2 * dy1
	if absf(denom) < 0.000001:
		push_warning("TableProjectionController: degenerate quad homography (absf(denom) < 1e-6)")
		_inv_r0 = Vector3(1.0, 0.0, 0.0)
		_inv_r1 = Vector3(0.0, 1.0, 0.0)
		_inv_r2 = Vector3(0.0, 0.0, 1.0)
		return false

	var g: float = (sx * dy2 - dx2 * sy) / denom
	var h: float = (dx1 * sy - sx * dy1) / denom
	var a: float = p1.x - p0.x + g * p1.x
	var b: float = p3.x - p0.x + h * p3.x
	var c: float = p0.x
	var d: float = p1.y - p0.y + g * p1.y
	var e: float = p3.y - p0.y + h * p3.y
	var f: float = p0.y

	_inv_r0 = Vector3(e - f * h, c * h - b, b * f - c * e)
	_inv_r1 = Vector3(f * g - d, a - c * g, c * d - a * f)
	_inv_r2 = Vector3(d * h - e * g, b * g - a * h, a * e - b * d)
	return true
