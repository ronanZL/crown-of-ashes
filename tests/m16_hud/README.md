# M16 战场菜单与交战预测

在工作树根目录的新 PowerShell 进程运行。测试沿用序章集成场景和 M15 的字体、边界、只读探针。窗口模式会将 selected、touch、summary、detail 四张截图写到隔离的 TEMP。

```powershell
$base = Join-Path $env:TEMP ("coa-m16-hud-" + [guid]::NewGuid())
$env:APPDATA = "$base\roam"
$env:LOCALAPPDATA = "$base\local"
$env:TEMP = "$base\tmp"
$env:TMP = $env:TEMP
New-Item -ItemType Directory -Force -Path $env:APPDATA,$env:LOCALAPPDATA,$env:TEMP
$godot = 'D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
function Invoke-HudTest([string]$name,[string[]]$params) {
    $log = "$base\$name.log"
    & $godot --path game --audio-driver Dummy @params *> $log
    if ($LASTEXITCODE -ne 0 -or (Select-String -Path $log -Pattern 'ERROR:|WARNING:')) {
        Get-Content $log
        throw $name
    }
    Get-Content $log -Tail 2
}
Invoke-HudTest import @('--headless','--import')
$check = "$pwd\tests\m16_hud\check.gd"
Invoke-HudTest hud @('--headless','--script',$check)
Invoke-HudTest window @('--script',$check)
foreach ($suite in 'm15_forecast/check','integration/m15_orders','integration/handheld','integration/controls','integration/branches') {
    Invoke-HudTest ($suite.Replace('/','-')) @('--headless','--script',"$pwd/tests/$suite.gd")
}
Invoke-HudTest platform @('--script',"$pwd\tests\m15_platform\check.gd",'--','--mobile','--test-settings')
```

专项两次均应打印 `M16_HUD_OK`。序章将先锋放到 (7,4)，王子走至 (7,3)，点先锋再切下一把武器。检查移动后菜单避开敌军与平民，触控行高增大，指针跟随焦点。换装后立即更新数值，血条在 0.16 秒内显示橙色损失，减少动态时直接显示终值。等伤双击用乘号，不同伤害逐击相加。敌军使用现有兵种像素图。

战场默认简版。主控在预测模式用手柄 inspect 或键盘 wait（均默认 X）切换 `view.forecast_detail` 并刷新 HUD。专项直接传布尔值验证详情、攻击区和动画时间，不模拟尚未接入的公共按键。单独调用 `Forecast.draw` 未传该字段时保持 M15 详版。竖屏仍采样原 530×316 区域。
