# 明日方舟：天灾战纪

![明日方舟：天灾战纪 Logo](assets/logo.png)

**Arknights: Catastrophe Chronicles** 是一个受《明日方舟》世界观启发的 3D RTS Game Jam 项目。

项目目标是在一个月内完成一个短流程、可重复游玩的战术战斗原型。玩家将在天灾影响下的战场中指挥单位，完成资源争夺、阵地推进和战斗目标。

## 项目状态

项目目前处于早期开发阶段。

- 引擎：Godot 4
- 类型：3D 即时战略（RTS）
- 开发形式：三人 Game Jam 团队
- 目标平台：macOS、Windows
- 当前版本：Prototype

## 计划中的核心玩法

- 单位选择与框选
- 地面移动和基础寻路
- 小规模编队战斗
- 不同单位类型之间的克制关系
- 简单资源或据点目标
- 5 分钟左右的一局战斗

## 开发原则

Game Jam 版本优先保证完整体验。我们会先完成一张小型地图、少量单位和一个清晰的胜利条件，再逐步补充美术、特效和音效。

## 本地运行

1. 安装 [Godot 4](https://godotengine.org/download/)
2. 克隆本仓库

   ```bash
   git clone https://github.com/sizhouLiu/Arknights-Catastrophe-Chronicles.git
   cd Arknights-Catastrophe-Chronicles
   ```

3. 使用 Godot Project Manager 导入项目
4. 运行项目主场景

当前仓库正在搭建项目骨架，Godot 工程文件会随着原型开发加入。

## RTS 基础代码

仓库已经包含第一版通用 RTS 底层代码，位于 `scripts/rts/`。

- `grid_map.gd` 提供 XZ 平面网格、建筑占用和 A* 寻路
- `unit_agent.gd` 提供单位移动组件
- `building_placement.gd` 提供建筑预览、占地验证和放置
- `map_editor.gd` 提供运行时地图绘制和布局导出接口
- `building_definition.gd` 和 `rts_world.gd` 提供资源定义与系统入口

详细接入说明见 [`docs/rts-foundation.md`](docs/rts-foundation.md)。

## 协作方式

- `main` 分支保持可运行状态
- 每项功能使用独立分支，例如 `feature/unit-selection`
- 完成功能后通过 Pull Request 合并
- 大型二进制资产使用 Git LFS
- 避免多人同时编辑同一个大型 Godot 场景文件

## 目录约定

```text
assets/       美术、音频和其他资源
scenes/       Godot 场景
scripts/      GDScript 脚本
docs/         设计文档和开发记录
```

## 同人作品声明

本项目是非官方同人 Game Jam 项目，与鹰角网络及《明日方舟》官方没有关联。项目中的《明日方舟》相关名称、设定和标识归其各自权利人所有。

本仓库中的原创代码和原创素材仅用于本项目。第三方资产会在加入项目时单独记录来源和授权信息。

## 贡献

目前项目由 Game Jam 团队内部开发。后续如果开放外部协作，会在这里补充贡献指南。

