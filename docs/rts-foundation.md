# RTS 基础层

地图和单位使用下列基础组件。

- `RTSGridMap` 负责网格坐标、世界坐标、可行走状态、建筑占用和 A* 路径。
- `RTSTerrain` 生成高低地网格，地面移动、鼠标拾取和迷雾共用同一曲面。高地比低地高 1.25 个世界单位。
- `RTSUnitAgent` 是单位移动组件，调用 `move_to()` 后保存世界坐标目标。空地直行，遇到障碍则用 `travel_path()` 沿 A* 路线合并可直达的路段，保留坡道入口和出口。建筑占用变化时会重新寻路。
- `RTSFormation` 分别为地面与空中单位分配站位。紧凑小队短距离移动时保留相对位置，长距离移动时按碰撞半径排列，再交换站位以减少交叉。
- `RTSUnitSpacing` 负责局部绕行、碰撞分离和让路后的回位。单位可以共享一格地形，中心间距由碰撞半径决定。
- `RTSBuildingPlacement` 负责建筑预览、占地验证和提交放置。
- `RTSMapEditor` 保留单独绘制网格通行性的接口。
- `RTSLevel` 提供对战和编辑器共用的关卡文档，包含地形、晶矿和部署位置。参见[关卡编辑器](map-editor.md)。

网格使用 XZ 平面，Y 轴表示高度。建筑占地从 anchor 开始，footprint 以格子为单位。平地地图使用 AStarGrid2D。有高地的地图使用 AStar2D 显式连接相邻格，只在指定坡道跨越高度差。编辑器连通性检查、运行时寻路和单位避让都遵守同一边界规则。


## 基地经济与 Kestrel 基地车

`RTSFacility` 的 HQ 使用 `scripts/art/kestrel_hq.gd` 加载 `assets/city/kestrel_07.glb`。源模型的车体、履带、甲板、液压机构和起重臂保持为独立网格，展开/收起通过可逆 Tween 驱动，移动时履带部件做轻微滚动反馈。HQ 的逻辑占地是 4×4，普通兵营是 3×3。

`early_prototype.gd` 将资源拆为原石、龙门币和研发点。原石用于放置建筑，贸易处负责原石到龙门币的转换，制造站生成研发点，生产和设施升级消费龙门币。宿舍提供额外干员容量，招募中心引用 `data/operators/elite_*.tres` 中的精英模板。新建筑的行为由 `RTSBuildingDefinition.category` 和转换字段驱动，便于继续增加 Game Jam 设施。
