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

- `list(camp,id=0,include_common=false) -> Array` 默认只列已登场的剧情组合，id 可限定个人。含默契时全员最多 561 对，实际队伍互斥由名册决定。只读 `info(camp,a,b) -> Dictionary` 未登场返回空。包含 names、title、category、rank、level、points、next（封顶为 0）、rate（百分比）、earned、limit、sources（当战各来源倍率前原始点数）、states、active、choices、path、tag、token、s_free、star_free、duo（名称、能力方向、条件）、duo_ready（剧情资格）、memorial。战场的实际可用条件由 Duos.options 和 Duos.reason 提供。
- 渲染 choices 的 id/name/reason，非空 reason 禁用。执行 `choose(camp,a,b,id) -> {ok,text}` 后重新查询，`replay(camp,a,b) -> Array` 返回已读对白与选择。30/80/150 逐段 read，220 时以终段事件确认 star 或 S。恋爱候选到 A 后可 friend 或 court，ask 后 accept、later 或 decline，后者还须 reject 二次确认或 cancel 返回。S 双方排他，已锁定者其余分支仅保留友情。每人两位 A★，S 单独占位。可全程不恋爱，`single(camp,true)` 隐藏尚未确定的恋爱选项，false 恢复，已选友情、拒绝和终段不重置。
- `milestone(camp,event)` 由主控在既成剧情发生时登记。1-25 与 24-25 的 C/B/A 依次检查 truce、investigation、trial，终段分别还需 enemy_sword、reconciled。21-25、26-29、28-34 双人战技图鉴分别另查 trial、memory_restored、hospital。
- `award(camp,a,b,source,token:String,value=0) -> int` 返回实际点数变化。战斗 token 用回合字符串，dance 鼓舞、heal 需传实际治疗量、rescue/drop 救援放下各限每对每场一次。整备与剧情 token 用唯一活动编号，meal/walk/train 各 5，gift 传据点结算后的喜好点数 0–8，story 传 5–20，conflict 传扣点幅度 5–30。资源与物品扣除、活动限次由据点负责。memory 要求 a 在 14 章起首次加入，两次 token 为 "1"、"2"，固定同一伙伴各加 20。初始 C/B 可直接回看，普通默契自动升级。点数降低不抹去已读等级。
- `state(camp,id)`、`set_state(camp,id,status) -> bool` 使用 here 在队、rest 休养、away 离队、lost 失联、enemy 转敌、broken 永久决裂、dead 身亡。仅 here 可参与成长与作战。永久状态冻结且保留 S/A★ 占位及已读记录。失联不作阵亡处理。阵亡后 `mourn(camp,survivor,deceased) -> String` 记录一次悼词，空串说明不可用，之后可回看。

## 边界

118 组均有原创 C/B/A 短对白，终段按组合与选择追加。覆盖协攻、协防与个人代承。20 组双人战技的操作接口见下文。未实现婚礼、长篇个人事件、群星共鸣、敌军专属关系、完整结局、物品转移或离队剧情判定。未绑定时兼容旧战役，主控仍需接入整备选择、战场调用及存读回溯。

## 整备支援面板

主控在最上层的 1280×720 界面中创建并复用一个实例。传入当前成员的实际字典，包含 id、name。使用完整的 Company.members 与 Company.camp，保留对已故角色的关系登记。历史视角不开放当代整备。主控打开时停用下层输入，关闭时自行隐藏并刷新原面板、存档和行动点显示。

```gdscript
const SupportPanel = preload("res://skills/support_panel.gd")
var support := SupportPanel.new()

func mount_support() -> void:
    add_child(support)
    support.closed.connect(support.hide)

func show_support(unit: Dictionary, members: Dictionary, camp: Dictionary, cleared: int) -> void:
    support.open(unit,members,camp,cleared)
```

