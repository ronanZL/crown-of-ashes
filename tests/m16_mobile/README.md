# M16 E24 移动显示回归

在仓库根目录用 PowerShell 运行。每个用例独立保存设置与战役进度。实窗运行时保持窗口前台，截图及日志保留在输出的临时目录。

```powershell
$g = 'D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
$base = Join-Path $env:TEMP ("coa-e24-" + [guid]::NewGuid())
$old = $env:APPDATA,$env:LOCALAPPDATA,$env:TEMP,$env:TMP
try {
    $env:TEMP = $env:TMP = $base
    foreach ($mode in 'headless','window') {
        foreach ($suite in 'import','m16_mobile','mobile','m13_touch','m14_screen','m15_platform','android_bridge','remap','m15_forecast') {
            if ($mode -eq 'window' -and $suite -in 'import','android_bridge','remap','m15_forecast') { continue }
            $path = Join-Path $base "$mode-$suite"
            $env:APPDATA = "$path\app"
            $env:LOCALAPPDATA = "$path\local"
            New-Item -ItemType Directory -Force -Path $env:APPDATA,$env:LOCALAPPDATA | Out-Null
            $opts = if ($mode -eq 'window') { '--resolution','1280x720' } else { '--headless' }
            $opts = @($opts)
            if ($suite -eq 'import') {
                $opts += '--import'
            } else {
                $opts += '--script',"../tests/$suite/check.gd"
                if ($suite -in 'm13_touch','m15_platform','m16_mobile') { $opts += '--','--mobile','--test-settings' }
            }
            & $g --path game @opts *> "$path\test.log"
            if ($LASTEXITCODE -ne 0 -or (Select-String -Quiet -Path "$path\test.log" -Pattern 'ERROR:')) { throw "$path\test.log" }
        }
    }
} finally {
    $env:APPDATA,$env:LOCALAPPDATA,$env:TEMP,$env:TMP = $old
    Write-Output $base
}
```

## 接口和验看

- 保留 Display.attach、preferences、configure 和 secondary_touch。默认单屏。开启双屏时支持水平、竖直折痕。下一份硬件快照到达前按原视口等比坐标换算，横竖切换暂按顺时针 90° 映射。设备应重新提交实际 safe、hinge。断开调用 configure()，不要复用旧 generation。
- 下屏只读 hud.view.recent，数组按时间追加，最新在末尾。每项含 turn、side、text、cell、n，坐标从 1 显示，负值省略。敌方显示最近六项，交战显示最近三项和随接触帧揭示的本次打击，我方空闲显示最近四项。按住加速通过 Navigation 的空格事件，松手、取消、断连均释放。
- hud.view.forecast_detail 为真时下屏共用 intel/forecast.gd，为假时显示简表。M15 缺省使用详情。切换命令由公共 HUD 通过 active、buttons 和 choose 提供。切换布局不结算战斗。
- 专项在 M15 上注入 recent 和 forecast_detail 样例，实际进入演武预测、交战和敌方回合。检查 m16_simple、m16_forecast、m16_duel、m16_enemy、m16_idle 五张 960×540 副屏 PNG，以及 m16_fold 和 coa_m15_platform_fold 两张 450×800 窗口 PNG。后者包含换装差量与上下分区操作。
- 验证环境为 Windows Compatibility 实窗及 headless。副屏为真实渲染的 SubViewport，折痕、外接屏、手柄、Android 数据包与生命周期以事件模拟。未测试物理双屏、折叠设备、实体手柄或 Android 真机。公共场景集成后需复验实际记录与详情开关。
