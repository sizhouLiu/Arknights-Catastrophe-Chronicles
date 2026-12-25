extends "res://tests/battle_smoke.gd"
func _run():
 game=load("res://scenes/main.tscn").instantiate(); game.enemy_ai_enabled=false; game.level=RTSLevel.blank(Vector2i(48,36)); root.add_child(game); await _frames(8)
 var hq: RTSFacility=game.headquarters
 _check(hq.definition.footprint==Vector2i(4,4),"HQ 4x4 definition")
 _check(hq.model.has_method("set_deployed") and hq.model.get_node("Kestrel_07")!=null,"Kestrel rig loaded")
 var grid:RTSGridMap=game.grid_map
 var center=grid.cell_to_world(Vector2i(8,10)); hq.position=center
 _check(hq.deploy(Vector2i(6,8)),"HQ deploy")
 _check(grid.is_occupied(Vector2i(9,11)) and not grid.is_occupied(Vector2i(10,12)),"HQ occupies 4x4")
 hq.pack(); await _frames(2); _check(hq.mobile,"HQ packs")
 game.resources=100
 var trade=game._new_site(load("res://data/buildings/trading_post.tres")); _check(trade.deploy(Vector2i(20,20)),"Trade deploy")
 game.active_site=trade; game._facility_action(&"convert",0); _check(game.resources==90 and game.lungmen_coins==350,"Trade conversion")
 var man=game._new_site(load("res://data/buildings/manufactory.tres")); _check(man.deploy(Vector2i(24,20)),"Manufactory deploy")
 game.active_site=man; game._facility_action(&"manufacture",0); _check(game.research_points==1,"Manufacturing research")
 game.active_site=trade; game._facility_action(&"upgrade",0); _check(trade.level==2,"Trade post upgrade")
 var recruitment=game._new_site(load("res://data/buildings/recruitment_center.tres")); _check(recruitment.deploy(Vector2i(28,20)),"Recruitment center deploy")
 game.active_site=recruitment; game._facility_action(&"choose",0); _check(recruitment.jobs.size()==1,"Elite operator recruitment")
 var barr=game._new_site(load("res://data/buildings/barracks.tres")); _check(barr.definition.footprint==Vector2i(3,3),"Barracks 3x3 definition")
 print("Base economy smoke: %d checks, %d failures"%[checks,failures]); quit(1 if failures else 0)
