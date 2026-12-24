# 终局战场联调

在仓库根目录运行 Godot 4.8，参数为 `--headless --path game --script ../tests/finale/test_finale.gd`。脚本不读写玩家存档。它先用固定种子 47 将正式名册样本培养至至少 27 级。每章重新创建样本，继承同线事件旗标。A、B、C 线取前 16 人，S 线取前 8 人。双方使用 Board、AI、Combat 走格交战，王子跟随地标，后队避免堵住狭道。随后单独预置局面检查边界。这里没有驱动主场景、支援、特技或全程经济，回合数只供复测参考。

## 接口与操作

主控在 17–19 章转发到 `res://content/finale/operations.gd`。与 March 一致，使用 chapter、rows、markers、enemy_goal、event。议会负责设置 `flags.route`，缺省 A。章节号仍为整数。chapter 使用正式名册工厂和传入的编队顺序，王子固定首位，总数最多 20。开场触发 enter；双方每次行动结算后触发 action；敌方结束触发 round。choice 传选项 id，选项最多三条。恢复时保留存档军队，依 flags 重建地形及地标。选择未决时重发 enter 可取回提示。每次完整行动后先判王子倒下，轮末先判同步，再判时限。

在地标结束行动触发。最后一个地标须王子操作，18S 除外。普通关卡不要求全歼。敌方主将守在要点旁，必须击败的主将见开场军令。下表回合来自独立实战。

| 线 | 17 章 | 18 章 | 19 章 |
| --- | --- | --- | --- |
| A | T8 点烽火、通粮道、上山口 | T9 冰闸与吊桥都操作后中桥开放，破将入城 | T5 取印、击败瓦尔德里克、夺冠 |
| B | T6 决定军权、拔旗、破帅入帐 | T6 河西喊话，打开北退路放行旧友，过东关 | T11 疏散两街、关闭两炮，王座劝降选流放 |
| C | T7 联络船工和矿队，到盟坛 | T8 开渠、救囚、破将过门 | T7 破双印、击败塞维兰、解除契约 |
| S | T8 取图与限流器，到工坊修复 | T8 南队先稳六七塔，北队点亮一二塔打开中门，中队夺三四五塔，守至下一轮末 | T11 调限流与分摊，王子撤权开门、击破核心、改写命令 |

18S 按编队顺序循环分配北、中、南，少于 12 人补临时工兵至 12，不需隐藏角色。战区之间有三格厚隔墙，队员带 `tower_zone` 0–2。每区药站可用一次，回复本区在世队员至多 12 生命。只实现战场独立补给，通用背包和跨区远程支援限制仍需主控在相应入口按分区处理。敌人结束行动占塔会熄灯，已打开的中门不会再次关闭。失守须重夺并重新守满一轮。某区无人且尚有暗塔立即失败。

## 交接旗标

除 route、route9、dead_XX、refused_XX 和 March 通用结果键外，以下为本模块采用的字段约定。需由主控将议会、支援及战损数据映射到这些字段。角色编号用整数，XX 是两位十进制。

- 入场读取 `retired_XX`、`departed_XX`、`rebels`（转敌编号数组）、`remedied`（已补救数组）、`permanent_break`（永久决裂数组）。`frozen_allies` 可按整数 ID 提供已离队的完整冻结单位，仍在 party 中者优先用 party。敌军用原培养属性和临时基础装备。冻结快照由外部保管，不在这里回库或发装备。
- 17B 军权选择写 `war_decree`（return / keep）、`resistance`、`resistance_leader`（lisette / council）。保留军权时，罗兰在场或有 joined_02 且在世则加入 rebels，同时有 `roland_support_a` 和 `purge_stopped` 则写 retired_02。莉赛特不参加 B 线我军。
- 18B 先喊话并开退路或破旗可选 spare / fight，写 `friends_decision`。放行时按补救和决裂判定 `friends_returned`、`friends_escaped`，19B 从原队伍或冻结记录恢复归队者。战败旧友记入 `friends_fallen`，非自动永久死亡，死亡模式由主控处理。无人叛离时由地方守军补位。
- 19B 有 `siblings_a` 且妹妹在世可在信使处关南炮。否则须手动关闭两炮。疏散两街并停炮可拘禁 prison 或流放 exile，直接强攻 storm 先警告，可取消。写 `resistance_fate`，妹妹在场时另写 `lisette_fate`，强攻写 dead_18。始终写 `history_rewritten`、`political_repression`。
- A 线写 `emperor_defeated`、`crown_taken`、`child_sacrifice_abolished`、`magic_tax`。C 线写 `ring_alliance`、`pope_defeated`、`contract_broken`、`towers_shutdown`、`local_autonomy`。S 线写 `device_repaired`、`towers_synced`、`magic_limit`、`shared_load`、`royal_release`、`balance_rebuilt`、`disaster_shared`。
- 各章记录 `round_N` 和 `result_N`，最终胜利写 `ending`（A/B/C/S）、`finale_complete`。后日谈由外部生成。
