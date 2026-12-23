# RTS 基础层

当前基础层包含四个可独立替换的系统。

- `RTSGridMap` 负责网格坐标、世界坐标、可行走状态、建筑占用和 A* 路径。
- `RTSUnitAgent` 是单位移动组件，调用 `move_to()` 后沿网格路径移动。
- `RTSBuildingPlacement` 负责建筑预览、占地验证和提交放置。
- `RTSMapEditor` 提供运行时地图编辑 API，后续可接编辑器面板或关卡工具。

网格使用 XZ 平面，Y 轴表示高度。建筑占地从 anchor 开始，footprint 以格子为单位。当前路径系统是 2D 网格 A*，适合 Game Jam 的平面战场。
