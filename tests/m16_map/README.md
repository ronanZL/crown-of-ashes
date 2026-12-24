# M16 地图复现

在仓库根目录打开独立 PowerShell，使用 Godot 4.8 Standard。以下命令为本轮创建独立用户目录和临时存档，日志和截图均在临时目录。窗口用 Compatibility 和 1280×720，需可用的桌面。

```powershell
$godot = 'D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
$base = Join-Path $env:TEMP "coa-map-$PID"
$env:APPDATA = "$base\roam"
$env:LOCALAPPDATA = "$base\local"
$env:TEMP = "$base\temp"
$env:TMP = $env:TEMP
New-Item -ItemType Directory -Force -Path $env:APPDATA,$env:LOCALAPPDATA,$env:TEMP | Out-Null
function Invoke-MapCheck([string]$name, [string[]]$options) {
    $log = Join-Path $base "$name.log"
    & $godot --path game @options *> $log
    $code = $LASTEXITCODE
    Get-Content $log -Tail 4
    if ($code -ne 0 -or (Select-String -Path $log -Pattern 'ERROR:|SCRIPT ERROR')) { throw $log }
}
Invoke-MapCheck import @('--headless','--import')
Invoke-MapCheck logic @('--headless','--script','../tests/m16_map/check.gd')
Invoke-MapCheck board @('--headless','--script','../tests/m13_board/check.gd')
foreach ($name in 'm16_map','m15_environment','scenery') {
    Invoke-MapCheck $name @('--script',"../tests/$name/check.gd")
}
```

专项应打印 M16_MAP_PASS。覆盖试炼、序章至 19 章、选修 101–108 和 111–116 的六类地形、第九章双线、终章四线、断桥、纵桥、邻墙和行人。窗口模式另比对相邻屋檐、远树与建筑主体的像素。检查 M15_ENVIRONMENT_PASS 和 Scenery checks passed 输出目录中的图像，核对王宫红毯台阶、村屋火苗、桥下投影、雪道脚印、城墙和金港岸影。断桥切换由专项数据断言验证，截图为完整桥面。

保留 scenery.gd 的 floor_fx 与 foreground 调用顺序。地形显示使用 `preload("res://assets/scenery/land.gd").label(tile, chapter, route)`，第九章传 route9，17–19 章传 route，空值默认 A。地形符号无法区分同类法术造物，需额外效果文案时由调用方结合事件状态显示。旧足迹由地形决定，实时行走轨迹仍由棋盘绘制。

图集已提交。如需重建，使用 Python 和 Pillow 13.0.0 执行 `python tools/art/scenery/depth.py` 后重新导入。
