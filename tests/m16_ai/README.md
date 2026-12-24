# M16 D17 敌军战术

主控沿用 `const AI = preload("res://ai/tactics.gd")`。经典模式的 `AI.choose` 未修改，调用方只传公开战场。仅战术模式为可见敌人显示 `AI.intent(u: Dictionary) -> String`。返回单行中文职责与倾向，空字典或标记 hidden 返回空串。提示不接收剧情目标、回合或视野，无法代替本回合行动预测。剧情命令优先，建议有命令时另显任务。

## 输入与返回

- u 为公开战斗单位，使用 id、name、role、kind、rank、armored、mounted、flying 及自身施杖资格与状态。可选布尔 ai_ambush 显式开关伏击，省略时沿用现有名称以“伏兵”结尾或“林中猎手”的模板。每次行动重判，前 3 回合仅当可见敌人曼哈顿距离 ≤4 时出击，第 4 回合起解除等待。触发后使用自身兵种职责，不写入存档。
- `AI.tactical(u, army, rows, board, combat, goal, turn, field = {})` 接收行动者、含自身的公开单位原引用数组、已生效公开地形行、Board 与 Combat 脚本、剧情格、从 1 开始的回合数、可选战场字典。无目标为 Vector2i(-1,-1)，原地守点传 u.pos。命令沿 Board 最短路取最远合法停点，被占目标可靠近，找不到路线时守在原地，仅从选定格比较治疗与攻击。
- field.visible 为本阵营可见格，缺省时视为传入信息均公开。field.blocked 排除不可用格，field.zones 用于施法分区。field.hidden_ids 或单位 hidden 会在读取位置前排除单位。仅有 visible 时用坐标判断是否可见。未知地形需由调用方先遮蔽。AI 不读取行囊、未来随机数或隐藏占位，移动遇到未公开障碍由主控复核。
- 返回 dest 与 victim，未攻击时 victim 为空字典。治疗另有 heal 原引用和 amount，移动后按 M15 接口调用 `AI.apply_heal(u, decision, army, rows, field)`，传当前视野，改道或失去目标时不扣费。保持主场景剧情强制改道逻辑。

## 评分与复现

可用治疗杖优先，其次为 boss 指挥、弓或魔法射手、重甲、骑乘或飞行、山贼或斧拳突击，其余守卫。守卫拦截威胁后排者加 15，重甲挡线加 18，突击反击损失权重 0.2，其余 0.8。射手免反击加 8，骑兵切远程或杖加 13，指挥每名集火友军额外加 6，至多两人。治疗按有效恢复量每点加 2，半血及以下加 45。威胁和支援按当前站位估算。相同落点评分沿用 Board 遍历顺序，同分目标按编号。

仓库根目录新开 PowerShell 运行以下命令。所有存档与日志在独立临时目录。

```powershell
$godot = 'D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
$base = Join-Path $env:TEMP ([guid]::NewGuid().ToString())
$env:APPDATA = "$base\roaming"
$env:LOCALAPPDATA = "$base\local"
$env:TEMP = "$base\temp"
$env:TMP = $env:TEMP
New-Item -ItemType Directory -Path $env:APPDATA,$env:LOCALAPPDATA,$env:TEMP | Out-Null
& $godot --headless --path game --import *> "$base/import.log"
if ($LASTEXITCODE -or (Select-String "$base/import.log" -Pattern 'ERROR')) { throw 'import' }
foreach ($case in 'm16_ai','m15_ai','m15_threat') {
    $log = "$base/$case.log"
    & $godot --headless --path game --script "../tests/$case/check.gd" *> $log
    $code = $LASTEXITCODE
    Get-Content $log
    if ($code -or (Select-String $log -Pattern 'ERROR') -or !(Select-String $log -Pattern "${case}_OK")) { throw $case }
}
```

专项覆盖序章至 19 章、9B、17–19 的 B/C/S 与全部可选地图共 44 组开局，371 次决策。逐人逆序复算并检查战场只读、提示稳定、落点和预测。仅计首次 tactical 耗时，均值与 P95 均须低于 30 ms。重甲用名册单位单测，当前开局未包含该类敌军。M15 回归另含六回合固定种子复现与威胁缓存。未运行主场景演出或整包导出。
