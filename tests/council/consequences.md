# 战损、政治后果和军团听证

入口是 `res://content/council/consequences.gd`，下文简称 Rules。它不读写实际存档，输入为同一份 Company.members（整数 ID）、Company.camp、当代 flags。三者与行动阶段一同存取，不能只恢复其中一个。所有交接数据均为纯值，make 只在招募瞬间调用。

## 战后顺序

1. 在确认胜利、完成经验与物品变更后，先将当代成长写回 members，再调用一次 `Rules.settle(index, army, members, camp, flags, context)`，之后不要以旧 army 再覆盖 members。若由主控在换章时统一提交，结算放在 commit_party 之后。不要在预测、失败或回溯回放中调用。传入原战场 army，死亡者留在数组中且 hp 为零。第 3、7、10、15 章、训练与失败跳过。第 16 章执行议会离队，不推进伤势。
2. 返回 `{applied, mode, dead, wounded, retreated, left, missing, ready, reason}`。六个名册字段都是 ID 数组，ready 是休养期结束者。按章节整数键在 camp.settled 留副本，读档重入返回 applied=false。主角倒下拒绝结算。已写 dead_NN 的剧情牺牲覆盖休闲规则。普通伤亡休闲复原，经典阵亡，负伤第一次休养一场。含本场在内的连续三场当代战斗中再次受伤则休养两场，复出首战力魔各减二，最低零。不同当代主线胜利推进 camp.battle_count，休养中不出击。复出后继续留守不消耗减益。
3. `Rules.can_deploy(id, flags, selected_ids)` 排除死亡、离队、失联、休养、拒战和未获许可的 24/25 同队。传入已选整数 ID。主控还须检查该角色确实在 members 中并可参战。战场独立副本生成后用 `Rules.prepare(index, army, flags)` 应用复出减益，重复调用安全。第 11–16 章 scenarios 已调用，其他当代章请主控接入。如成长系统会重写面板，确保在重写后首次应用。临时差值记录在 unit.battle.injury_cost，提交后 settle 从 members 精确还原，保留战中升级。若主控仅拷贝永久属性，须连同此差值提交，或在拷贝前还原，切勿先丢弃差值再把受罚属性写回。
4. 战损 context 可选 result、training、death_mode、difficulty、missing（失联 ID 数组）、location、joined_at（整数 ID 到已知加入章）、records（ID 到战绩字典）。按 Q246、Q268，死亡模式独立于难度。优先 context.death_mode，其次 flags.death_mode。未设置时普通及非经典难度采用 casual，classic 或经典挑战采用永久死亡，injury 或 wounded 采用负伤。可显式以 casual 覆盖经典难度。旧档提供 joined_at 可避免以首次结算章作为加入章。

## 据点操作

`Rules.actions(cleared, members, camp, flags, context)` 返回只读列表，每项有 id、text、impact、reason、confirm。reason 非空时禁用并显示缺件。它是据点列表，按需分页。调用 `Rules.execute(id, cleared, members, camp, flags, make, context, confirm)` 重新核验并返回 `{ok, message, confirm}`。首次传 false，若返回 confirm=true 则先展示完整后果，接受才再次传 true。撤回不执行。根据最新状态重取列表。cleared 用最近一次完成的章号，第 16 章表决前可传 15。操作不消耗整备点。

