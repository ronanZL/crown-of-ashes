# M15 可选敌军战术

默认设置和缺少开关的旧档继续调用 `AI.choose`。仅在启用战术时调用
`AI.tactical(u, army, rows, board_script, combat, goal, turn, field)`。
无任务目标用 `Vector2i(-1, -1)`，原地守点用 `u.pos`。
第八项可省略，建议传入 `campaign.flags.get("spell_field", {})` 以校验施法区域。
传入公开战场和已生效的地形。评分使用当前射程、站位和基础交战预测，不模拟下一回合或读取玩家行囊。

剧情强制行动仍由主场景优先处理。强制改道时用完整的
`{"dest": forced_cell, "victim": {}}` 替换决策，避免留下治疗目标。
普通移动后可按以下顺序结算，后续沿用敌军阶段的胜负检查与行动结束逻辑。

```gdscript
await travel(u, decision.dest)
if decision.has("heal"):
    var restored := AI.apply_heal(u, decision, army, rows, field)
    if restored > 0:
        message = "%s 为%s恢复 %d 点生命" % [u.name, decision.heal.name, restored]
        refresh()
elif not decision.victim.is_empty():
    target = decision.victim
    await fight(u, target)
    target = {}
```

治疗返回原友军引用 `heal`、整数 `amount` 和空 `victim`。敌方须有杖资格并实际装备或携带可用的治疗杖。
初始名册为神官 10、王族神官 18、灵术师 19、死灵术师 28。18B 旧友名单排除 18，另三人符合剧情条件时可原地救治。
基础治疗为相邻一格、8 加魔力，封顶至缺失生命。敌军不套用玩家个人天赋。
`apply_heal` 复核后加血、扣一点杖耐久、标记已行动，失败返回零。调用方无需再次扣费。

## 验证

在隔离的 APPDATA 和 LOCALAPPDATA 下从仓库根目录运行 Godot 4.8。

```powershell
& $godot --headless --path game --import
& $godot --headless --path game --script ../tests/m15_ai/check.gd
```

检查退出码 0、无 ERROR 及 `M15_AI_OK`。关卡测试比较初始决策，六回合测试使用序章和第一章的基础交战规则，未运行剧情事件或主场景 UI。
