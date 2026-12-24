# M13 主场景回放

在仓库根目录用 PowerShell 执行。导入成功后运行第二条引擎命令，实窗复查时用第三条。脚本继承 tests/integration/frontier.gd，复用 start.tscn、真实 HUD 点击、手柄输入、主线通关与 TestBook。每次进程使用独立临时存档目录，结束时清理。实窗截图保留在日志打印的路径。

```powershell
$godot = 'D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
$env:APPDATA = "$env:TEMP\coa-m13-replay"
New-Item -ItemType Directory -Force $env:APPDATA | Out-Null
& $godot --headless --path game --import
& $godot --headless --path game --script ../tests/m13_replay/replay.gd
& $godot --audio-driver Dummy --path game --script ../tests/m13_replay/replay.gd
```

通过要求为退出码 0、输出 M13_REPLAY_OK 且无 ERROR。基线 751933d 暴露下述两项失败。集成版已去掉选武阶段的耐久拦截，保留装备资格检查与战技费用检查。

第二章断桥，王子装备青铜剑，背包第 0 格晨誓耐久置零。预移动后点击攻击选晨誓，出现“耐久已耗尽”。直接点敌军进入普攻预测，再点下一把，出现“没有其他可攻击该目标的随身武器”。同一把剑经行囊换装可正常普攻，不能发动精准斩。docs/equipment.md 第 43 行允许零耐久普攻。game/campaign/orders.gd 的 usable 同时影响 choose 和 cycle，建议保留职业、绑定与熟练度检查，由战技费用逻辑检查耐久。

其余断言通过。第一章村口改用行囊换武、用药，五名队员随身物品名称、次序和耐久与营地、营地读档及第二章出击一致。专武在营地同步绑定与属性，跨章不比较这些字段。序章预移动、取消、预测中断存档、手动读档和连续回溯均比较战役快照。固定种子 47 下青铜剑普攻预测和实伤均为 7，第二章晨誓精准斩均为 15，只有晨誓扣两点耐久。

为稳定复现，脚本调整局部敌人位置与生命、王子伤势、备用剑耐久，使用 instant 跳过动画。仅覆盖至第二章开场的指定路线和剑类，未覆盖其他战技、武器射程差异、移动端或实际动画期间输入。
