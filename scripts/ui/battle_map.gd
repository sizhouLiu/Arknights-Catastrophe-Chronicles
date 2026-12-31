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
	position = Vector2(16, get_viewport_rect().size.y - size.y - 104)
	queue_redraw()

func _pos(p: Vector3) -> Vector2:
	return size * 0.5 + Vector2(p.x,p.z) * scale_world

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size), Color("14243a"))
	var pitch := size / Vector2(game.level.size)
	for cell in game.level.highlands:
		draw_rect(Rect2(Vector2(cell)*pitch,pitch), Color("395778"))
	for cell in game.level.walls:
		draw_rect(Rect2(Vector2(cell)*pitch,pitch), Color("74869a"))
	if game.grid_map.vision:
		draw_texture_rect(game.grid_map.vision.fog_texture(), Rect2(Vector2.ZERO,size), false,Color(1,1,1,0.62))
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
		var color := Color("ff6557") if actor.faction == &"enemy" else Color("78dcff")
		if actor is RTSFacility:
			draw_rect(Rect2(_pos(actor.position)-Vector2(4,4), Vector2(8,8)), color)
		else:
			draw_circle(_pos(actor.position), 2.3, color)
	if game.hud.destination_time > 0 and not game.hud.destinations.is_empty():
		draw_circle(_pos(game.hud.destinations[0]),5,game.hud.destination_color,false,1.5,true)
	var frame := PackedVector2Array()
	var screen := get_viewport_rect().size
	for corner in [Vector2(0,85),Vector2(screen.x,85),screen-Vector2(0,120),Vector2(0,screen.y-120),Vector2(0,85)]:
		frame.append(_pos(game._screen_to_plane(corner)))
	draw_polyline(frame,Color("ffffffbb"),1.2,true)
	draw_rect(Rect2(Vector2.ZERO,size),Color("8eb9d2"),false,2)

func _gui_input(event: InputEvent) -> void:
	if game.match_finished or not (event is InputEventMouseButton or event is InputEventMouseMotion):
		return
	var at: Vector2 = (event.position - size * 0.5) / scale_world
	var world := Vector3(at.x,0,at.y)
	world.y = game.grid_map.elevation(world)
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and game._mode == &"attack":
				game._issue_move(world,game._mode == &"attack")
				return
			drag = event.pressed
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if game._mode == &"move":
				game._issue_move(world)
			elif game._mode == &"attack":
				game._issue_move(world, true)
			elif game._mode in [&"build", &"gather", &"turrets", &"originium"]:
				game._command_finished("已取消指令")
			elif game.active_site:
				game._site_destination(world)
			else:
				game._issue_move(world)
	if drag:
		game.center_view(world)
