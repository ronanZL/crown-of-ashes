# 第十一至十六章接入说明

入口为 `res://content/council/operations.gd`。仅第十六章表决确认后写 `flags.route`，值 A、B、C 或 S，和第九章的 `route9` 独立。主控可直接用 route 选择第十七章。第十六章没有敌军，不能按全灭自动结束。

## 五个入口

- `chapter(index, party, flags, make)` 返回与 march 相同的字段。传入完整、按出击优先级排列的当代队员数组，主控保留留守者。首位王子，十三章优先莉赛特及可出场的罗兰，十四章优先米蕾雅。最多 16 人。入队记 joined_NN，dead_NN、refused_NN、left_NN、absent_NN 排除死亡、拒绝、离队、负伤等缺席者。缺少罗兰时由守军断后。第十五章只用 41–48 八名历史人物，领队 41，切勿将战损、经验和物资写入当代。第十六章由王子一人走动。
- `event(index, phase, actor, army, flags, turn, make, answer)` 沿用 enter、action、round、choice。回合从 1 起，行动结算完传真实行动者，敌方全员结束传当轮 round。进入议会时 enter 直接呈现可选议案。展示 message 和最多五项 choices，提交 id 后可能紧接下一道选择。模态期间暂停推进。保存 army、flags、阶段与回合，恢复 operation_pending 时用空答案重取选项。round_N、result_N 抑制重复结算，重试须恢复章首快照。战斗中只按 result 判胜败，领队倒下优先失败。
- 每步刷新 `markers(index, flags)`、`rows(index, flags)`，地形变化后重算移动和攻击范围。坐标从 (0,0) 到 (19,14)，地标在该格结束行动触发。每名敌人行动前调用 `enemy_goal(index,u,flags,turn)`，(-1,-1) 走普通战术。十一章停战会从 army 移除 107–112，不能按击杀结算。

## 路线查询与证据

`Ops.eligibility(flags)` 是只读查询。以 A、B、C、S 取各项的 name、ready、eligible 和 missing（中文缺项数组）。ready 表示可在议席提出，eligible 表示附加的主动提案也已满足。S 只有在条件齐全后主动选择 S 才写 sharing_proposed，撤回时清除。二次确认再次核验，未确认不写 route。

`Ops.checklist(flags)` 返回 power、reform、papers、towers、seals，各含 count、required、done、remaining、met。另有 research_open、plan、executor、proposed。超出门槛后 remaining 仍列可选线索。查询不发奖励、不改变选择。

| 案 | 条件和来源 |
| --- | --- |
| A 复仇的王冠 | 始终可选 |
| B 染血的黎明 | forced_levy 十一章强征、council_threat 十三章封卷、military_expanded 四章扩权、forbidden_magic 十四章禁术，四选二。帝国视角的征粮不算王子的命令 |
| C 无王之国 | transfer_verified、valley_ready、ridge_ready、local_autonomy 全部完成，均在十四章 |
| S 群星之约 | 三份资料、至少三条调查、至少三方支持、shared_plan、shared_executor 和主动提案。与恋爱、隐藏角色、二周目、是否宽恕卡西乌斯无关 |

- 资料为 eighth_ruins（八章）、eighth_archive（十三章）、eighth_history（十五章）。十四章卷宗能补前两项，十五章离开记忆前可临摹，十六章卷宗可补全部。调查为 tower_abbey、tower_elm、tower_capital、tower_forest。十四章和十六章的调查台都能补查。补查逐项操作，不自动注入。
- 支持为 kingdom_support（十三章护证与存档）、empire_support（十一章停战救村）、church_support 或 prisoners_saved（五章救囚，合计一方）、federation_support（九乙或商路委托）、nord_support（猎场委托）。十四、十六章均可补商路与猎场。第九章走北线也可取得联邦支持。
- 三份资料及三条调查齐全即开放公共研究台。先定上限分摊方案，再指定 engineers 普通工程组或 mist 雾民代表。若据点已完成个人执行人任务，可传 personal。S 仍须满足三方支持。
- 十六章可在初始议案选返回，走到案台 (5,7) 查看单案缺项。卷宗 (5,4)，调查 (5,10)，商路 (10,4)，猎场 (10,10)，研究台 (10,7)，印信 (15,4)，白榆证词 (15,10)，王子到议席 (15,7) 表决。所有未完委托与招募应在确认前处理。B 线写 rebellion、rebel_leader（18 或地方代表 0），在队的莉赛特写 left_18。确认时可交还军权或拒还。拒还写 emergency_retained，在队罗兰写 left_02 与 roland_departure。roland_rank 为 A、A★ 或 S 且 purges_stopped 时 retire，其余 rebel。主控按 Q242 冻结离队者、移交物资，并据 route 接入 Q157 的终局指令。

