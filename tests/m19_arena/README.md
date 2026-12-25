# M19-A 演武场步剑回归

从主菜单进入演武场，保留默认的「随武器」和剑。将「骑乘」切到「步战」，此时艾德里安持晨誓。连续按「步剑换人」依次切到罗兰（守誓者）、凯尔（铁剑）、艾德里安。按「开始试演」播放，切人保留片段和慢动作。键盘或手柄用方向键移动，回车或 A 确认。副屏使用相同按钮。

在艾德里安处按「角色」固定王子，即可使用「王子步剑」切换旧版、剪影等。再按「角色」切到艾琳娜，即可重新使用「步剑换人」。常规「角色」仍按原九人顺序循环，罗兰之后回到「随武器」。凯尔通过步剑快捷键进入，也可以改用其他武器或坐骑。

在仓库根目录运行 PowerShell，使用 Godot 4.8 Standard。

```powershell
$env:APPDATA = "$PWD\builds\m19-appdata"
$env:LOCALAPPDATA = "$env:APPDATA\local"
New-Item -Force -ItemType Directory $env:LOCALAPPDATA | Out-Null
$godot = "D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe"
& $godot --headless --path game --import
foreach ($test in 'm19_arena','m17_arena','m18_theatre','m18c','m18d','m18b_finish') {
    & $godot --headless --fixed-fps 60 --path game --script "../tests/$test/check.gd"
    if ($LASTEXITCODE) { throw $test }
}
& $godot --windowed --resolution 1280x720 --path game --script ../tests/m19_arena/check.gd
```

检查退出码 0、日志无 ERROR、新专项输出 `M19_ARENA failures=0`。按项目回归脚本固定 60 帧，避免成长测试按帧等待时过早断言。实窗截图在隔离目录的 `Godot/app_userdata/Crown of Ashes/m19-{menu,panel}.png`。键鼠、手柄和副屏触摸均为事件模拟。专项检查试演传入的新版档位，罗兰、凯尔的实际新版图集和动作需在主控整合后验收。
