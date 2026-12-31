extends Node

const Campaign := preload("res://scripts/meta/campaign.gd")
const SAVE_PATH := "user://catastrophe_meta.json"
const ITEMS := {"lmd":"龙门币", "combat_record":"作战记录", "ori_chip":"源石芯片", "skill_book":"技巧概要", "parts":"精密零件"}
const AREAS := {"ship":"陆行舰总览", "dorm":"宿舍", "power":"发电站", "factory":"精密零件生产线", "manufacture":"制造站", "trade":"贸易中心", "training":"技巧概要生产线"}
const PRODUCTS := {"dorm":"combat_record", "factory":"parts", "manufacture":"ori_chip", "trade":"lmd", "training":"skill_book"}
const RATES := {"dorm":2, "factory":1, "manufacture":3, "trade":300, "training":1}
const PERIOD := 600
const MAX_BATCHES := 72
const GROUND_SKILLS := ["turrets", "originium"]
const SKILLS := {
	"turrets":["空投炮塔","指定空地打印 2 座溅射炮塔，持续 60 秒",90],
	"originium":["源石技艺","晶簇刺地，半径 5 米内对地造成 500 点真实伤害",120],
	"supply":["战术空投","立即获得 20 原石 / 级",90],
	"aid":["紧急医疗","全队恢复 18% 生命 / 级",60],
	"strike":["轨道支援","轰击可见敌群，范围伤害 65 / 级",120],
	"focus":["战术激励","全队攻速、移速提高 15% / 级，持续 10 秒",75],
	"reinforce":["紧急增援","在基地旁派出近卫 1 名 / 级，受人口限制",150],
	"sight":["侦察网络","被动 · 干员视野 +1 米 / 级",0],
	"reserve":["后勤保障","被动 · 开局原石 +10 / 级",0],
	"armor":["工程加固","被动 · 建筑耐久 +50 / 级",0],
	"regen":["战地救护","被动 · 每秒恢复 0.5 生命 / 级",0]}

var commander_level := 1
var commander_xp := 0
var commander_skill_points := 0
var materials := {"lmd":600, "ori_chip":2, "combat_record":2, "skill_book":1, "parts":2}
var operator_levels := {}
var operator_skill_levels := {}
var skills := {}
var rooms := {}
var cleared := 0
var production_start := 0
var assistant_index := 0
var appearances := {}
var squad: Array = [3,13,1,19,17]
var return_page := "home"
var save_error := ""
# Session events only; never change the save schema just for a UI log.
var ship_log: Array[String] = []
var _loaded := false
var _read_only := false

func _ready() -> void:
	load_progress()

func _record(message: String) -> void:
	ship_log.push_front(Time.get_time_string_from_system().left(5)+"      "+message)
	if ship_log.size() > 6: ship_log.pop_back()

func _xp_for_next_level() -> int:
	return 100 + (commander_level - 1) * 50

func add_xp(amount: int) -> void:
	commander_xp += maxi(amount, 0)
	while commander_level < 30 and commander_xp >= _xp_for_next_level():
		commander_xp -= _xp_for_next_level()
		commander_level += 1
		commander_skill_points += 1
	if commander_level >= 30:
		commander_xp = 0

func unlocked(index: int) -> bool:
	return index >= 0 and index < Campaign.TITLES.size() and index <= cleared

func complete_battle(won: bool, enemies_defeated := 0, mission := -1) -> Dictionary:
	var loot := {"xp":80+enemies_defeated*12 if won else 30, "ori_chip":2+enemies_defeated/3 if won else 1,
		"combat_record":1+enemies_defeated/4 if won else 0, "skill_book":int(won and enemies_defeated >= 4), "lmd":0, "parts":0}
	var first := false
	if mission >= 0:
		if not unlocked(mission):
			return {}
		first = won and mission == cleared
		if won:
			loot = Campaign.reward(mission, first)
			cleared += int(first)
		else:
			loot = {"xp":0, "ori_chip":0, "combat_record":0, "skill_book":0, "lmd":0, "parts":0}
	add_xp(loot.xp)
	for key in ITEMS:
		materials[key] += loot[key]
	loot.merge({"first":first, "level":commander_level, "xp_now":commander_xp, "xp_next":_xp_for_next_level(), "skill_points":commander_skill_points})
	var operation: String = Campaign.TITLES[mission] if mission >= 0 else "自由作战"
	_record("%s   /   %s   ·   经验 +%d"%[operation,"完成" if won else "失败",loot.xp])
	save_progress()
	return loot

func rank_of(id: String) -> int:
	return int(skills.get(id, 0))

func skill_cap(id: String) -> int:
	return 1 if id in GROUND_SKILLS else 3

func learn(id: String) -> bool:
	if not SKILLS.has(id) or rank_of(id) >= skill_cap(id) or commander_skill_points <= 0:
		return false
	commander_skill_points -= 1
	skills[id] = rank_of(id)+1
	_record("指挥专精   /   %s  Lv.%d"%[SKILLS[id][0],rank_of(id)])
	save_progress()
	return true

func get_operator_level(title: String) -> int:
	return int(operator_levels.get(title, 1))

func skill_level(title: String) -> int:
	return int(operator_skill_levels.get(title, 0))

func level_cost(title: String) -> Dictionary:
	var lv := get_operator_level(title)
	var cost := {"combat_record":1, "ori_chip":1, "lmd":100}
	if lv%5 == 0:
		cost.parts = lv/5
	return cost

func _pay(cost: Dictionary) -> bool:
	for key in cost:
		if materials[key] < cost[key]:
			return false
	for key in cost:
		materials[key] -= cost[key]
	return true

