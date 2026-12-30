extends RefCounted

const TITLES := ["前哨演练", "灰脊矿区", "碎岩盆地", "封锁线", "第七区", "天灾核心"]
const MAPS := ["前哨演练", "灰脊矿区", "碎岩盆地", RTSLevel.DEFAULT, RTSLevel.DEFAULT, RTSLevel.DEFAULT]
const ORDERS := ["展开基地，建造一座兵营", "采集 60 原石", "抵御 2 波进攻，消灭 6 名敌军", "摧毁一座敌方设施", "摧毁两座敌方设施并肃清敌军", "三名地面干员在中心坚守 30 秒"]
const BRIEFS := ["搭建第一处前进营地。按 B 选择陆行舰，D 展开，按 1 在空地建造兵营。", "救援队缺少燃料。展开基地后按 L 派出后勤自动采矿，或选择先锋右键晶矿采集；不计击杀奖励。", "掩护撤离车队。敌军会分波抵达，注意保护基地和生产线。", "绕过污染核心，沿南北通路突袭红方兵营或重工厂。", "清除残存武装。先摧毁生产线，再追击剩余敌人。", "沿中央矿带抵达灾变点。保持三名地面干员在中心 8 米内，撤离会重置进度。"]
const XP := [100,130,160,200,250,320]

static func path(index: int) -> String:
	return "res://data/maps/%s.json" % MAPS[index]

static func reward(index: int, first: bool) -> Dictionary:
	return {"xp":XP[index] if first else 40+index*8, "ori_chip":2+index, "combat_record":2+index,
		"skill_book":1+int(index>=3), "lmd":300+index*100, "parts":1+int(index>=2)}
