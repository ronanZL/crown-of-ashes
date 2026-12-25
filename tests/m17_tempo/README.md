# M17 战斗节奏与暴击特写

在仓库根目录用独立 PowerShell 窗口运行。验证使用 Godot Standard 4.8 Windows x64 Compatibility。

```powershell
$env:APPDATA = Join-Path $env:TEMP 'm17-tempo-data'
New-Item -ItemType Directory -Force $env:APPDATA
$godot = 'D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
& $godot --headless --path game --import
& $godot --headless --path game --fixed-fps 60 --script ../tests/m17_tempo/check.gd
& $godot --windowed --path game --fixed-fps 60 --script ../tests/m17_tempo/check.gd
& $godot --headless --path game --fixed-fps 60 --script ../tests/m16_duel/check.gd
& $godot --headless --path game --fixed-fps 60 --script ../tests/integration/impact.gd
```

每条退出码应为 0，无 ERROR。专项两次均输出 M17_TEMPO_OK，旧回归分别输出 M16_DUEL_OK 和 IMPACT_OK。专项用 Duel 子类覆写 critical_cue，直接调用 Cutin.draw(self,beat,attacker,u)，无需修改生产场景。主线需在 duel.gd 预加载 res://battle/duel/cutin.gd 并做同样调用。特写读取 elapsed、reduced、puppet 及角色数据。

实窗在打印出的 user 目录保存 23 张 tempo-*.png。0、1、2 分别为王子、罗兰、艾琳娜，3、5、8 为斧兵、弓兵、守将。核对发梢、盔羽、左右朝向与血条。2、5 启用减动，比较特写进度 50% 与 73% 中央区域的像素。axe、bow、fist 三组依次取落空、追击终结定帧、解冻后 75 毫秒。截图为定点采样。

普通命中沿用八类武器停顿基准。暴击分级加 85、110、135 毫秒。主控在展示事件副本写入布尔值 finishing，缺省为 false。命中且终结时额外停 100 毫秒，暴击终结额外停 65 毫秒。落空无命中停顿、无特写。专项检查八类武器的连击、反击、终结、落空和相位单调性。
