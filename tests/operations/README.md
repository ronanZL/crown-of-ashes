# 断桥、北境和旧垒联调

入口是 `res://content/frontier/operations.gd`。用 `chapter(index, party, flags, make)` 生成新战斗，传入按出场优先级排序的完整当代名册，保留未出场者。第二章固定 1、6，最多先上六人。第四章固定 1、8、9，含最后应征最多八人。第三章仅有 21、41–44，禁止将这场战斗的单位写回当代军团。

开场调用一次 `event(index, "enter", {}, army, flags, 1, make)`。行动完整结算后传 `"action"` 和实际行动者，每轮敌军结束传 `"round"` 和当轮编号（从 1 开始）。出现选项时冻结推进，用 `"choice"` 和对应 id 回复。存档要保留 army、flags 和所处阶段，恢复有 `operation_pending` 的快照时空答案重取选项。每次事件后从 `rows`、`markers` 重取地形和地标。敌人每次行动重算 `enemy_goal`，返回 (-1,-1) 时用普通战术。读档以保存的 army 为准。失败重试恢复章前快照，包括 flags，勿复用结算后的字典。

## 持久值

- `joined_06/07/08/09/32` 表示已入队。未加入、未死亡、未拒绝且名册中没有 7 时可在第三章后难民营补救。若仍漏招，第四章 enter 出现最后机会。接受记 `noel_enlisted`、`joined_07`，拒绝记 `refused_07`。角色构造仅调用传入的 make，Q237 的等级追赶需在整合时接入正式成长序列。
- `bridge_cut` 缺省为未下令，true 走下桥，false 走上桥。`refugee_steps` 是已走格数，`refugee_groups` 是剩余队数，`refugees_saved` 是最终抵达队数。三队全救时 `reputation` 加 5，旧档缺省为 40 加护村 5 及序章救民 5（若有）。
- `north_refugees/grain/prisoners/evidence` 分别为救难民、保种粮、收容降兵、查账，完整键均含 north_ 前缀。true 各加 1，false 依次加 0、−3、−2、0，累计在 `veronica_score`，玩家只见定性后果。后续可继续处理未完成的调查及善待降兵。`cart_steps`、`cart_hp` 缺省 0、3，遇袭写 `cart_damaged`，`grain_delivered` 为实送袋数，第四章传令兵按受损情况报告。
- `council_expanded` 与 `military_expanded` 互斥，支持议会即时给存活友军回复 5 HP，王室独揽军令可计入 Q271。内部使用 `round_N`、`result_N`、`delayed_ID` 避免重复结算。

## 可达路线与验证范围

第二章首轮王子到 (9,4)，埃里克到 (14,4) 接诺埃尔，另派同伴去 (13,10) 找亚修。贴身掩护难民，清理前方两格。上桥从 (6,4) 南下，下桥从 (13,4) 南下，均到 (2,8)。漏招可选择暂留。西岸被占、难民全部冲散或王子战败即败。

第三章护卫留在车旁，清理东行道路。沿路访问地标或等斥候逐轮报告。车毁后皇女到 (18,7) 报信仍能过关，皇女战败即败。第四章罗兰守 (11,12)，王子远离敌军，守军等敌近身再出击。第 2、4、6 轮末分别西、东、北来援。第 8 轮末才胜，失旗或王子战败优先判负。

`test_operations.gd` 的前半部分直接布置事件边界，后半部分以 Trial 角色替身、固定种子 47、M2 的 Board / Tactics / Combat 跑四场逐步对局。测试不读写玩家存档，不涵盖正式角色面板、主控界面、回溯和整包。
