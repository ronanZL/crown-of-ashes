# 支援关系接入

静态预载 `const Bonds = preload("res://skills/bonds.gd")`。存档只需随军团保存 camp.relationships、单位 arts 和 battle。没有全局单例，也不访问玩家文件。所有角色参数使用整数 ID，配对键统一为小 ID 在前的字符串（例如 7-19）。持久化数据内部采用字符串键。

## 一场战斗

```gdscript
Bonds.prepare(camp, members, chapter)
Bonds.begin(camp, battle_id)
Arts.prepare(army, chapter)
Bonds.bind(camp, army)
# 阶段开始时调用 Arts.reset_phase(army, team)，读档时不要重置。
var forecast := Arts.preview(a, d, rows, army, art_id, assist)
var events := Arts.resolve(a, d, rows, army, rng, art_id, assist)
for event: Dictionary in events:
    by_id[event.target].hp -= event.damage
Arts.commit(army, events)
Bonds.record(camp, events, turn)
# 每轮结束，最后一轮可合并通关奖励。
Bonds.round_end(camp, army, turn, victory)
```

- `prepare(camp, members, chapter)` 幂等登记 Company.members 的正式角色。临时视角请勿传入，temporary 或敌方自动跳过。旧档没有记录时按单位 joined_chapter 或当前章认定首次加入时间，dead 布尔值可初始化死亡。实际退队、剧情身亡、负伤与回归由主控依据模式调用 set_state，不能用瞬时 HP 代替永久状态。旧档有独立死亡、离队名单时先将这些历史成员一并登记，再设置状态。不会因为这张图没出击就冻结角色。
- `begin(camp,battle_id:String)` 接收每场不同的稳定编号。同编号重入保留明细。战前、招募后、读档后及关系或状态变化后调用 `bind(camp,army)` 更新 battle.bonds 等级快照和 battle.absent。升级普通默契后可重绑立即生效。未绑定沿用旧的罗兰与艾琳娜 B 支援。不要对历史视角复用当代快照。
- `record(camp,events,turn)` 只传实际结算事件，在移除阵亡者和冻结关系前执行。记同敌攻击、命中协攻、有效协防、代承。同对同回合同来源去重。通关时再次调用 `round_end(camp,army,turn,true)` 可补发共同出击，不会在同一轮重复计相邻。回溯要一起恢复 camp、army、回合、战斗编号和随机状态，丢弃旧事件重新推演。
- 按实际 source/target 查单位，不要假定只有攻击者与防守者。协攻事件含 assist=true、partner（主攻 ID）。协防事件含 guard_id（援手）、prevented（减伤），援手不扣血。代承事件的 target 是罗兰，covered 是原目标，hit_rate、crit_rate 已改按代承者计算。save_id 为消耗觉醒保护者。Arts.commit 统一收费和标记。预测 steps 是假定命中且不暴击的实际顺序，branches 各击的 normal/critical 为协防前提下的伤害与援手，暴击率零时 critical 为空。各击分支按此前无暴击路径计算，未截到剩余 HP、未执行致命保护。理论面板仍按初始目标显示，实际受击及余血看 steps。
- `configure(camp,u,priority_ids,policy,assist,reserve=0,cover=true) -> bool` 设置最多两名优先伙伴、协防策略、是否允许担任援手、保留资源、是否允许罗兰代承。界面读取 `tactics(u)`、`Bonds.POLICIES`。单次指定主攻者 battle.helper_id，用后主控清除。支援倾向按距离选前两位，普通默契占位。直接用 `Bonds.aura(u,同图友军数组,[])` 取修正，其中 heal 是受治疗加值、mastery 是师徒熟练加成百分点，留给对应结算模块。
- 相邻 B 以上剧情伙伴协防，攻防共享己方阶段一次。active 积极、normal 常规、danger 危急、lethal 致命、off 禁止。罗兰 25 级起为相邻低于三成生命的友军代承每轮一次，35 级减伤三成。罗兰、艾琳娜个人任务完成后设置本人 arts.awakened=true，分别保护代承自身及相邻 A 以上同伴。battle.covered 己方阶段刷新，battle.saved 每场一次。

## 整备与剧情

- `list(camp,id=0,include_common=false) -> Array` 默认只列已登场的剧情组合，id 可限定个人。含默契时全员最多 561 对，实际队伍互斥由名册决定。只读 `info(camp,a,b) -> Dictionary` 未登场返回空。包含 names、title、category、rank、level、points、next（封顶为 0）、rate（百分比）、earned、limit、sources（当战各来源倍率前原始点数）、states、active、choices、path、tag、token、s_free、star_free、duo（名称、能力方向、条件）、duo_ready（剧情资格）、memorial。不可把剧情资格当作可用战技按钮。
- 渲染 choices 的 id/name/reason，非空 reason 禁用。执行 `choose(camp,a,b,id) -> {ok,text}` 后重新查询，`replay(camp,a,b) -> Array` 返回已读对白与选择。30/80/150 逐段 read，220 时以终段事件确认 star 或 S。恋爱候选到 A 后可 friend 或 court，ask 后 accept、later 或 decline，后者还须 reject 二次确认或 cancel 返回。S 双方排他，已锁定者其余分支仅保留友情。每人两位 A★，S 单独占位。可全程不恋爱，`single(camp,true)` 隐藏尚未确定的恋爱选项，false 恢复，已选友情、拒绝和终段不重置。
- `milestone(camp,event)` 由主控在既成剧情发生时登记。1-25 与 24-25 的 C/B/A 依次检查 truce、investigation、trial，终段分别还需 enemy_sword、reconciled。21-25、26-29、28-34 双人战技图鉴分别另查 trial、memory_restored、hospital。
- `award(camp,a,b,source,token:String,value=0) -> int` 返回实际点数变化。战斗 token 用回合字符串，dance 鼓舞、heal 需传实际治疗量、rescue/drop 救援放下各限每对每场一次。整备与剧情 token 用唯一活动编号，meal/train 各 5，gift 传据点结算后的喜好点数 0–8，story 传 5–20，conflict 传扣点幅度 5–30。资源与物品扣除、活动限次由据点负责。memory 要求 a 在 14 章起首次加入，两次 token 为 "1"、"2"，固定同一伙伴各加 20。初始 C/B 可直接回看，普通默契自动升级。点数降低不抹去已读等级。
- `state(camp,id)`、`set_state(camp,id,status) -> bool` 使用 here 在队、rest 休养、away 离队、lost 失联、enemy 转敌、broken 永久决裂、dead 身亡。仅 here 可参与成长与作战。永久状态冻结且保留 S/A★ 占位及已读记录。失联不作阵亡处理。阵亡后 `mourn(camp,survivor,deceased) -> String` 记录一次悼词，空串说明不可用，之后可回看。

## 边界

118 组均有原创 C/B/A 短对白，终段按组合与选择追加。覆盖协攻、协防与个人代承。20 组双人战技只提供图鉴和剧情资格，未执行地图或战技效果。未实现婚礼、长篇个人事件、群星共鸣、敌军专属关系、完整结局、物品转移或离队剧情判定。未绑定时兼容旧战役，主控仍需接入整备选择、战场调用及存读回溯。