- 鼠标点击、滚轮翻阅，右键返回。方向键或 WASD 切栏选项，Tab 或 Q/E 换页，Enter 确认，Esc 返回。手柄十字键或左摇杆、LB/RB、A/B 对应操作。面板隐藏后忽略事件。
- 支援交流提供逐段对白、恋爱或友情、拒绝确认、暂缓、全军单身、悼念、后期回忆和整备活动。协同设置对当前角色生效，优先伙伴取所选对象。回看只读。营地散步与共同用餐每对每项每周期仅一次，确认且实际增长才扣 camp.ap 一点。食堂第 4 章后可用，周期号优先用 camp.cycle，缺省用 cleared。其他设施如复用同类活动须传相同 token。主控仍负责发放行动点与训练、物品及礼物结算。

## 双人战技

`const Duos = preload("res://skills/duos.gd")`。按前文先完成 Arts.prepare、Bonds.prepare、Bonds.bind 和 Bonds.begin。仅用于战役，关卡 rows 需是可修改的本场数组副本。发起人 a、伙伴 b、目标 d 都从同一份 army 取值。

```gdscript
var choices := Duos.options(a,army,camp)
# 选项的 partner 为整数 ID。self 为真时 d = a，否则选择敌方目标。
var reason := Duos.reason(a,b,d,rows,army,camp)
if reason == "":
    var forecast := Duos.preview(a,b,d,rows,army,camp)
    # 仅在玩家确认后推演并执行以下部分。
    var events := Duos.resolve(a,b,d,rows,army,camp,rng)
    for e: Dictionary in events:
        by_id[e.target].hp -= e.damage
    Duos.commit(army,events,rows)
    Bonds.record(camp,events,turn)
```

- options 每项含 id、name、description、partner、self、linked、reason、cost。非空 reason 表示当前禁用，选定目标再检查 reason 方法。preview 非法返回空字典，resolve 非法返回空数组且不掷骰。preview.steps 展示全中无暴击路径，remaining 为所有 ID 对应的最终生命（包含治疗）。范围支援不带攻防面板。攻击型复用 Arts._run 的命中、反击与保护规则，禁止速度追击与普通协攻。联击在主攻后、普通反击前插入一次，伙伴事件 linked=true。法术溅射独立判命中，禁止暴击、反击和追击。
- 每对每战一次，双方在队存活可战，相距 1–3 格，需满足图鉴支援与剧情条件。发起人未行动，伙伴即使已行动也可参与，须有一次协同。联击双方都要够到目标，非联击攻击只检查发起人。基础费用双方各 2 耐久，有限攻击法术各 2 次，基础法器 2 法力，龙形 battle.energy 1，沿用缺耐久旧档和无限武器免费约定。发起即锁定双方费用，落空、提前击杀或先制反击致死也会支付。龙形需 kind=dragon，双龙需双方 flying，建筑与重甲由 building、armored 标记。数值为本轮原型，具体 20 项说明见 Duos.EFFECT 和图鉴。
- event.effect=true 的记录为战后效果，无独立命中、暴击或武器演出。主控只扣 damage，先不要移除阵亡成员。Duos.commit 已调用 Arts.commit，统一结算资源、发起人 acted、伙伴 assisted、每战标记 battle.duos、治疗、净化、增益、限移和森林。勿再调用普通提交或自行回血。Bonds.record 结算协同和有效治疗点数。回溯还需恢复 rows。重入地图事件若重建 rows，须重放保存的森林格变化，地形只在本战持续。
- 移动可达计算用 Duos.movement(u) 替代直接读取 mov 以应用 battle.move_limit。每个阵营阶段开始仅调用一次 Arts.reset_phase，清除本方上轮增益及对方限移、异常。地图画面在 terrain 事件后刷新。新战清空 battle，战中存读保留它。

## 独立核验

Godot 4.8 在 game 目录导入后运行 `--headless --path game --script ../tests/bonds/test_duos.gd`、`test_panel.gd` 和原有 `test_bonds.gd`。窗口复验使用 `--path game --rendering-method gl_compatibility --resolution 1280x720 --script ../tests/bonds/test_panel.gd`，生成 tests/bonds/screen_main.png、screen_dialogue.png、screen_settings.png。测试采用独立夹具和视口输入，未验证物理手柄，未接主控场景或整包。
