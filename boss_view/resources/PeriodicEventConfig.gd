class_name PeriodicEventConfig
extends Resource

@export var id: String = "lightning"
@export var min_interval_sec: float = 50.0
@export var max_interval_sec: float = 70.0
@export var debug_key: Key = KEY_L

@export_group("Visual Flash")
@export var flash_texture: Texture2D = null
@export var flash_fullscreen_aligned: bool = true
@export var flash_blend_mode: CanvasItemMaterial.BlendMode = CanvasItemMaterial.BLEND_MODE_ADD
@export var flash_modulate: Color = Color(0.82, 0.92, 1.0, 0.95)
@export var table_flash_strength: float = 0.55

@export_group("Audio")
@export var sfx_variants: Array[AudioStream] = []
@export var sfx_delay_sec: float = 0.35
