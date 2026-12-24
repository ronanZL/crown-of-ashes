# M16 地图与镜头

在仓库根目录的独立 PowerShell 中运行。临时存档和截图都在本次生成的目录内，窗口模式使用项目默认 1280×720。导入可能重写资源的 .import 换行，勿提交这些改动。

```powershell
$engine = 'D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
$base = Join-Path $env:TEMP ("m16-camera-" + [guid]::NewGuid())
$env:APPDATA = "$base\roaming"
$env:LOCALAPPDATA = "$base\local"
$env:TEMP = "$base\tmp"
$env:TMP = $env:TEMP
New-Item -ItemType Directory -Path $env:APPDATA,$env:LOCALAPPDATA,$env:TEMP | Out-Null
function Invoke-BoardCheck {
    $log = & $engine --path game @args 2>&1
    $exitCode = $LASTEXITCODE
    $log
    if ($exitCode -ne 0 -or ($log -match 'ERROR:')) { throw "Godot 检查失败 $exitCode" }
}
Invoke-BoardCheck --headless --import
foreach ($test in 'm16_camera/check','map/test_board','m13_board/check','m15_cursor/check','perf/grid') {
    Invoke-BoardCheck --headless --script "../tests/$test.gd"
    Invoke-BoardCheck --script "../tests/$test.gd"
}
foreach ($test in 'm15_threat/check','integration/handheld','integration/orders') {
    Invoke-BoardCheck --headless --script "../tests/$test.gd"
}
Write-Output "$env:TEMP\m16-camera.png"
```

专项预期输出 `M16 camera failures=0`。截图中左侧剑士右下角有确认勾，骑士左上角有治疗十字，金色路径终点左下角有致命骷髅。紫红威胁区按一、二、三道斜纹分级。自动验证三类反馈前后的脸部像素，验证镜头变换、边界、减动、亚像素平移、选格与移动动画。

## 主控接线

Board 父容器放在 bounds.position，dims 为格数 Vector2。地图尺寸和视区变更后通过 refresh 传入 rows 与 bounds。保留原有 walking_at、feedback、refresh 等接口。

- camera_zoom(level, anchor, bounds, dims) 接收全局像素锚点。0 适配全图，1 和 2 使用高于适配倍率的前两个整数倍率。
- camera_pan(offset, bounds, dims) 接收局部像素绝对偏移。拖动、切换章节和全览时调用，取消跟随并限制边界。
- camera_follow(cell, reduced=false) 接收连续格坐标，接入 walking_at 或键盘选格。距边沿 2.25 格或视区 32% 以内开始跟随，取较小值。减动立即定位。
- camera_observe(axis, delta) 每帧传入经过死区处理的右摇杆向量和秒数。满幅每秒九格，松手保持位置，下一次主动选格恢复跟随。
- camera_changed() 无参数，实际像素位置或倍率变化时同步背景、HUD 的 board_pos 和 tile_size。换章仅更换地形时仍需刷新背景。
- view.risk.lethal 标示路径末端或所选单位原位，可选 view.lethal_cells 为额外格坐标数组。地图不推演伤害。
