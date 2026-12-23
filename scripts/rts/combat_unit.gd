class_name RTSCombatUnit
extends RTSUnitAgent

signal defeated(unit: RTSCombatUnit)
signal health_changed(unit: RTSCombatUnit)

@export var faction: StringName = &"player"
@export var max_health: float = 100.0
@export var attack_damage: float = 12.0
@export var attack_range: float = 3.4
@export var attack_interval: float = 0.8

var health: float
var target: RTSCombatUnit
var _attack_timer := 0.0
var _alive := true

func _ready() -> void:
	super._ready()
	health = max_health

func _physics_process(delta: float) -> void:
	if not _alive:
		return
	_attack_timer = maxf(0.0, _attack_timer - delta)
	if is_instance_valid(target) and target._alive:
		var distance := global_position.distance_to(target.global_position)
		if distance <= attack_range:
			stop()
			look_at(Vector3(target.global_position.x, global_position.y, target.global_position.z), Vector3.UP)
			if _attack_timer <= 0.0:
				target.take_damage(attack_damage)
				_attack_timer = attack_interval
			return
		super._physics_process(delta)
	else:
		super._physics_process(delta)

func set_target(new_target: RTSCombatUnit) -> void:
	if new_target == self:
		return
	target = new_target

func take_damage(amount: float) -> void:
	if not _alive:
		return
	health = maxf(0.0, health - amount)
	health_changed.emit(self)
	if health <= 0.0:
		_alive = false
		defeated.emit(self)
		queue_free()

func is_alive() -> bool:
	return _alive