## 战场与当代据点交接

**第十章后** 继续处理 march_visitors。elm_survivors 的 elm_school、elm_forge、elm_clinic、elm_pier 对应学舍、工坊、诊所、东桥证词，用于十一章引子、十三章证人和议会。没有证人时有档案抄本。

**第十一章** 在 (5,7) 选 canyon_order。truce 撤走帝国军，架设 (8,7)、(9,7) 中桥。到 (11,4)、(11,10) 救村后王子到 (17,7)，记 village_saved、empire_support，信望加五，veronica_score 加二。pursue 须击破 112 后王子到东哨。第八轮末封峡失败。三方交火沿用两队控制器，复仇军 101–106 和帝国军 107–112 在轮末由距离最近的一对互耗至多四点生命，保留一血，不生成第三套 AI 或额外击杀经验。粮仓 (5,4) 可强征回复八点生命，信望减十五。章后据点开放「灰烬中的幸存者」，阿尔文能否共存还要记录区分军民与报复行为。

**第十二章** (5,10) 取 aid_order，击倒敌将 112 后王子到 (17,7)。marshal_fate 取 trial、exchange、investigate、execute。处决二次确认并写 dead_25，其他程序不代表正式加入。战俘 (5,4) 写 captives_housed，可承诺 no_reprisals。皇女 (9,7) 写 veronica_talk，(11,4) 北境证据、(11,10) 未处理的降兵各可补一次，沿用 north_evidence、north_prisoners 和 veronica_score。已杀降不能回补。章后读取 veronica_ready，至少五分、有救村和对话、无 massacre，处决元帅时另须安置俘虏并承诺不株连。由据点核对实际名册后招 21。

**第十三章** 主线加入 18。保存两位证人 (13,4)、(13,10) 和档案 (10,7)，获 kingdom_support、calculation_core，信望加五。敌军连续三轮占未取档案则败。查 (11,4) 署名和 (11,10) 税册。王子到 (16,7)，publication 取 public、limited、seal，写 capital_inquiry。章后开放使团与责任听证。双人共存须此前救村、拘押公审、保护证人与档案并公开，另需复仇军支线、两项个人任务、高信望及正式听证，不能仅按单个标志授予 24、25。

罗兰有三条撤离路径。任意人开 (5,4) 侧闸，罗兰到 (2,3)，搬运时识别行动者 carrying 为 2。或 roland_promise 为真且 father_daughter_rank 达 A，艾琳娜在罗兰相邻格结束行动。或先撤两证人，再让不同单位到 (6,4)、(6,10) 操作双盘。roland_rescue 分别为 gate、promise、winches。第四轮末提醒，第八轮末侧廊塌陷并移出通道占用者。提前结案可继续营救，明确放弃才写 roland_sacrifice 和 dead_02。期限到仍可选失败回溯。普通战败由主控死亡模式处理。没有罗兰时不触发剧情牺牲。

**第十四章** 主线加入 19。测双泉 (7,4)、(7,10)，架桥后在 (11,7) 验证转移。谷地 (5,3)、山脊 (5,11)、村议 (5,7) 给自治条件。塔根 (12,3) 取调查，工坊 (13,11) 记 memory_core、dragon_forest、queen_translation，禁术 (15,4) 可削弱敌方力量。猎场 (15,10)、渡口 (10,4)、卷宗 (10,10)、调查 (13,7) 提供补查与委托。王子赴 (17,7) 见伊蕾娜，记 queen_found。章后核对龙石、核心与元帅任命期限，正常任命截至此时，高支援可延至表决前。

**第十五章后** 仅保存古代事件旗标。点亮七座塔基，(16,7) 抄录，绘图师 41 到 (18,7) 提交方案，ancient_vote 固定为遭到否决。返回当代再做最后整备与议会补查。古代提案不能代替王子本人的 sharing_proposed。

## 验证边界

Godot 4.8 先运行 `--headless --path game --import`，再运行 `--headless --path game --script ../tests/council/test_council.gd`。测试包含逐项资格子集、双重确认与存读、跨章隐藏线、罗兰三条撤离及塌陷、各失败条件。另用 Trial 增强替身与 M2 Board、Tactics、Combat，种子 47 运行六张图的逐轮移动与交战。正式单位与特技平衡、控制器、据点个人任务、物资回收、终章与整包由主控联调。
