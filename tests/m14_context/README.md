# M14 战场行动查询

在 Match 中预加载 `preload("res://campaign/context_orders.gd")`。以下静态方法传入 Match 实例，均返回 Array。选人、移动或换装等状态发生变化时重新查询即可。请在切入 choice 前查询，避免每帧重建。

- `entries(self)` 仅在蓝方可行动角色的 selected、moved 阶段提供按钮。每项仅含字符串 id、text。地标和普通待机共享唯一的 wait。沿用原有章节事件，后期动态标记用「行动 · 地标名」，是否触发事件由章节结算决定。独立试炼沿用原 Match 的点敌攻击，仅提供 wait。
- strike 和 weapons 分别接 `Orders.choose(self,true)` 和 `Orders.choose(self,false)`。攻击检测考虑合法备用武器。进入武器以外的新行动时，按原流程清除 pending_weapon 并更新射程。inspect 仍接 Orders.inspect_unit。
- art 接 `available_arts(self)`，每项沿用 Magic.art_actions 的 id、name、description、reason，保留已装备且此刻有目标的战技。循环切换时由主控自行在开头插入普通攻击项。确认后写入 art_id，调用 update_range。
- bag 只接 `items(self)`，heal 只接 `heals(self)`。两者均为 Kit.options 原格式，无返回项，保留原行囊下标和治疗对象引用。主控自行加返回项，确认时沿用 record_action、Kit.apply、治疗支援和经验、finish_unit。请勿对治疗条目深拷贝后执行。
- magic、duo、personal 依次接 SpellCommands.choose、PairCommand.choose、MapCommands.choose，传入 self。治疗杖也属于原法术系统，法术和治疗可能同时出现，两者沿用各自结算。
- `unavailable(self)` 供详情页按需显示 name 与 reason，涵盖已装战技、法术与杖、双人技、觉醒。该数组不作为可执行指令。

## 复现

在工作树根目录运行 PowerShell。沿用 tests/integration/campaign.gd 的独立临时存档目录。实窗用 Match.ask 展示模型文本，控制台打印截图路径。此测试不覆盖主控后续接入的掌机按钮布局、完整关卡事件、真机输入或导出包。

```powershell
$g = 'D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
$old = $env:APPDATA
try {
    $env:APPDATA = Join-Path $env:TEMP "coa-context-$PID"
    New-Item -ItemType Directory -Force $env:APPDATA | Out-Null
    & $g --headless --path game --import
    & $g --headless --audio-driver Dummy --path game --script ../tests/m14_context/check.gd
    & $g --resolution 1280x720 --audio-driver Dummy --path game --script ../tests/m14_context/check.gd -- --mobile
} finally {
    $env:APPDATA = $old
}
```

检查退出码 0、无 ERROR、输出 M14 context PASS。测试在第二章用 34 名角色对照 Match.predict 的普攻和战技结果，另测第一章邀请、序章撤离、治疗、地标、装备限制、战区、墙体、沉默、伙伴距离、只读性等。耗时仅反映三人场景下 100 次查询均值。
