# 舰桥与舰内基建

运行 `project.godot`，片头结束进入舰桥。舰桥、装备库、宿舍、制造站和发电站是实时三维场景。右键拖动观察，滚轮缩放，中键复位。场景中不陈列干员，干员档案仍可查看角色。首页不使用全屏场景图片。

- 全息桌和「地图」打开战役地图；舱门进入基建，右侧控制台进入指挥官专精。顶部 F8 / F10 / F11 / F12 对应作战终端、菜单、本次运行的最近六条消息、帮助。右上方显示已有龙门币，点击进入仓库。
- 首页底栏或基建底栏都能进装备库。三个泊位使用已有战斗模型，只展示，不生产，不消耗人口；生产仍在对局内进行。
- 在基建中选择宿舍或发电站，点右上「生产管理」打开设施升级和一键收取。发电站收起面板时显示世界坐标投影的设备标注。Esc 关闭弹窗或回舰桥。

制造站展示三条并行产线（源石芯片、精密零件、技巧概要），共用原有的十分钟生产周期，点击每行可确认升级。精密零件和技巧概要也可在「全舰」总览中升级，无需单独舱室。原有生产等级与离线产出保留，不影响对局内重工厂。

## 修改与验证

`bridge.gd` 路由，`bridge_home.gd` 处理两个页面的导航和管理面板，`ship_stage.gd` 管理相机并装载各舱室。`scripts/art/` 下的 `command_deck.gd`、`armory_deck.gd`、`dorm_deck.gd`、`fabrication_deck.gd`、`power_deck.gd` 负责独立的模型、灯光和动效。动态屏幕使用 `telemetry.gdshader`，全息仪为 `deck_projection.gd` 中的立体几何体。

已包含 GLB，正常运行不需要 Python。要重新生成模型，需 NumPy，依次在项目根目录运行 `python3 tools/city/bridge.py`、`python3 tools/city/armory.py`、`python3 tools/city/dorm_deck.py`、`python3 tools/city/fabrication.py`、`python3 tools/city/power_deck.py`。共享 `assets/city/` 中的材质图集。修改模型后先运行 `godot --headless --editor --import` 再启动游戏。

界面验证：在临时副本中将 `project.godot` 的 `config/name` 改为 `PlayCheck` 开头的全新名称，确认未自定义共享存档路径，再运行 `godot --fixed-fps 60 --resolution 1280x720 --script tests/bridge_smoke.gd`。测试会实际使用资源升级宿舍并模拟收取，不能对玩家存档执行。
