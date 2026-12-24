# 第五章至第十章接入与验证

使用 `res://content/march/operations.gd`，五个静态入口与 frontier 相同。关卡编号始终为整数，第九章用 `flags.route9` 的字符串 A 或 B 分图。单图调试未传路线时默认北上，正常流程在第八章胜利前已经二次确认。地形和地标按左上角 (0,0) 起算，每张 20×15。

## 调用顺序

1. 调用 `chapter(index, party, flags, make)`，传入按部署顺序排列的当代队员字典。返回 title、location、brief、objective、intro、outro、lead、rows、markers、army。保留完整名册，场上按传入顺序最多先部署 10 人，第八章给菲奥娜预留一位。战场追加招募用 make 生成，常规访问入队者本轮已行动。留守也记 joined_NN。死亡和明确拒绝取 dead_NN 和 refused_NN。
2. 使用 `event(index, phase, actor, army, flags, turn, make, answer)`。先 enter，每个单位结算后 action，每轮敌军完成后 round，回合从 1 起。击倒判定依据结算后 army 的 HP。结果含 message、result、choices。务必展示所有选项，处置将军有五项。choices 非空时暂停行动，用 choice 及选项 id 回答，直到再无选项。拒绝或确认前可以返回。存取 army、flags、当前阶段与回合，恢复 operation_pending 时空答案重取选项。round_N、result_N 防止同轮和终局重复发放。失败重试必须恢复章首快照。
3. 每次事件后取 `rows(index,flags)` 和 `markers(index,flags)`，铁门和堡门变化后重新寻路及计算威胁区。使用 `enemy_goal(index,unit,flags,turn)` 取任务目标，(-1,-1) 走普通战术。第七、十章不得将历史单位、战损、经验、物资写回当代军团，保留剧情 flags。第七章即使 dead_20 也须保留回忆中的 20。第十章领队是临时 ID 41。
4. 所有关卡必保 lead，领队倒下优先判负。清敌不会关闭救援或调查窗口。访问方式均为蓝方在地标格结束行动。招募由事件直接加入 army，结算胜利也可能增加队员，主控须在处理完事件后再收队。

## 路线与持久字段

| 战场 | 操作及胜败 | 影响 |
| --- | --- | --- |
| 5 消失的名字 | 北廊 (5,4) 取钥匙或击倒 101。在 (9,7) 确认开锁，门 (10,7) 变道路。到 (14,7) 救囚、(17,3) 取运输令，王子到 (17,11) 离开 | abbey_key_found、abbey_key、abbey_open 分别为已取得、持有、开门。prisoners_saved 首次使 reputation 加 5，royal_order 记运输令。祭坛 (13,10) 给 tower_abbey、church_proof。10 主线入队。王子或救囚后任意人找凯尔 11，王子或账房领饷后任意人找玛蒂尔达 33，wages_found、wages_paid 记录领饷和代付 |
| 6 叛国者 | 地窖 (12,7) 救孩子并击倒督战官 110，王子到主厅 (17,7)。处决须再次确认，可撤令 | fort_children。gareth_fate 为 hear、hold、release、execute，听证记 gareth_testimony，处决记 dead_20 且永久关闭。托比 12 在 (7,11)，西格 34 在 (14,3)，诺埃尔或王子保护研究得 research_safe |
| 7 开门的人 | 20 带旧部救 (14,3)、(14,11) 两院，突破近卫长 109 和 110，20 到 (1,7) 转绞盘 | north_children、south_children、west_gate_open。沿途 (11,7)、(6,3)、(6,11) 分别记 gareth_order、gareth_list、gareth_pact。可跳过调查，下一章有副本。历史角色不设 joined_20 |
| 8 仁王的墓碑 | 调查 (6,4)、(13,10)、(17,7)，王子回 (2,7) 选路，再确认。未确认时可回城 | disaster_stone、tribute_stone、elm_register、church_proof。撤离写 tower_elm、eighth_ruins、gareth_investigated、route9。地窟 (16,10) 给 dragon_elm 和 power_core。档库 (11,7) 给 records_copied 并补三证。私放须去 (5,9) 营地追回记 gareth_returned。三证与双碑名册齐全后在 (3,4) 完成「刻下自己的名字」，gareth_atonement 为 trial、pay 或 duty |
| 9A 北境的铁蹄 | (8,4)、(8,10) 两绞盘开启 (12,7)，击倒守将 110，王子到 (17,7) 接收要塞 | winch_north、winch_south、可选 miners_safe。多里安 22 加入，military_support、siege_workshop，march_reward 含 ore 5、heavy_weapon 钢斧 |
| 9B 黄金的港口 | (5,4)、(5,10) 解缆并守到第六轮末。敌占泊位每轮扣一层，两船全沉即败，涨潮时无解缆存船也败 | ship_north、ship_south 初始各 2，后缀 _ready 为已解缆。ships_saved 计实际出港数。商会 (4,7) 可提前招芙蕾雅 16，胜利加入伊莎贝尔 23，federation_support、intelligence_office，march_reward 每出港一船给 gold 400、magic_material 2 |
| 10 白榆城的第四十七日 | 学舍 (4,3)、工坊 (9,10)、诊所 (12,5)、东桥 (17,9) 至少救一处，奥斯温到 (2,7) 确认撤离。第六轮末仍未撤即败 | elm_destroyed 固定为真。elm_survivors 存获救地点键 elm_school、elm_forge、elm_clinic、elm_pier，可据此决定当代证人和后日谈 |

第八章 enter 触发菲奥娜 13 的幸存者事件，竞技场 (4,10) 招雷欧 14。礼拜堂 (13,3) 由塞西莉亚或持 church_proof 的王子说服卢修斯 15。第九章两名路线将领严格互斥。第十章结束后，march_visitors 列出可在当代会面的 16、17 和符合监督复职条件的 20，gareth_review 表示具备复职审议资格。该数组不等同正式入队。需在当代据点检查现有名册和死亡、拒绝状态，安排投资、剧团和监督复职事件。未在首次窗口加入的普通队员补救及 Q237 补级由当代整备与成长模块处理。

march_reward 是第九章一次性专项移交清单。主控在胜利提交时消费一次并记录领取，勿每次打开营地都发放。常规赏金、设施界面、物品实例、据点补招、后续证人出场和第十六章结局门槛不在本模块写入。tower_abbey、tower_elm 供圣塔调查计数，eighth_ruins 是第八人第一份资料，federation_support 是联邦保商路支持。military_support 不代替帝国救村。

## 独立测试

使用 Godot 4.8 先执行 `--headless --path game --import`，再执行 `--headless --path game --script ../tests/march/test_march.gd`。前半以隔离夹具布置选择和胜败边界，包含两条连续章节分支、选择序列化、撤回处决、死后视角、单船、缺员与重复结算。后半以种子 47、Trial 的替代面板和 M2 Board、Tactics、Combat 跑七场逐回合对局。每次移动检查可达，伤亡由实际攻击结算产生。测试不访问真实存档，不覆盖正式平衡、界面、手柄、主控回溯与整包。
