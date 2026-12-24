# 战场行囊与整备回归

在工作树根目录用 PowerShell 运行。首条命令需成功后再运行脚本。

```powershell
$engine = 'D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
& $engine --headless --path game --import
$LASTEXITCODE
& $engine --headless --path game --script ../tests/integration/field_commands.gd --fixed-fps 60 --quit-after 3600
$LASTEXITCODE
```

通过要求为两次退出码均为 0、无 ERROR，且脚本输出 FIELD_COMMANDS_OK。脚本继承 frontier.gd 的主场景和输入工具，使用 campaign.gd 的临时 TestBook。使用即时演出，未覆盖设备触屏、动画时序或完整通关。

- 第十一章整备。军团听证选择「支持无差别袭击」，撤回并返回，检查完整快照。诺埃尔以 450 金学习连弧，检查取消和重复学习。保存第二套战技，卸下后套用。奥菲莉娅仅有 450 金，支付 600 金失败后改用一册理学训练书。
- 第五章双人战技。预置支援和站位，王子移动后从行囊选择与艾琳娜联击掌钥人。翻看预测、退回、重选并发动。检查双方各扣两点耐久、协同与行动标记、组合次数及回溯。
- 第五章法术与杖。塞西莉亚切换光矢，移动至零基坐标 (5,5) 攻击掌钥人，检查预测两击、次数从 12 降到 10 和回溯。另测移动后用治疗杖，耐久从 25 降到 24，祈愈次数不变。

## 首次打开法术菜单的快照差异

第五章开局预置王子损失 12 生命，记录快照。点塞西莉亚 → 行囊 → 法术与杖 → 祈愈 → 艾德里安。在两个独立场景分别执行以下操作。

1. 连续返回三次，检查保留选中且没有回溯记录。
2. 确认施放，检查生命从 8 恢复至 20、次数从 8 降到 7，再回溯一次。

两条路径都要求战局快照与打开行囊前完全相等。初次回归时两条路径均多出空的 flags.spell_field，其他顶层字段一致。game/spells/commands.gd 的 choose 在浏览时调用 get_or_add，早于记录行动。测试在末尾汇总快照差异并以 1 退出。
