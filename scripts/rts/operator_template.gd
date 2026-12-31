class_name OperatorTemplate
extends Resource

## Shared, read-only tuning data. Runtime health, orders and effects live on the unit.
enum Effect { PHYSICAL, ARTS, HEAL, TRUE_DAMAGE }
enum Skill { NONE, HARVEST, STRIKE, FORTIFY, RAPID_FIRE, OVERLOAD, FIRST_AID, SNARE }
const SKILL_NAMES := ["", "高效采集", "强击", "坚守", "速射", "过载", "急救", "束缚"]
const SKILL_INFO := ["", "采矿速度翻倍", "攻击力提高 60%", "物防 +15，阻挡 +2", "攻击间隔减半", "溅射半径翻倍", "治疗量翻倍", "减速提高至 75%"]
enum Chassis { INFANTRY, ASSAULT, TANK, DRONE }

@export var title: String
@export var specialty: String
@export var color: Color
@export var max_hp: int = 200
@export var defense: int = 0
@export_range(0, 100) var resistance: int = 0
@export var speed: float = 4.0
@export var effect: Effect = Effect.PHYSICAL
@export var power: int = 20
@export var reach: float = 2.4
@export var interval: float = 1.0
@export var gather_per_second: int = 0
@export var taunt_radius: float = 0.0
@export_range(0.0, 0.9) var slow_fraction: float = 0.0
@export var slow_seconds: float = 0.0

@export_group("Tactics")
@export_range(0.1, 1.0) var collision_radius := 0.6
@export_range(0, 10) var block_count := 0
@export var can_attack_air := false
@export_range(1.0, 60.0) var sight_range := 12.0
@export_range(1, 1440) var turn_degrees := 540
@export_range(0.0, 3.0) var windup := 0.15
@export_range(0.0, 10.0) var splash_radius := 0.0
@export_range(0.0, 50.0) var regen_per_second := 1.0
@export_range(0, 100) var armor_penetration := 0

@export_group("Skill")
@export var skill: Skill = Skill.NONE
@export_range(1, 100) var sp_cost := 12
@export_range(0.1, 10.0) var sp_per_second := 1.0
@export_range(0.1, 60.0) var skill_seconds := 6.0

@export_group("Production")
@export_range(1, 10) var population := 1
@export_range(1, 999) var cost := 10
@export_range(0.1, 120.0) var production_seconds := 3.0
@export var chassis: Chassis = Chassis.INFANTRY
