class_name EnemyCommander
extends RefCounted

## Decisions use the same orders, deposits, prices and production queues as the player.
const WORKER := preload("res://data/operators/vanguard.tres")
const LINEUP := [
	preload("res://data/operators/sniper.tres"),
	preload("res://data/operators/guard.tres"),
	preload("res://data/operators/assault.tres"),
	preload("res://data/operators/guard.tres"),
	preload("res://data/operators/tank.tres"),
	preload("res://data/operators/sniper.tres"),
]
var scout_route: Array[Vector2i] = []
var _scout_index := 0
const WAVE_INTERVAL := 23.0
const THINK_INTERVAL := 0.5

var resources := 10
var wave := 0
var next_attack := 18.0
var _think_in := 0.0
var _departures: Array[RTSCombatUnit] = []
var _next_product := 0
var _army: Array[RTSCombatUnit]
var _sites: Array[RTSFacility]
var _ore: Array[OreDeposit]
var _attackers: Array[RTSCombatUnit] = []

func _init(army: Array[RTSCombatUnit], sites: Array[RTSFacility], ore: Array[OreDeposit]) -> void:
	_army = army
	_sites = sites
	_ore = ore

func plan_patrol(level: RTSLevel) -> void:
	scout_route = [level.points[0]]
	for y in range(3, level.size.y, 6):
		for x in range(3, level.size.x, 6):
			var point := Vector2i(x,y)
			if not level.walls.has(point) and not level.mines.has(point):
				scout_route.append(point)

func update(delta: float, headquarters: RTSFacility, players: Array[RTSCombatUnit]) -> void:
	next_attack = maxf(0, next_attack - delta)
	_think_in -= delta
	if _think_in > 0:
		return
	_think_in += THINK_INTERVAL
	var factories: Array[RTSFacility] = []
	var worker_pending := false
	for site in _sites:
		if site.faction == &"enemy":
			factories.append(site)
			worker_pending = worker_pending or WORKER in site.jobs

	var reserves: Array[RTSCombatUnit] = []
	var harvesting := false
	var has_worker := worker_pending
	for unit in _army:
		if unit.skill_ready() and (unit.order == RTSCombatUnit.Order.GATHER or is_instance_valid(unit.target) or unit.blocked_by):
			unit.activate_skill()
		if unit in _attackers or unit in _departures:
			continue
		if unit.order == RTSCombatUnit.Order.GATHER and factories.is_empty():
			unit.cancel_order()
		if unit.profile.gather_per_second > 0 and not _ore.is_empty() and not factories.is_empty():
			has_worker = true
			if unit.order == RTSCombatUnit.Order.GATHER or _assign_mine(unit):
				harvesting = true
				continue
		reserves.append(unit)

	if not factories.is_empty():
		_produce(factories, has_worker, harvesting)
	if next_attack <= 0 and not reserves.is_empty():
		wave += 1
		next_attack = WAVE_INTERVAL
		# Keep a defender while fresh troops are being trained.
		if reserves.size() > 3 and harvesting and not factories.is_empty():
			reserves.pop_front()
		# Stagger departures so the whole wave does not pile up at the same turn.
		_departures.append_array(reserves.slice(0, 3 + wave))
	if not _departures.is_empty():
		_attackers.append(_departures.pop_front())
	for unit in _attackers:
		if unit.order == RTSCombatUnit.Order.IDLE or unit.order == RTSCombatUnit.Order.MOVE:
			_send_forward(unit, headquarters, players)

func has_reserves() -> bool:
	return _army.size() > _attackers.size() + _departures.size() or not _departures.is_empty()

func forget(unit: RTSCombatUnit) -> void:
	_attackers.erase(unit)
	_departures.erase(unit)

func _assign_mine(worker: RTSCombatUnit) -> bool:
	var options := _ore.duplicate()
	options.sort_custom(func(a: OreDeposit, b: OreDeposit):
		return worker.position.distance_squared_to(a.position) < worker.position.distance_squared_to(b.position))
	for deposit in options:
		if worker.command_gather(deposit):
			return true
	return false

func _producer(factories: Array[RTSFacility], product: OperatorTemplate) -> RTSFacility:
	for site in factories:
		if product in site.definition.products:
			return site
	return null

func _produce(factories: Array[RTSFacility], has_worker: bool, harvesting: bool) -> void:
	var barracks := _producer(factories, WORKER)
	if barracks and not has_worker and not _ore.is_empty() and resources >= WORKER.cost:
		if barracks.enqueue(WORKER):
			resources -= WORKER.cost
		return
	# Save for the next planned unit while income is available. After depletion
	# spend the remainder on affordable units instead of waiting indefinitely.
	var budget := resources
	if harvesting and barracks:
		budget -= WORKER.cost
	for offset in LINEUP.size():
		var index := (_next_product + offset) % LINEUP.size()
		var product: OperatorTemplate = LINEUP[index]
		var site := _producer(factories, product)
		if not site:
			continue
		if site.grid_map.population(site.faction) + product.population > site.grid_map.enemy_limit:
			continue
		if product.cost > budget:
			if harvesting:
				return
			continue
		if not site.jobs.is_empty():
			return
		if site.enqueue(product):
			resources -= product.cost
			_next_product = (index + 1) % LINEUP.size()
		return

func _send_forward(unit: RTSCombatUnit, headquarters: RTSFacility, players: Array[RTSCombatUnit]) -> void:
	# Attack-move engages defenders on the way and resumes after contact.
	var targets: Array[RTSDamageable] = []
	if headquarters and headquarters.visible_to(&"enemy"):
		targets.append(headquarters)
	for site in _sites:
		if site.faction == &"player" and site != headquarters and site.visible_to(&"enemy"):
			targets.append(site)
	for player in players:
		if unit.can_hit(player) and player.visible_to(&"enemy"):
			targets.append(player)
	for actor in targets:
		var goal := actor.global_position
		if actor is RTSFacility and not actor.mobile:
			goal = actor.approach(unit.global_position)
		if goal == Vector3.INF:
			continue
		if unit.flat_distance(actor.aim_point(unit.global_position)) <= unit.attack_range:
			unit.set_target(actor)
			return
		if unit.command_move(goal, true):
			return

	# Start at the known landing zone, then sweep the map without tracking hidden units.
	for i in scout_route.size():
		var waypoint := unit.grid_map.cell_to_world(scout_route[_scout_index])
		if unit.flat_distance(waypoint) > 3.0 and unit.command_move(waypoint, true):
			return
		_scout_index = (_scout_index + 1) % scout_route.size()
