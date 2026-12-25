# M18 动作专项

从工作树根目录运行，实窗模式将四张动作分解图写入日志显示的用户数据目录。

```powershell
$env:APPDATA = Join-Path $PWD 'builds/stance-data'
New-Item -ItemType Directory -Force $env:APPDATA | Out-Null
$godot = 'D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
& $godot --headless --path game --import
& $godot --headless --path game --fixed-fps 60 --script ../tests/m18_stance/check.gd
& $godot --path game --windowed --resolution 1280x720 --fixed-fps 60 --script ../tests/m18_stance/check.gd
```

- stance0 展示王子首暴、罗兰反手续击、王子连暴双手下斩。
- stance1 展示布鲁诺跳劈、落空后短劈、连暴跳劈。
- stance2 展示艾琳娜直刺、莉娅首射及侧身连暴。
- stance3 展示罗兰受反击后再进攻、艾琳娜和莉娅落空后续击。

测试直接调用 Puppet.draw。主控在 reaction 后传 chain_mode，落空接续和连暴分别用 miss 和 double 并传 follow=true，受反击后再进攻用 riposte 并传 follow=false。同人连续的剑、斧、枪、弓共用原剑动作的 link 曲线，首击末和次击首均取 1。专项检查接缝两端的腰、握点和武器角度，以及命中、脚底、离弦和输入只读。事件分派与节奏由集成测试覆盖。