func upgrade_operator(title: String) -> bool:
	if get_operator_level(title) >= 30 or not _pay(level_cost(title)):
		return false
	operator_levels[title] = get_operator_level(title)+1
	_record("%s等级提升   /   Lv.%d"%[title,get_operator_level(title)])
	save_progress()
	return true

func upgrade_operator_skill(title: String) -> bool:
	if skill_level(title) >= 10 or not _pay({"skill_book":1}):
		return false
	operator_skill_levels[title] = skill_level(title)+1
	_record("%s技能强化   /   Lv.%d"%[title,skill_level(title)])
	save_progress()
	return true

func apply_training(profile: OperatorTemplate) -> void:
	var lv := get_operator_level(profile.title)-1
	profile.max_hp += lv*6
	profile.power += lv*3
	profile.sp_per_second *= 1.0 + skill_level(profile.title)*.1
	profile.regen_per_second += rank_of("regen")*.5
	profile.sight_range += rank_of("sight")

func room_level(id: String) -> int:
	return int(rooms.get(id,1))

func power_used() -> int:
	var used := 0
	for id in PRODUCTS:
		used += room_level(id)
	return used

func capacity() -> int:
	return 7+5*(room_level("power")-1)

func batches(now: int) -> int:
	return clampi((now-production_start)/PERIOD,0,MAX_BATCHES)

func output(id: String) -> int:
	return RATES[id]*room_level(id)

func _harvest(now: int) -> Dictionary:
	var gain := {}
	var cycles := batches(now)
	if cycles > 0:
		for id in PRODUCTS:
			var item: String = PRODUCTS[id]
			gain[item] = output(id)*cycles
			materials[item] += gain[item]
		# Keep the partial interval, but never turn excess offline time into extra claims.
		production_start = now-(now-production_start)%PERIOD
		_record("基建   /   已收取 %d 批物资，龙门币 +%d"%[cycles,gain.lmd])
	return gain

func collect(now := int(Time.get_unix_time_from_system())) -> Dictionary:
	var gain := _harvest(now)
	if not gain.is_empty():
		save_progress()
	return gain

func room_cost(id: String) -> Dictionary:
	return {"lmd":300*room_level(id), "parts":room_level(id)}

func improve(id: String) -> String:
	if not AREAS.has(id) or id == "ship" or room_level(id) >= 3:
		return "已达到最高等级"
	if id != "power" and power_used() >= capacity():
		return "电力不足，请先升级发电站"
	if not _pay(room_cost(id)):
		return "材料不足，请收取产出或完成战役"
	# Settle finished batches with their original rates before changing the room.
	var gain := _harvest(int(Time.get_unix_time_from_system()))
	rooms[id] = room_level(id)+1
	_record("基建   /   %s升至 Lv.%d"%[AREAS[id],room_level(id)])
	save_progress()
	return "升级完成" + ("，已收取全部产出" if not gain.is_empty() else "")

func save_progress() -> void:
	if _read_only:
		return
	var file := FileAccess.open(SAVE_PATH+".tmp",FileAccess.WRITE)
	save_error = "存档写入失败，进度仅在本次运行中有效"
	if not file:
		return
	file.store_string(JSON.stringify({"version":2, "commander_level":commander_level, "commander_xp":commander_xp,
		"commander_skill_points":commander_skill_points, "materials":materials, "operator_levels":operator_levels,
		"operator_skill_levels":operator_skill_levels, "skills":skills, "rooms":rooms, "cleared":cleared,
		"assistant_index":assistant_index, "appearances":appearances, "squad":squad, "production_start":production_start}))
	file.flush()
	var success := file.get_error() == OK
	file.close()
	var path := ProjectSettings.globalize_path(SAVE_PATH)
	if success and DirAccess.rename_absolute(path+".tmp",path) == OK:
		save_error = ""

func load_progress() -> void:
	if _loaded:
		return
	_loaded = true
	production_start = int(Time.get_unix_time_from_system())
	if not FileAccess.file_exists(SAVE_PATH):
		save_progress()
		return
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	_read_only = true
	save_error = "存档异常，已保留原文件，本次进度不会保存"
	if not raw is Dictionary or int(raw.get("version",1)) > 2:
		return
	for key in ["materials","operator_levels","operator_skill_levels","skills","rooms"]:
		if not raw.get(key,{}) is Dictionary:
			return
	commander_level = maxi(int(raw.get("commander_level",1)),1)
	commander_xp = maxi(int(raw.get("commander_xp",0)),0)
	commander_skill_points = maxi(int(raw.get("commander_skill_points",0)),0)
	cleared = clampi(int(raw.get("cleared",0)),0,Campaign.TITLES.size())
	assistant_index = clampi(int(raw.get("assistant_index",0)),0,6)
	if raw.get("squad") is Array:
		var team: Array = []
		for entry in raw.squad:
			if (entry is int or entry is float) and int(entry) >= 1 and int(entry) <= 20 and int(entry) not in team and team.size() < 5:
				team.append(int(entry))
		squad = team
	if raw.get("appearances") is Dictionary:
		appearances = raw.appearances
	for key in ITEMS:
		materials[key] = maxi(int(raw.get("materials",{}).get(key,materials[key])),0)
	operator_levels = raw.get("operator_levels",{})
	operator_skill_levels = raw.get("operator_skill_levels",{})
	for key in SKILLS:
		skills[key] = clampi(int(raw.get("skills",{}).get(key,0)),0,skill_cap(key))
	for key in AREAS:
		rooms[key] = clampi(int(raw.get("rooms",{}).get(key,1)),1,3)
	_read_only = false
	save_error = ""
	if raw.has("production_start"):
		production_start = int(raw.production_start)
	else:
		save_progress()
