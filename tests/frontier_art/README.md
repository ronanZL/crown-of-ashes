# 边境战场与角色图集

在仓库根目录用 Python 3.12、Pillow 13.0.0 和 Godot 4.8 复核。

```powershell
python tools/art/frontier/bake.py
$godot = 'D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
& $godot --headless --path game --import
& $godot --headless --path game --script ../tests/frontier_art/verify.gd
& $godot --path game --script ../tests/frontier_art/verify.gd
```

窗口验证在本目录 captures 下生成 1280×720 截图，使用独立绘制夹具。0、1 对比断桥前后，2 检查粮车起点和终点，3 检查守点和城门。4–6 按章节展示左右队伍特写，7 按左列 06–20、右列 21–34 展示全部 348 帧，右下角另画反向 06 作为镜像像素对照。截图中的站位与对手仅供检查，不代表关卡部署。

从 res://assets/frontier/atlas.gd 调用 field(rows)、backdrop(index)、draw_actor(canvas, unit, center, pose, phase)。未命中时按 null 或 false 回退到既有资源。战场使用 32 像素逻辑格。角色按 sprite 选行，队伍 0 朝右，其余朝左，调用方无需再反转。每帧 48×40 含武器留边，脚底在中心下方约 11 像素。特写中以四倍角色比例绘至 640×360 画布时取中心 y=232。

actors.py 的 CAST 每行依次指定发色、服色、饰色、头部样式、武器和坐骑，按 ID 从 06 排列。使用初职固定装备，未指定发饰按剪影设计。攻击与受击沿用原有节奏，不读取战斗伤害。地图中的物资车固定表示出发点，进度和事件标识由场景层叠加。第二章侧视图为共用远桥，断桥差异只在俯视图呈现。
