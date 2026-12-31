extends Node3D

const Art := preload("res://scripts/art/command_support.gd")
const Bastion := preload("res://scripts/art/bastion.gd")
const RANGE := 10.0
const SPLASH := 2.8
const PERIOD := 1.4
const PRINT_TIME := .75
const LIFETIME := 60.0
const IMPACT_TIME := .62
const IMPACT_RADIUS := 5.0
const IMPACT_DAMAGE := 500.0
const INVALID := Color("ff4545")

var game
var grid: RTSGridMap
var preview := Node3D.new()
var _markers: Array[MeshInstance3D] = []
var towers: Array[Tower] = []
var crystal: Node3D
var _landing: Vector3
var _elapsed := 0.
var _shock: MeshInstance3D
var _fragments: Node3D

class Tower extends RTSDamageable:
	var cell: Vector2i
	var gun := Bastion.new()
	var printer: MeshInstance3D
	var beams: Node3D
	var age := 0.
	var reload := 0.

func setup(world) -> void:
	game = world
	grid = game.grid_map
	add_child(preview)
	preview.hide()
	for radius in [Bastion.RADIUS,Bastion.RADIUS,IMPACT_RADIUS]:
		_markers.append(Art.ring(preview,radius,Art.CYAN))

func _visible_floor(point: Vector3) -> bool:
	return grid.is_inside(grid.world_to_cell(point)) and (not grid.vision or grid.vision.sees(&"player",point))

func _empty(cell: Vector2i) -> bool:
	if not grid.can_place(Vector2i.ONE,cell) or not _visible_floor(grid.cell_to_world(cell)):
		return false
	for actor in game.get_children():
		if actor is RTSDamageable and not actor.airborne and actor.is_alive() and grid.world_to_cell(actor.position)==cell:
			return false
	return true

func _pair(point: Vector3) -> Array[Vector2i]:
	var center := grid.world_to_cell(point)
	for step in [Vector2i.RIGHT,Vector2i.DOWN,Vector2i(1,1),Vector2i(1,-1)]:
		if _empty(center-step) and _empty(center+step):
			return [center-step,center+step]
	return []

func _floor_at(cell: Vector2i) -> Vector3:
	var point := grid.cell_to_world(cell)
	point.y = grid.elevation(point)
	return point

func aim(mode: StringName, point: Variant) -> void:
	preview.visible = point != null and mode in [&"turrets",&"originium"]
	if not preview.visible: return
	var ok := _visible_floor(point)
	var cells: Array[Vector2i] = []
	if mode==&"turrets" and ok:
		cells = _pair(point)
		ok = not cells.is_empty()
	for i in _markers.size():
		var marker := _markers[i]
		marker.visible = (i==2) == (mode==&"originium")
		if not marker.visible: continue
		var at: Vector3 = point
		if i<2:
			at = _floor_at(cells[i]) if ok else point+Vector3.RIGHT*grid.cell_size*(2*i-1)
		marker.position = at+Vector3.UP*.13
		marker.material_override.albedo_color = (Art.AMBER if i==2 else Art.CYAN) if ok else INVALID

func deploy(id: String, point: Vector3) -> bool:
	if not _visible_floor(point):
		game._update_status("请在己方视野内指定落点")
		return false
	if id=="turrets":
		var cells := _pair(point)
		if cells.is_empty():
			game._update_status("两侧需要可见空地，请重新选点")
			return false
		# Validate both footprints before reserving either; no asynchronous gap.
		for cell in cells:
			grid.set_occupied(Vector2i.ONE,cell,true)
			var tower := Tower.new()
			tower.grid_map = grid
			tower.cell = cell
			tower.position = _floor_at(cell)
			tower.sight_range = RANGE
			# Direct child so the normal vision refresh sees it. Not a squad member or HQ.
			game.add_child(tower)
			tower.add_child(tower.gun)
			tower.gun.reveal(0.)
			tower.printer = Art.ring(tower,Bastion.RADIUS,Art.CYAN)
			tower.beams = Art.beams(tower,Bastion.RADIUS)
			towers.append(tower)
	elif id=="originium":
		_landing = point
		_elapsed = 0.
		crystal = Art.cluster(self)
		crystal.position = point+Vector3.UP*9.
		_shock = Art.ring(self,IMPACT_RADIUS,Art.AMBER)
		_shock.position = point+Vector3.UP*.13
	else:
		return false
	preview.hide()
	return true

