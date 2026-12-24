class_name RTSDamageable
extends RTSUnitAgent

## A target can be attacked explicitly without participating in automatic enemy scans.
signal defeated(actor: RTSDamageable)
signal health_changed(actor: RTSDamageable)

@export var faction: StringName = &"player"
@export var max_health := 100.0
var health: float
var sight_range := 12.0

func visible_to(team: StringName) -> bool:
	return faction == team or not grid_map or not grid_map.vision or grid_map.vision.sees(team, global_position, airborne)

func _ready() -> void:
	super._ready()
	health = max_health

func is_alive() -> bool:
	return health > 0.0

func take_damage(amount: float, _effect := OperatorTemplate.Effect.PHYSICAL, _penetration := 0) -> void:
	if not is_alive() or amount <= 0:
		return
	health = maxf(0.0, health - amount)
	health_changed.emit(self)
	if not is_alive():
		defeated.emit(self)
		queue_free()

func aim_point(_from: Vector3) -> Vector3:
	return global_position
