class_name BossSceneConfig
extends Resource

@export_group("Background & Table")
@export var background_texture: Texture2D = null
@export var table_texture: Texture2D = null
@export var table_lit_tint: Color = Color(1.0, 0.85, 0.65, 0.08)
@export var table_dark_tint: Color = Color(0.05, 0.07, 0.14, 0.58)
@export var table_flash_tint: Color = Color(0.76, 0.88, 1.0, 0.55)

@export_group("Table Perspective Quad (normalized 0..1)")
@export var table_quad_tl: Vector2 = Vector2(0.145, 0.590)
@export var table_quad_tr: Vector2 = Vector2(0.855, 0.590)
@export var table_quad_br: Vector2 = Vector2(0.985, 0.995)
@export var table_quad_bl: Vector2 = Vector2(0.015, 0.995)

@export_group("Boss Rig & Emotions")
@export var boss_position: Vector2 = Vector2.ZERO
@export var boss_scale: Vector2 = Vector2.ONE
@export var boss_base_body: Texture2D = null
@export var emotion_textures: Dictionary[String, Texture2D] = {}
@export var emotion_is_overlay: bool = true

@export_group("Lighting & Atmosphere")
@export var ambient_light_texture: Texture2D = null
@export var ambient_light_blend_mode: CanvasItemMaterial.BlendMode = CanvasItemMaterial.BLEND_MODE_ADD
@export var ambient_light_alpha: float = 0.25
@export var room_darkness_texture: Texture2D = null
@export var room_darkness_color: Color = Color(0.03, 0.04, 0.09, 0.68)
@export var ambient_sound: AudioStream = null
@export var ambient_volume_db: float = -6.0

@export_group("Interactive Props & Events")
@export var props: Array[ScenePropConfig] = []
@export var periodic_events: Array[PeriodicEventConfig] = []

@export_group("Board Overlay Anchors (1920x1080)")
@export var hand_anchor: Vector2 = Vector2(960.0, 560.0)
@export var board_anchor: Vector2 = Vector2(960.0, 860.0)
@export var hp_badge_position: Vector2 = Vector2(960.0, 742.0)
