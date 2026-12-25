# M17 人物动作复现

在工作树根目录运行。Godot Standard 4.8 的用户数据和截图仅保存在本工作树 builds 下。

```powershell
$env:APPDATA = Join-Path $PWD 'builds/pose-data'
$godot = 'D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
& $godot --headless --path game --import
& $godot --headless --path game --fixed-fps 60 --script ../tests/m17_pose/check.gd
& $godot --path game --windowed --resolution 1280x720 --fixed-fps 60 --script ../tests/m17_pose/check.gd
& $godot --path game --windowed --resolution 1280x720 --fixed-fps 60 --script ../tests/m16_duel/check.gd
```

每条命令检查退出码为 0 且无 ERROR。专项输出 M17_POSE_OK 和实际绘制样本数，原交锋输出 M16_DUEL_OK。截图在输出的 user 目录。导入可能更新已有资源的换行符，提交前核查 git diff。

| 对照图 | 从左至右 |
| --- | --- |
| pose0 | 剑、斧、弓各一行。左三幅普攻，右三幅暴击。看收肘、举顶、满弓和释放 |
| pose1 | 枪、拳、魔法，拳套右半模拟追击换手 |
| pose2 | 杖、龙息、骑枪对步兵 |
| pose3 | 上排 light、heavy、armor、shield、parry，下排 duck、lean、step、fall、retreat |
| pose4 | 敌向镜像的 1、2、3 号角色暴击，含收势 |
| pose5 | 步兵与两种行程的骑兵按位移等分，站位为分栏展示 |
| pose6 | 首领标记与 10、14、16、18、19、20、21、25、26 号角色的蓄力，首领用样例造型 |

剑斧弓采用 pose_keys.gd 的骨架像素坐标，列依次为腰偏移、躯干转角、握手相对肩、辅助手相对肩、武器转角。弓的前手相对落点，弦距单独控制，斧的辅助手沿柄求解。沿用现有分肢和坐骑图集。专项按实际绘制坐标检查关键姿势差异、命中相位、弓手瞄准、换手、骑枪高度、掌心、杖端、口部和输入只读。原交锋回归另查支撑脚、连击和反击。

Puppet.draw 末尾在 link 之后追加 reaction: String = ""。hurt 传 light、heavy 或 armor，block 传 armor、shield 或 parry，dodge 传 duck、lean 或 step，defeat 传 fall 或 retreat。空串与未知值走基础动作。missile_origin 仍为本次绘制后的画布坐标，弓为箭尖，魔法为掌心，杖为杖首，龙息为随头旋转的口部。公共特效的额外偏移由主控联调。

接线前通过 pose3 直接看十种反应。坐骑沿用八帧图集，步频按支撑半周约 38 个图集像素估算，短距离与收步有帧量化，未做逐蹄锁地。实窗对照图为固定相位取样，常速与加速连贯性还需整合试玩。