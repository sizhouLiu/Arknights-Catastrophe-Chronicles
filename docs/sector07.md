# 切尔诺伯格·第七区

运行主场景后，按 **F4** 暂停对战，隐藏界面。左右方向键或空格在出生街区、破损住宅和基地车之间切换。F4 或 Esc 返回对战。要看双侧平台，先按 B 选中基地车，停车后按 D 展开，约一秒后进入近景。

## 关卡和资产

[第七区地图](../data/maps/切尔诺伯格·第七区.json)沿用碎岩盆地的 96×72 地形、58 条坡道边和 22 个矿点。第七区的障碍用住宅、供热站、巴士、门岗、管廊和路障填充。编辑器修改障碍后按 F6，模型会按可用面积和高度重新分配。斑马线、车辙和焦痕烘在路面遮罩里，移动障碍不会重新绘制道路。战场可通行性由地形和占地决定，电线、碎石和侵蚀物只参与渲染。

- [工业建筑](../assets/city/industrial.glb)包含可采集的 Shard。先锋采完矿后，该矿簇随资源节点消失。
- [破损建筑](../assets/city/ruins.glb)中的 Rift 有断裂楼板、楼内源石和钢筋。Fracture 可单独放在屋顶或墙体。黑红色建筑侵蚀物不参与采集。
- [陆行舰](../assets/city/landship.glb)按用户提供的外观和[陆行舰资料](https://arknights.wiki.gg/wiki/Rhodes_Island_%28landship%29)设计。Landship 是舰体，Sensor 是预警探头，Outrigger 在部署时镜像实例化到两侧。舰首朝局部负 X 轴。运行时统一缩放为 0.537，展开占 3×3 格。行军沿用原基地车寻路半径，窄道可能出现履带或舰首穿模。
- [干员套件](../assets/city/crew.glb)包含七种职业、敌军和共用腿部。由 [crew.gd](../scripts/art/crew.gd) 组装，使用分段漫反射、轮廓光、金属度与粗糙度。行走采用两腿摆动，模型没有绑定完整骨骼。
- [街区组装脚本](../scripts/art/district.gd)按区域批量实例化模型。烟尘、环境雾、表面风化、角色着色和调色由 Godot 运行时完成。Blender 工作文件用于编辑各个模块，不能直接还原运行时光照。

## 材质和来源

共享图集 paint、normal 和 orm 为 2048×2048。保留 GLB 文件旁边的这三张 PNG，供 Godot 和 Blender 导入外部纹理。sector07.jpg 是路面的三通道遮罩，依次控制碎石、残存标线与积灰明暗。带 _nr 后缀的图片用红绿存切线空间法线 XY，蓝色存粗糙度。

扫描材质取自 Poly Haven 的 [CC0 资源库](https://polyhaven.com/license)，已重打包到仓库。使用了 [Asphalt 02](https://polyhaven.com/a/asphalt_02)、[Concrete Debris](https://polyhaven.com/a/concrete_debris)、[Dirty Concrete](https://polyhaven.com/a/dirty_concrete)、[Cracked Concrete Wall](https://polyhaven.com/a/cracked_concrete_wall)、[Metal Plate 02](https://polyhaven.com/a/metal_plate_02)。其余标线、区号及板件图集由脚本生成。参考图未作为运行时贴图。

## 重新生成

日常运行无需 Python 或 Blender。重建资源时从仓库根目录执行以下命令。使用 Python 3.12、NumPy、Pillow 和 SciPy。字体默认读取 macOS 的 DIN Condensed Bold，可设置 ACC_FONT 指向本机支持西里尔字母的字体文件。surfaces.py 会将缺少的扫描图下载到指定缓存目录。streets.py 会覆盖第七区内置地图和路面遮罩，手调版本请先在编辑器另存。

```sh
python3 tools/city/paint.py
python3 tools/city/surfaces.py /tmp/sector07-materials
python3 tools/city/streets.py
python3 tools/city/district.py
python3 tools/city/ruins.py
python3 tools/city/landship.py
python3 tools/city/operators.py
blender -b --factory-startup --python-exit-code 1 --python tools/city/workbench.py -- /tmp/Sector07.blend
godot --headless --editor --quit
godot --headless --fixed-fps 60 --script tests/district_smoke.gd
```
