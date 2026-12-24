# M13 战斗演出验证

在仓库根目录使用 PowerShell 运行。实窗检查使用原始 1280×720 视口。隔离的用户目录同时保存演武场截图和动作抽样图。已提交 PNG 和导入元数据，只在改画稿时需要 Python 3、Pillow 和 `python tools/art/stage/bake.py`。

```powershell
$env:APPDATA = Join-Path $env:TEMP 'coa13_stage'
New-Item -ItemType Directory -Force $env:APPDATA | Out-Null
$g = 'D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
& $g --headless --path game --import
foreach ($test in '../tests/integration/impact.gd','../tests/m13_duel/sample.gd') {
    & $g --headless --path game --script $test
    & $g --windowed --audio-driver Dummy --path game --script $test
}
```

检查退出码 0、无 ERROR、原演武场输出 `IMPACT_OK`、抽样输出 `STAGE_OK`。实窗图在 `$env:APPDATA\Godot\app_userdata\Crown of Ashes` 下，以 trial- 和 stage- 开头。

- 沿用 `Duel.play(board, a, b, events, fast, showcase, participants)`、`set_stage`、`skip`、`reduced` 和原有信号。事件与单位只读，HP 仍由调用方结算。无需场景改线。
- 战斗骨架按 sprite、role、kind、mount 和 mounted 选用角色、护具、武器与坐骑。地图图块只用于格子交接。冲刺与出招可同时播放，定帧由 Rhythm 控制。待机、冲刺、普攻、暴击、闪避、格挡、受击、归位、战败依次使用 8、8、16、30、8、6、8、8、14 帧。
- 无头检查帧索引、图集映射、演出事件顺序、跳过、自然结束和数据不变。实窗额外按栏位比较每组动作的画面哈希。步战和骑乘各一组，骑乘将八种武器与八种坐骑一一配对，未遍历所有组合。测试使用静音驱动，未检查听感、移动设备帧率、整包或全章节流程。