- 11 后开放「灰烬中的幸存者」。distinguish 区分军民，redirect 在信望至少 50 时劝阻并转向护送，reprisal 招阿尔文但信望减 15 且永久关闭共存，suppress 转敌，ignore 留到 13 章重逢。在队的皇女等会对报复作出反应。用本操作完成该支线时，不要再为同一事件调用 issue。
- 12 后 princess 读取 veronica_score、village_saved、veronica_talk、massacre、marshal_fate、captives_housed、no_reprisals。至少五分、停战救村、谈话、无屠城。处决后还需安置与承诺。元帅在押或协查期间不加入、无正式支援，允许个人任务系统使用访客。换撤军者需要在 13 后 contact 重新联络。
- 13 后可 copy_aid、inquiry 从保全的公共档案调取缺失的批示和调查，不改公布范围，也不能补造救村或公审。house 可实际安置俘虏，不能代替不株连承诺。单独任命需救村、留命、批示、责任调查、俘虏安置、元帅任务和适用的重新联络。正常任命至 14 后，24 或 25 的有关支援达 B 才延至 16 表决前。表决后仅 B 在第 16 章可例外军用征调，仍需单人硬条件，阿尔文若在队将永久离开。
- 共存需先招 24，区分军民、未报复，marshal_fate 为 trial、witnesses_safe、archive_safe、publication 为 public，按顺序完成两项任务，信望至少 65。hearing 后再确认 appoint，25 入队但不赦免，写 marshal_supervised、marshal_opposition、coexist。**本模块代定政治代价为信望减 5**，先验 65 再扣。未达标可 hold、release、delay，或在单人条件满足时 replace 令 24 永久离队、coerce 令其反叛。escort 只在外部确已共同护送后开放共战，不赠 Q213 终段或 A★。
- 据点 context.tasks 是个人任务完成顺序的整数 ID 数组。24 为「没有墓碑的人」，25 为「仇人的剑」。两者可在正式招募前进行，不能只传无序布尔集合。context.escort_complete 取共同护送成功记录。context.ranks 是整数 ID 到可用劝说者支援等级的字典，等级取 C、B、A、A★、S。B 起给一次谈话，A 起可延期，A★ 和 S 有额外台词，不能代替证据。
- 纪念墙在 camp.memorial，mourn:ID 只执行一次，记录 mourned_NN，回看直接读原记录。context.bonds 为 ID 到对方 ID 到等级的字典，family 为 ID 到亲属 ID 数组，tributes 为 ID 到留言。留言人优先在队 S、亲属、A★、最高支援者，0 为军团记录。死者对应 support_off_NN，幸存 S 对应 widowed_NN。支援模块应停止加成和协同，保留已读关系与终段占位，阻止重新配对。失联不立碑。终战由主控在后日谈前显示追忆。

## 命令与归队

`Rules.preview_order(order, members, camp, flags, executed)` 查询受影响者和代价。使用 `Rules.issue(order, token, members, camp, flags, executed, confirm)` 落地，返回与 execute 相同的结构。token 是每条实际命令的唯一存档键，重入沿用同一个。executed=false 表示下令，首次异议、重复同类命令拒战，真正实施时用新的 token 和 executed=true。两种均须展示后果、允许撤令，确认前不修改状态。剧情部队代行也须结算。

| 命令 | 涉及角色 | context.remedies 已验证补救 ID |
| --- | --- | --- |
| execute_guards、hunt_father | 3 | disarm |
| reprisal、massacre | 21、22、30 | evacuate。屠城永久决裂 |
| sacrifice、draft_children | 10、19、20、13 | cancel |
| enclosure、confiscate、purge | 分别 5、16、23 | 分别 rights、repay、public_hearing |
| lethal_purge | 23 | 不可逆 |
| break_trial、dismiss_marshal | 分别 24、25 | 违约反叛、撤职不可逆 |

remedies 只传本次危机中已经实际完成的补救，物资扣回由主控执行。talk:ID、remedy:ID、return:ID 依次用于劝说、核对补救、面谈归队。失联改用 context.found（已找到的 ID 数组）与 locate:ID，之后仍须面谈。暂离后两次当代战斗整备内有效，亲友代劝延一次，最迟终战部署前。18B 逾期例外需 context.rescue18[id] 中 talk、released 为真且 flag 或 exit 为真。永久决裂只能放行。议会分歧沿用 left_18、left_02、roland_departure，settle(16) 接收，不要重复下令。

离队者从 members、camp.order 移出，camp.departures[id] 冻结培养、个人装备和原因。可用 `Rules.enemy_copy(id, loan, camp)` 从主控传入的同档敌军模板生成转敌副本，保留原培养，不携带仓库或正式支援，临时装备不可掉落。回归恢复冻结数据，不重新 make。先前休养计时和成长序列保持，不补级。

物品按现有工作树缺少实例协议的情况约定交接。bag、items、runes 为数组，equipment 为槽位字典，mount 为单个物品。同一角色多个槽位引用同一实例时请提供相同 uid。personal、unique、detachable=false 随冻结角色封存，temporary 丢弃。camp.inventory 为数组时直接移入，为计数字典时字符串按数量累加，完整字典放到 camp.returned_items 等主控逐件接收。Trial 中 weapon 等扁平战斗字段只作面板，不重复生成物品。主控如用其他库存结构须先映射，已扣除或回收的物品不要重复提交。

## 验证

Godot 4.8 依次运行 `--headless --path game --import`、`--headless --path game --script ../tests/council/test_consequences.gd`、`--headless --path game --script ../tests/council/test_council.gd`。使用内存中的 Company、Trial 和序列化副本，不接触玩家存档。
