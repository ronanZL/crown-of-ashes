# M16 演武与交战复现

在仓库根目录开独立 PowerShell 进程运行。临时目录收集导入日志、测试日志、存档和截图。测试使用 Compatibility 和 Dummy 音频驱动。

```powershell
$base=Join-Path ([IO.Path]::GetTempPath()) "coa16_duel_$PID"
$env:APPDATA="$base\roam"; $env:LOCALAPPDATA="$base\local"; $env:TEMP="$base\temp"; $env:TMP=$env:TEMP
New-Item -ItemType Directory -Force $env:APPDATA,$env:LOCALAPPDATA,$env:TEMP | Out-Null
$g='D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
function Invoke-Check($label,$arguments) {
 & $g --path game --audio-driver Dummy @arguments *> "$base\$label.log"
 $code=$LASTEXITCODE
 if ($code -ne 0 -or (Select-String -Path "$base\$label.log" -Pattern "ERROR:")) { throw "$label exit $code" }
 Get-Content -Encoding utf8 "$base\$label.log" | Select-String 'ERROR|WARNING|_OK|at: GDScript' | Select-Object -First 15
}

Invoke-Check import @('--headless','--import')
foreach($file in 'm13_duel/sample','m15_duel/check','integration/impact','m16_duel/check'){
 $tag=$file.Split('/')[0]
 Invoke-Check "$tag-h" @('--headless','--script',"../tests/$file.gd")
 Invoke-Check "$tag-w" @('--windowed','--script',"../tests/$file.gd")
}
Write-Output $base
```

检查 M16_DUEL_OK、STAGE_OK、M15_DUEL_OK、IMPACT_OK。实窗额外采集 `roam\Godot\app_userdata\Crown of Ashes\m16-*.png` 共 43 张。cell、entry 和 exit 检查棋盘交接。每类武器各看 load、swing、hit 和 return。tier1–3 与 reaction1–3 对应不同特写及协防、耐久耗尽、击倒。protect0–1 覆盖快速、减弱晃动下的代承和救援，后者还注入显式武器损坏。M13 与 M15 另覆盖骑乘、不同职业、闪避、格挡、自然结束、跳过与反击。

## 接入

- 沿用 `set_stage(chapter, route)`、`play(board, a, b, events, fast, showcase, participants)`、`skip()`、`impact(kind, critical)`、`interrupted` 和 `finished`。协攻、代承时传全体参与者。调用方继续隐藏原格双方并负责 HP、耐久及战后去向。演出只读单位和事件，不消耗随机数，不宣告永久死亡。
- 常速普通命中依剑、枪、斧、弓、拳、魔、杖、龙息顺序停顿 75、95、145、90、60、115、45、175 毫秒。落空无停顿。仅命中暴击读取可选整数 `crit_tier`（1–3）。缺省按普通、标志角色或专武、首领或觉醒分级。特写时长分别为 0.92、1.08、1.24 秒，额外停顿 120、155、190 毫秒，等级不改变伤害。
- 读取 `guard_id`、`prevented`、`covered`、`save_id`。伤害为零时显示格挡。可选布尔 `weapon_broken` 明示出手者武器损坏。零耐久及未提交的 `cost`、同一出手者的 `art_fee` 耗尽耐久只提示耐久耗尽，不移除武器。多击在演出内累计费用。
- 从现有棋盘 `_view.rows` 取两侧原格地形。天气依次读取视图 weather、flags.spell_field.weather、单位 battle.weather，再使用地图章节与路线雪景。无地图视图时省略格子装饰。减弱晃动时固定天气前景。测试为定时采样，未覆盖全部角色与坐骑组合、整包或战后分支。
