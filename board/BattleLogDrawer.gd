class_name BattleLogDrawer
extends PanelContainer

const MAX_LOG_ENTRIES: int = 35

var log_history: Array[String] = []
var is_expanded: bool = false

var _ui_built: bool = false
var _scroll: ScrollContainer
var _history_label: Label
var _last_label: Label
var _toggle_btn: Button


func _enter_tree() -> void:
	if not EventBus.battle_log_message.is_connected(append_message):
		EventBus.battle_log_message.connect(append_message)


func _exit_tree() -> void:
	if EventBus.battle_log_message.is_connected(append_message):
		EventBus.battle_log_message.disconnect(append_message)


func _ready() -> void:
	_build_ui()


func _build_ui() -> void:
	if _ui_built:
		return
	_ui_built = true

	visible = is_expanded
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	anchor_left = 0.62
	anchor_right = 0.99
	anchor_top = 0.45
	anchor_bottom = 0.68
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0
	mouse_filter = Control.MOUSE_FILTER_STOP

	_scroll = ScrollContainer.new()
	_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_scroll)

	_history_label = Label.new()
	_history_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_history_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_history_label.add_theme_font_size_override("font_size", 16)
	_history_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.add_child(_history_label)


func create_last_label() -> Label:
	_last_label = Label.new()
	_last_label.text = tr("UI_LOG_EMPTY")
	_last_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_last_label.clip_text = true
	_last_label.add_theme_font_size_override("font_size", 16)
	_last_label.modulate = Color(0.76, 0.89, 1.0, 0.92)
	_last_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return _last_label


func create_toggle_button() -> Button:
	if is_instance_valid(_toggle_btn):
		if _toggle_btn.pressed.is_connected(toggle):
			_toggle_btn.pressed.disconnect(toggle)
		_toggle_btn.queue_free()
	_toggle_btn = Button.new()
	_toggle_btn.text = tr("UI_LOG_HISTORY_HIDE" if is_expanded else "UI_LOG_HISTORY_SHOW")
	_toggle_btn.custom_minimum_size = Vector2(160.0, 44.0)
	_toggle_btn.add_theme_font_size_override("font_size", 16)
	_toggle_btn.pressed.connect(toggle)
	return _toggle_btn


func reset() -> void:
	log_history.clear()
	set_expanded(false)
	if _last_label != null:
		_last_label.text = tr("UI_LOG_EMPTY")
	if _history_label != null:
		_history_label.text = ""


func append_message(text: String) -> void:
	if text == "":
		return
	log_history.append(text)
	if log_history.size() > MAX_LOG_ENTRIES:
		log_history.pop_front()
	if _last_label != null:
		_last_label.text = text
	if _history_label != null:
		_history_label.text = "\n".join(log_history)


func toggle() -> void:
	set_expanded(not is_expanded)


func set_expanded(expanded: bool) -> void:
	is_expanded = expanded
	visible = is_expanded
	if _toggle_btn != null:
		_toggle_btn.text = tr("UI_LOG_HISTORY_HIDE" if is_expanded else "UI_LOG_HISTORY_SHOW")
