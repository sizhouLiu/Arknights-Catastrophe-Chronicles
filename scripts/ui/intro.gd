extends Control

## Short cold-open shown before the battle scene.
const LOGO := preload("res://assets/logo.png")
var _finished := false
var _logo: TextureRect
var _title: Label
var _credit: Label

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var background := ColorRect.new()
	background.color = Color("080d12")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var haze := ColorRect.new()
	haze.color = Color("182a35")
	haze.modulate = Color(1, 1, 1, 0.18)
	haze.set_anchors_preset(Control.PRESET_CENTER)
	haze.position = Vector2(-420, -220)
	haze.size = Vector2(840, 440)
	haze.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(haze)

	_logo = TextureRect.new()
	_logo.texture = LOGO
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.set_anchors_preset(Control.PRESET_CENTER)
	_logo.position = Vector2(-250, -235)
	_logo.size = Vector2(500, 430)
	_logo.modulate = Color(1, 1, 1, 0)
	_logo.pivot_offset = _logo.size * 0.5
	_logo.scale = Vector2(0.92, 0.92)
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_logo)

	_title = _label("明日方舟：天灾战纪", 22, Color("d8e5e9"))
	_title.set_anchors_preset(Control.PRESET_CENTER)
	_title.position = Vector2(-220, 170)
	_title.size = Vector2(440, 32)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.modulate.a = 0.0

	var rule := ColorRect.new()
	rule.color = Color("6de7db")
	rule.set_anchors_preset(Control.PRESET_CENTER)
	rule.position = Vector2(-110, 216)
	rule.size = Vector2(220, 2)
	rule.modulate.a = 0.0
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rule)

	_credit = _label("POWERED BY TRIPO", 12, Color("9ab3bd"))
	_credit.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_credit.position = Vector2(-640, -48)
	_credit.size = Vector2(1280, 24)
	_credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_credit.modulate.a = 0.0

	var tween := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(_logo, "modulate:a", 1.0, 0.65)
	tween.tween_property(_logo, "scale", Vector2.ONE, 0.9)
	tween.tween_property(_title, "modulate:a", 1.0, 0.55).set_delay(0.35)
	tween.tween_property(rule, "modulate:a", 0.8, 0.45).set_delay(0.55)
	tween.tween_property(_credit, "modulate:a", 1.0, 0.55).set_delay(0.75)
	await get_tree().create_timer(2.7).timeout
	_finish()

func _label(text_value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		_finish()
	elif event is InputEventMouseButton and event.pressed:
		_finish()

func _finish() -> void:
	if _finished:
		return
	_finished = true
	var fade := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	fade.tween_property(self, "modulate:a", 0.0, 0.35)
	await fade.finished
	get_tree().change_scene_to_file("res://scenes/bridge.tscn")
