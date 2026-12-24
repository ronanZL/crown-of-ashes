# 第 5–10 章场景接入与复核

从 `res://assets/atlas_world/atlas.gd` 预载，入口均为静态方法。

- `field(rows: Array, chapter: int, route: String = "")` 接收等宽非空字符串行，返回每格 32×32 的整张纹理。地图大小跟随输入。普通地面、树林、墙体、水域、道路、桥面依次用 `.`、`f`、`#`、`r`、`=`、`b`。阻挡格为墙体和水域，通行判定由关卡规则处理。
- `backdrop(chapter: int, route: String = "")` 返回 640×360 的侧视背景，人物脚底约在 y=276。按章节依次为地下牢房、废堡、王宫西门、白榆废墟、9A 北境雪堡或 9B 联邦港口、第 10 章历史白榆城。
- 路线取空串、A 或 B。第 9 章空串默认 A，其他章节两线共用同一主题。未知路线、超出 5–10 的章节、非法地形或不规则数组返回 null。
- 每个主题占 terrain.png 四排，第一排为地面、林地与阻挡物，其余三排依次为道路、水域、桥面。四邻格按上、右、下、左对应 1、2、4、8。路桥连接相邻道路或桥，水岸沿非水非桥格绘制。桥无引道时接相邻可通行陆地。连续四格道路补齐路心。
- 地图按主题和逐行内容缓存，最近使用的八张保留。事件修改行内容后重新调用即可。请勿直接改写返回纹理。地标、开锁目标、撤离点、商船事件、火势进度等由主控叠加。侧景中的船和火是静态装饰。

在仓库根目录使用 Python 3.12、Pillow 13.0.0 和 Godot 4.8。PNG 已随资源提交，运行游戏无需 Python。

```powershell
python tools/art/atlas_world/bake.py
$godot = 'D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
& $godot --headless --path game --import
& $godot --headless --path game --script ../tests/atlas_world/verify.gd
& $godot --path game --script ../tests/atlas_world/verify.gd
```

窗口验证在本目录 captures 下生成 cells、fort、west、ruins、snow、port、elm 七张 1280×720 PNG。左侧以同一份 20×15 夹具比对阻挡、横竖桥与宽路，右侧叠加双方精灵检查脚底高度及对比度。测试还使用 3×3 和单行地图验证可变尺寸与回溯。截图使用既有第 2 章地形改造的夹具，人物和事件位置不代表正式关卡。
