class_name RTSBattleMap
extends Control

## North-up overview. Use the same fog mask and visibility as the 3D field.
var game
var drag := false
var scale_world: Vector2

func setup(world) -> void:
	game = world
	position = Vector2(28,140)
	size = Vector2(192, 144)
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	scale_world = size / (Vector2(game.level.size) * game.grid_map.cell_size)
	clip_contents = true

func _process(_delta: float) -> void:
	queue_redraw()

func _pos(p: Vector3) -> Vector2:
	return size * 0.5 + Vector2(p.x,p.z) * scale_world

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size), Color("263940"))
	var pitch := size / Vector2(game.level.size)
	for cell in game.level.highlands:
		draw_rect(Rect2(Vector2(cell)*pitch,pitch), Color("82985b"))
	for cell in game.level.walls:
		draw_rect(Rect2(Vector2(cell)*pitch,pitch), Color("6c8490"))
	if game.grid_map.vision:
		draw_texture_rect(game.grid_map.vision.fog_texture(), Rect2(Vector2.ZERO,size), false)
	for edge: Vector2i in game.level.ramps:
		var top: Vector2i = game.level.ramps[edge]
		var a := (Vector2(edge-top)+Vector2(0.5,0.5))*pitch
		var b := (Vector2(top)+Vector2(0.5,0.5))*pitch
		draw_line(a,b,Color("f2d28f"),1.5)
	for ore in game.deposits:
		draw_circle(_pos(ore.position),2.4,Color("ffb74c"))
	for actor in game.get_children():
		if not actor is RTSDamageable or not actor.visible or not actor.is_alive():
			continue
		var color := Color("ff6557") if actor.faction == &"enemy" else Color("57f2de")
		if actor is RTSFacility:
			draw_rect(Rect2(_pos(actor.position)-Vector2(4,4), Vector2(8,8)), color)
		else:
			draw_circle(_pos(actor.position), 2.3, color)
	var frame := PackedVector2Array()
	var screen := get_viewport_rect().size
	for corner in [Vector2(0,85),Vector2(screen.x,85),screen-Vector2(0,120),Vector2(0,screen.y-120),Vector2(0,85)]:
		frame.append(_pos(game._screen_to_plane(corner)))
	draw_polyline(frame,Color("ffffffbb"),1.2,true)
	draw_rect(Rect2(Vector2.ZERO,size),Color("5a7788"),false,2)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		drag = event.pressed
	if drag and (event is InputEventMouseButton or event is InputEventMouseMotion):
		var at: Vector2 = (event.position - size * 0.5) / scale_world
		game.center_view(Vector3(at.x,0,at.y))
