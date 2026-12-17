class_name PropStateConfig
extends Resource

@export var state_id: String = "default"
@export var body_texture: Texture2D = null
@export var frames: Array[Texture2D] = []
@export var fps: float = 8.0
@export var loop: bool = true
@export var click_sfx: AudioStream = null

@export_group("Lighting")
@export var lighting_texture: Texture2D = null
@export var lighting_offset: Vector2 = Vector2.ZERO
@export var lighting_fullscreen_aligned: bool = true
@export var lighting_blend_mode: CanvasItemMaterial.BlendMode = CanvasItemMaterial.BLEND_MODE_ADD
@export var lighting_modulate: Color = Color(1.0, 1.0, 1.0, 0.85)
@export var flicker_enabled: bool = false
@export var flicker_strength: float = 0.12

@export_group("Room Darkness & Transition")
@export var affects_room_darkness: bool = false
@export var darkness_alpha: float = 0.0
@export var transition_duration: float = 0.25
