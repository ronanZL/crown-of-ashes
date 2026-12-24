# 独立支线与挑战

入口为 `res://content/optional/operations.gd`。五个静态函数 chapter、event、markers、rows、enemy_goal 的形参与 tasks/frontier.md 一致。保留主线进度、结算奖励和回溯归主控。模块不读取存档，不结算钱、矿、掉落、经验或支援。

## 开战与恢复

1. 据点调用 `offers(cleared, party, flags)`。party 传当代完整可用名册，按部署次序排序。返回 14 项，id 为整数，name、description、reason 为字符串，reason 为空才能进入。once 为真表示本次是议会前一次性任务，不占悬赏额度。查询不写入 flags。
2. 主控复制当代 choices 作为本战 flags，并将 `flags.optional_cleared` 设为实际已通关的主线编号。chapter 的参数不含 cleared，这个值用于复查窗口与选择一次性任务。未提供时仅按各图最早开放章处理，不能识别议会前加开任务。进入前保留主线战役快照。
3. 只在新开或重试时调用 `chapter(index, party, flags, make)`。非法或锁定返回空字典。角色通过 make(id, pos) 创建。默认主将为 1，缺席则用首名生还者。104 限一人，其余至多八人。依据返回的 lead 判败，不能硬编码 ID 1，也不能在敌人暂时为零时自动胜利。
4. 按 enter、action、round、choice 调 event。每个角色完成行动后传实际 actor 和已结算的 army。地标靠在格上结束行动触发。敌军全部行动后传从 1 起计的本轮 turn。每次事件后重取 markers。choices 非空就暂停推进，按 id 回传 answer。选择项至多三项，洗劫、无差别袭击、讨伐和全部上交均有二次确认。
5. 同步保存 army、turn、flags。读档直接恢复它们，调用 enter 能复现待选分支，勿重新调用 chapter。flags.optional_run 含当前任务临时状态，含 pending、round、result、cart、step 等。重复 round 不推进，终态重复调用不再追加角色。确认胜利后合并当代成员及持久标志，丢弃 optional_run 和 optional_cleared。失败或无收益演练完整恢复入场状态。104 仅回写实际参赛者和新招募角色，留守名册不要覆盖。
6. 101–108 以 optional_done_编号 记录完成。111–116 普通挑战可重入，悬赏、演练、轮换由主控选取。第 14、15 章后且尚未表决，111、112、116 各优先提供一次护送谷种、清理旧桥、回收档案，胜利分别写 optional_extra_111、optional_extra_112、optional_extra_116，随后恢复普通挑战。

## 窗口和操作路线

第 16 章表决后（cleared 至少 16 或 council_voted）关闭前八张。对应角色在名册中，或有 joined_XX、dead_XX、refused_XX 时，不再开放其隐藏招募。103–107 可凭早先的证据跳过已完成调查，缺失时通过图上的回访地标补查。成功时把查到的线索写回同名布尔键，无需预先伪造进度。取证、占点与撤离均在地标结束行动。全部地图主将倒下即败，失败可回溯或用开战前快照重试。

| ID | 开放 | 操作与后果 |
| --- | --- | --- |
| 101 | 11 后 | 访问民居或军械库。区分军民写 revenge_spared，reputation 达 50 可改袭军械库并写 revenge_diverted。确认无差别袭击则信望减 15，写 coexistence_closed。击败纵火队长后可招 24。 |
| 102 | 13 后 | 敌军不得踏入证人格。依次或分兵调查西门、军令、弑君，去审判席公开，写 capital_investigated、capital_published。听证与元帅招募归主线。 |
| 103 | 14 后 | 山谷、白榆、古林对应 dragon_valley、dragon_elm、dragon_forest。壁画对应 dragon_clue，也可由传闻或雾民资料预置。守住龙心和石碑，击败首领，回碑前解除封印得 26、dragon_unsealed。确认洗劫则写 tomb_looted、refused_26，主控据此发一次稀有材料。 |
| 104 | 10 后 | 需要装备剑且 proficiency.sword 与可选 rank_caps.sword 均至少 250。听传闻 sword_rumor、访茶馆 tea_master，先单挑，再限木剑与空行囊单挑。试剑人依次出现，第二试后恢复原武器与行囊。村井选收剑并赶到民居得 27、sword_training。执意决斗即败，三试均能重开。 |
| 105 | 8 后 | 防止敌人进入病房。墓地 grave_clue、告示 heresy_notice、难民 hospital_testimony，取手稿后到诊室。约束实验得 28、research_safe。完整上交写 research_surrendered、refused_28。确认讨伐则医师转为敌方 128，击败后写 dead_28、refused_28。 |
| 106 | 14 后 | 动力、演算、记忆对应 core_power、core_logic、core_memory，手稿对应 queen_translation。修机组、到中枢启动，守三轮。第二轮末东侧增援，入口被占则就近落地。完成得 29、memory_restored。 |
| 107 | 10 后 | severe_massacre 会锁定。访老兵 veteran_clue，北、南、东营各救一批，累计含先前 north_rescues 至少两批。至少本图接应一批并去西口安排撤离，西口不可失守。守满六轮，主将可独立劝说，21 或 25 在场可代为说服。写 north_rescues、baldur_speaker 并得 30。 |
| 108 | 4 后 | 每轮末一格内护车前进两格。清掉路中央的截击者，第八轮结束前到东站，写 company_escorted。敌人站上粮车即败。hearing_passed 且 24、25 均可出战、无 coexistence_closed 时开放共同护送，优先部署二人，均须生还，写 joint_escort。普通护送已经完成也能再做一次共同护送。 |
| 111 | 4 后 | 同一人从种仓送谷种到林屋，携带者倒下即败。 |
| 112 | 4 后 | 访问南北两处桥障并击败匪首。 |
| 113 | 4 后 | 六轮内按西、北、东点火，错序不计。 |
| 114 | 4 后 | 五轮内任一人开北闸，主将抵达渡船。 |
| 115 | 4 后 | 保住旗台四轮并击败敌将，最迟第八轮结束。 |
| 116 | 4 后 | 七轮内取回东西两卷并访问地窖。 |

## 独立核验

从仓库根目录使用 Godot 4.8 执行以下参数。除退出码还应检查 ERROR 和最终检查计数。

```
--headless --path game --import
--headless --path game --script ../tests/optional/routes.gd
```

逐图检查 20×15、地形字符、唯一 ID、地标与敌人目标连通、事件胜败、失败重开、资格、持久标志、存档恢复选择与结算幂等。多数分支用隔离夹具设置位置或敌人 HP 来验证事件；104 两试另用 Combat.resolve，107、111、113、114、116 另按 Board 的实际寻路和移动范围逐轮走到目标，敌人保持初始位置。未模拟整套主控 AI、视口与真实存读档，不能据此判断最终难度。雪地等场景使用现有地形字符，专用美术与天气效果由主控场景决定。
