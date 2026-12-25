# M17-E 演武场复现

在仓库根目录用 PowerShell 运行。Godot 4.8 Standard，Windows x64，Compatibility。

```powershell
$env:APPDATA = "$env:TEMP\crown-m17-arena"
$env:LOCALAPPDATA = "$env:APPDATA\local"
New-Item -Force -ItemType Directory $env:LOCALAPPDATA | Out-Null
$godot = "D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe"
& $godot --headless --path game --import
& $godot --headless --path game --script ../tests/m17_arena/check.gd
& $godot --windowed --resolution 1280x720 --path game --script ../tests/m17_arena/check.gd
```

期望退出码为 0，日志没有 ERROR，输出 `M17_ARENA failures=0`。实窗截图在隔离目录的 `Godot/app_userdata/Crown of Ashes/arena-{menu,counter,panel}.png`。专项遍历 8 种武器 × 8 个片段，检查独立演员、随机流、棋盘、倍速、跳过与自然结束，并模拟手柄、鼠标和副屏触摸。可用同样的无头命令运行 `ui/check.gd`、`integration/impact.gd`、`integration/release_controls.gd`、`integration/test_match.gd`、`m14_screen/check.gd`。

主菜单进入演武场。上下选行，左右换栏，回车或 A 确认，Tab 或 Start 跳过，Esc 或 B 返回。点武器直接播放。中栏切换片段，右栏循环选择角色和骑乘，切换半速，按“开始试演”重播。初始按武器匹配角色，依次为艾德里安、艾琳娜、布鲁诺、莉娅、雷欧、诺埃尔、塞西莉亚和露弥娜。选定角色后可跨职业换武器。杖攻击等组合仅供演出，不代表战役判定。

Match 为 HUD 注入同一份 Arena 实例。未注入时独立 HUD 保留旧五项。保留 `demo_<kind>` 和 `Duel.play`，新增 magic、staff、dragon。示例记录由独立阵容生成，不写入存档。播放前用 set 设置 `preview_speed`，收到 finished 后恢复原值。旧播放器没有该属性时，仅临时设置 speed。主控接线后复跑专项即可验证非默认值恢复。