func _targets(at: Vector3, radius: float) -> Array[RTSDamageable]:
	var hits: Array[RTSDamageable] = []
	# Snapshot before applying damage: defeat signals remove actors from both arrays.
	for group in [game.enemy_units,game.facilities]:
		for actor: RTSDamageable in group:
			if not is_instance_valid(actor) or not actor.is_alive() or actor.faction!=&"enemy" or actor.airborne: continue
			if not actor.visible_to(&"player"): continue
			if _distance_squared(actor,at)<=radius*radius: hits.append(actor)
	return hits

func _distance_squared(actor: RTSDamageable, at: Vector3) -> float:
	var hit := actor.aim_point(at)
	hit.y = at.y
	return hit.distance_squared_to(at)

func _train(tower: Tower, delta: float, fire: bool) -> void:
	var near := _targets(tower.position,RANGE)
	if near.is_empty():
		if fire: tower.reload = .15
		return
	var target := near[0]
	for actor in near:
		if _distance_squared(actor,tower.position)<_distance_squared(target,tower.position): target = actor
	var hit := target.aim_point(tower.position)
	# Clear the other emplacement when both guns engage down the same lane.
	var over_partner := false
	for other in towers:
		if other == tower: continue
		var nearest := Geometry3D.get_closest_point_to_segment(other.position,tower.position,hit)
		if nearest.distance_to(other.position)<Bastion.RADIUS:
			over_partner = true
	# Pre-aim during the last part of printing/reload. Preserve the original firing cadence.
	tower.gun.aim(hit,over_partner,PI if fire else 9.*delta)
	if not fire: return
	tower.gun.recoil(0.)
	var tip := tower.gun.muzzle
	# At point-blank range the barrel can extend past the victim. Never draw a backwards tracer.
	if (hit-tip.global_position).dot(-tip.global_basis.z)>0.:
		game.hud.flash(tip.global_position,hit,Art.AMBER)
	game.hud.blast(hit,SPLASH,Art.AMBER)
	for victim in _targets(hit,SPLASH):
		victim.take_damage(60. if victim==target else 36.,OperatorTemplate.Effect.PHYSICAL)
	tower.reload = PERIOD

func _advance_towers(delta: float) -> void:
	for tower in towers.duplicate():
		tower.age += delta
		if tower.age>=PRINT_TIME+LIFETIME:
			grid.set_occupied(Vector2i.ONE,tower.cell,false)
			towers.erase(tower)
			tower.queue_free()
			continue
		var printed := minf(1.,tower.age/PRINT_TIME)
		if tower.beams:
			tower.gun.reveal(printed)
			tower.printer.position.y = maxf(.09,Bastion.PRINT_HEIGHT*printed) if printed<1. else .09
		if printed<1.:
			if printed>.5: _train(tower,delta,false)
			tower.beams.position.y = tower.printer.position.y
			tower.beams.scale.y = 5.*(1.-printed)
			continue
		if tower.beams:
			tower.beams.queue_free()
			tower.beams = null
		tower.reload -= delta
		tower.gun.recoil(PERIOD-tower.reload)
		if tower.reload<=0. or (tower.reload<.36 and tower.reload>.15):
			_train(tower,delta,tower.reload<=0.)

func _advance_crystal(delta: float) -> void:
	var previous := _elapsed
	_elapsed += delta
	var fall := minf(1.,_elapsed/IMPACT_TIME)
	crystal.position = _landing+Vector3.UP*(9.-9.46*fall*fall)
	crystal.rotation.y = fall*1.9
	if _elapsed<IMPACT_TIME: return
	if previous<IMPACT_TIME:
		_fragments = Art.impact(self)
		_fragments.position = _landing
		game.hud.blast(_landing,IMPACT_RADIUS,Color("ff653d"))
		for actor in _targets(_landing,IMPACT_RADIUS):
			actor.take_damage(IMPACT_DAMAGE,OperatorTemplate.Effect.TRUE_DAMAGE)
	var fade := clampf((_elapsed-IMPACT_TIME)/.52,0.,1.)
	_shock.scale = Vector3.ONE*maxf(.01,fade)
	for part: MeshInstance3D in _fragments.get_children():
		var i := part.get_index()
		var outward := Vector3.BACK.rotated(Vector3.UP,part.rotation.y)
		part.position = outward*fade*(3.+.55*(i%5))+Vector3.UP*(4.*fade*(1.-fade)*(1.+.4*(i%3)))
		part.scale = Vector3.ONE*maxf(.01,1.-fade*fade)
	crystal.scale = Vector3.ONE*maxf(.001,1.-fade*fade)
	if fade>=1.:
		crystal.queue_free()
		crystal = null
		_shock.queue_free()
		_fragments.queue_free()

func _physics_process(delta: float) -> void:
	if game.match_finished: return
	if not towers.is_empty(): _advance_towers(delta)
	if crystal: _advance_crystal(delta)
