# M16 角色档案与逐级履历

在仓库根目录启动新的 PowerShell，使用 Godot Standard 4.8。以下命令将用户数据、日志和窗口截图放在临时目录。专项测试另用按进程隔离的存档子目录，成功后移除该测试存档。

```powershell
$base = Join-Path $env:TEMP ("m16-ui-" + [guid]::NewGuid().ToString())
$env:APPDATA = "$base\Roam"
$env:LOCALAPPDATA = "$base\Local"
New-Item -ItemType Directory -Force $env:APPDATA,$env:LOCALAPPDATA | Out-Null
$godot = 'D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
& $godot --headless --path game --import *> "$base\import.log"
if ($LASTEXITCODE -ne 0 -or (Select-String 'ERROR' "$base\import.log")) { throw '导入失败' }
foreach ($test in 'm16_ui/check','m15_status/check','m15_growth/check','progression/test_growth','memory/test_chronicle','careers/test_careers','camp/state','gear/equipment') {
    $log = Join-Path $base ($test.Replace('/','-')+'.log')
    & $godot --headless --path game --quit-after 450 --script "../tests/$test.gd" *> $log
    if ($LASTEXITCODE -ne 0 -or (Select-String 'ERROR|Assertion failed' $log)) { throw $log }
    Get-Content $log -Tail 2
}
& $godot --windowed --audio-driver Dummy --path game --quit-after 450 --script ../tests/m16_ui/check.gd
& $godot --windowed --audio-driver Dummy --path game --quit-after 450 --script ../tests/m15_growth/check.gd -- --shots
```

检查专项输出 M16_UI_OK、窗口演出 M15_GROWTH PASS、退出码 0 和日志无 ERROR。窗口图位于专项输出的用户目录，m16-0 至 m16-4 为五页，另有 sources、history、routes。检查金边、页签指针、属性组换行与长履历滚动。开启减动后指针保持静止。

## 接入与操作

保留 status/panel.gd 的 open(game, unit) 和 closed 信号，以及 celebration/panel.gd 的 play、skip。方向左右翻页，上下滚动。确认键或点击底部按钮在能力页查看属性来源，在履历页依次切换逐级回溯、转职路线和总览。返回先收起详情。转职预览复用整备柜台，按 battle.chapter 和营地库存判断，不消耗证书。基础攻速不计交战时的条件加成。

Growth._grow 每升一级追加 unit.level_history。每条记录的 level 是升级后等级，role 是当时职业，before 按 Growth.STATS 保存升级前八项面板值，changes 仅含该级增长。空升也保留记录。旧档缺字段时从下次升级开始。Growth.carry 跨章继承，现有战局快照与撤销一并恢复。档案回溯只供查看。专项覆盖连升十二级、固定空升、真实存读档、撤销重算、跨章独立副本、负重换装差值、技能条件费用、只读性和全名册转职预览。
