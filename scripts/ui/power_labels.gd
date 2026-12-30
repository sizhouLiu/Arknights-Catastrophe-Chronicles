extends Control

## Each leader is attached to a point on the actual 3D assembly.
const STATIONS := {
	"generator":["主发电机组","MAIN GENERATOR",Vector2(-58,-82)],
	"storage":["能量存储阵列","ENERGY STORAGE ARRAY",Vector2(-105,-52)],
	"reactor":["燃料反应堆","FUEL REACTOR",Vector2(20,-61)],
	"cooling":["冷却系统","COOLING SYSTEM",Vector2(-132,-12)],
	"backup":["备用发电机组","BACKUP GENERATOR",Vector2(-77,24)],
	"control":["能源控制室","POWER CONTROL ROOM",Vector2(41,-38)],
	"distribution":["配电枢纽","DISTRIBUTION HUB",Vector2(-126,-52)],
	"access":["维护通道","MAINTENANCE ACCESS",Vector2(23,4)]
}
var room

func setup(scene: Node3D) -> void:
	room = scene
	size = Vector2(1280,720)
	mouse_filter = MOUSE_FILTER_IGNORE

func _process(_delta: float) -> void:
	if is_visible_in_tree(): queue_redraw()

func _draw() -> void:
	var font := get_theme_default_font()
	var ink := Color("ffffffca")
	var safe := Rect2(18,56,1244,586)
	var transform_inv := get_global_transform_with_canvas().affine_inverse()
	var used := [Rect2(24,74,250,65),Rect2(1096,96,156,60)]
	draw_rect(used[0],Color("0e1012bb"))
	draw_rect(used[0],Color("ffffff55"),false,1.)
	draw_string(font,Vector2(40,104),"舰载发电站",HORIZONTAL_ALIGNMENT_LEFT,-1,21,Color.WHITE)
	draw_string(font,Vector2(40,124),"SHIPBOARD POWER PLANT",HORIZONTAL_ALIGNMENT_LEFT,-1,12,ink)
	for id in STATIONS:
		var data: Array = STATIONS[id]
		var point: Vector2 = transform_inv * room.lens.unproject_position(room.anchors[id])
		if not safe.has_point(point): continue
		var width := maxf(font.get_string_size(data[1],HORIZONTAL_ALIGNMENT_LEFT,-1,10).x,font.get_string_size(data[0],HORIZONTAL_ALIGNMENT_LEFT,-1,15).x)+18.
		var rect := Rect2(point+Vector2(data[2]),Vector2(width,42))
		rect.position = rect.position.clamp(safe.position,safe.end-rect.size)
		if used.any(func(r): return r.intersects(rect.grow(3))):
			rect.position.x = clampf(point.x-width-24.,safe.position.x,safe.end.x-width)
			if used.any(func(r): return r.intersects(rect.grow(3))): continue
		used.append(rect)
		var end := point.clamp(rect.position,rect.end)
		draw_polyline([point,point.lerp(end,.52)+Vector2(0,-4),end],ink,1.,true)
		draw_circle(point,2.3,Color.WHITE)
		draw_rect(rect,Color("141618bc"))
		draw_string(font,rect.position+Vector2(9,18),data[0],HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color.WHITE)
		draw_string(font,rect.position+Vector2(9,34),data[1],HORIZONTAL_ALIGNMENT_LEFT,-1,10,ink)
