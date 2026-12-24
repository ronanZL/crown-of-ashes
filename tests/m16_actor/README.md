# M16 地图角色复现

从工作树根目录启动单独的 PowerShell。使用 Godot Standard 4.8，实窗需要 Compatibility 可用的桌面。已提交图集可直接导入。如需重烘，先用带 Pillow 13 的 Python 运行 `python tools/art/vanguard/bake.py`，沿用立绘脚本中的角色顺序和配色。

```powershell
$dir = Join-Path $env:TEMP ("m16-actor-" + [guid]::NewGuid())
$env:APPDATA = "$dir\Roaming"
$env:LOCALAPPDATA = "$dir\Local"
$env:TEMP = "$dir\Temp"
$env:TMP = $env:TEMP
New-Item -ItemType Directory -Force $env:APPDATA,$env:LOCALAPPDATA,$env:TEMP | Out-Null
$godot = 'D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
function Invoke-ActorCheck($label,$options) {
    $log = "$dir\$label.log"
    & $godot --path game @options *> $log
    $exitCode = $LASTEXITCODE
    Get-Content $log -Tail 4
    if ($exitCode -ne 0 -or (Select-String -Path $log -Pattern 'ERROR|FAILED|WARNING:')) {
        throw "$label exit=$exitCode $log"
    }
}
Invoke-ActorCheck import @('--headless','--import')
foreach ($test in 'm16_actor/check','m15_actors/check','vanguard/preview','m13_board/check','map/test_board') {
    $name = $test.Split('/')[0]
    $script = "$pwd\tests\$test.gd"
    Invoke-ActorCheck "$name-head" @('--headless','--script',$script)
    if ($name -in 'm16_actor','m15_actors','vanguard') {
        Invoke-ActorCheck "$name-window" @('--script',$script)
    }
}
$env:TEMP
```

无窗口检查覆盖身份、绘制回调和单位只读性。实窗还按角色区域比较四向帧，待机至少 3 帧，行走、受伤至少 4 帧，减动待机固定。检查日志中 `M16 actor real=true` 与 `failures=0`。

临时目录中 `m16-{idle,walk,hurt}-{0,1,2,3}.png` 的方向依次为右、下、左、上。前 34 格为名册顺序，末 6 格为濒危样本。对照 `m15-actors-board.png` 检查血条和地形，使用 M15 的 80 人批次计时核对绘制开销。截图、日志与临时用户目录均在工作树外。

调用保留 `Actors.draw(canvas, art, unit, center, pose, phase, facing, view)`。沿用 `view.reduced` 与单位生命值，无需额外时钟或状态。图集单格仍为 48×40，新增 56–58 行受伤头部与 59–61 行扬起的披风，武器第 10 列为低垂姿势，行列从零计。
