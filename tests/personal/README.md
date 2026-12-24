# 个人任务与战场接入

入口为 `const Q = preload("res://personal/quests.gd")`。以下接口均为静态方法。单元测试使用虚构名册、内存快照和当前工作树原有成长、职业模块，不读写玩家存档。

## 整备

```gdscript
var notices := Q.sync_party(company.members, company.camp, cleared, facts)
var view := Q.panel(member, company.camp, cleared, facts)
for action: Dictionary in view.get("actions", []):
    # 按 action.name 绘制，reason 非空时禁用并显示原因。
    if selected_id == action.id and action.reason.is_empty():
        var result := Q.execute(member, company.camp, cleared, facts, action.id)
        message = result.message
        break
```

- `cleared` 为已完成章节，含表决结果时传 16 或以上。旧档先运行 Growth.prepare，清理上一场 battle 后进入当代整备。整备进入、重返、补证、入队或表决后调用 sync_party，返回按 ID 排序的首次开放和觉醒通知数组，每条含 id、type、text。单人调用 `Q.sync(u,camp,chapter,facts)` 可更新已离队等不在 members 中的人。历史视角用 historical=true，禁止把当代队伍覆盖为历史队伍。
- panel 只读，返回 name、quest、scene、choices、chapter、reward、status、started、done、choice、skill、stage、stages、awakening、awakened、route、gear、actions。个人技等级为 0 至 4，阶段文本按顺序累积，同项取最高。专武另有 tier、equipped、item，晨誓有 seals。对未发现的人不要构造名册调用面板。
- execute 每次重验，返回 ok、message。start 调查，finish0 或 finish1 记录所选结案，两个叙事选项同奖。机关、调查和支援事件可直接调用相同入口，不能绕过锁。奖励写入 unit.personal.reward 和 unlocks，其他模块可按 `Q.completed(camp,id)` 查询。体格、觉醒、档案、锻造、商店、专武由本模块登记，camp.personal.advanced_forge 和 shop 为设施开关。未提供具体数值的特殊职业、坐骑、法术、图纸和指令是解锁资格，需对应模块消费，并非背包实物或已加入战技列表。
- flags 由主控从真实剧情转换，下列键是本模块输入，不修改 Company.choices。chapter 限制及每人场景见 stories.gd。camp.in_battle 禁止整备，id 为 41 以上、temporary、敌人不能领个人奖励。dead_02、refused_02、departed_02、resting_02、visitor_02 等按两位编号扩展，优先级依次降低。离队时冻结个人数据，专属物随身，转敌不传给 sync。死亡时先传死者数据和 dead_XX 记录唯一遗物名到 camp.personal.memorial，普通物品回库留给战损模块。memory 追忆只发公共档案。失联用 departed，禁止提前记死。艾琳娜在 dead_02 时用遗信版本。
- 20、24、25 在押或访客可用同 ID 的 Roster.make 临时数据并传 visitor_XX=true（勿标 temporary），camp.personal.records 保存结案，正式入队后 sync 补个人奖励，访客不可换装。20 需 orders、survivors、intervention、elm，24 需 capital，25 需 capital、aid、prisoners、spared。共存另传 coexist、public_trial、published，先结 24。Q.milestones(camp) 仅返回 gareth、roland、alvin、cassius、history、ancient 个人条件，Q245 仍须父女 A 与场内对话，Q228 仍需其他证据和听证。
- 第 16 章表决后只传实际 council_route，值 A、B、C 或 S。首个结果锁定，读取无该键的后续章节仍保留。与个人任务 01 和等级光环独立。回溯连同 camp、成员、当前 army、阶段序号、随机状态恢复，切勿只撤销任务文本。
- 切关先调用 Growth.carry，随后对每个同 ID 成员调用 `Q.restore_slot(old,fresh)` 再 sync。restore_slot 保留已装备专武、原耐久或换下后的替换武器，不影响整关位置和复出规则。如果整合后的装备模块已按实例恢复，应只用一处恢复逻辑。

## 专武

01 至 03 识别现有武器，其余完成任务后 claim → equip，remove 换回原武器。旧版莉赛特使用 unit.staff 杖槽，Gear 行囊版使用平铺主武器槽，换下后恢复法器。个人保管栏 stored、备用栏 spare 与转职保管栏 career.reserve 分开，转职后调用 sync。前 3 人没有备用武器时，整备装备层可传已检查所有权与等级的普通武器数组和下标给 `Q.Gear.store_with_replacement(u,bag,index)`，成功时消耗该数组项并收起专武。该接口使用 Trial 平铺武器字段，只接受已验证的整备输入。

`Q.Gear.owner(weapon_name)` 返回所有人 ID，普通物品为 0。交易、偷取、转交、附魔、通用锻造与回库入口以此排除专属品，避免转职时元数据缺失造成复制。item 为只读预览数据，不能当物品发放。无相、金雀、赎罪最终战技用 `Q.Gear.art(u)`，字段 hits、durability、attack、hit、min_range、max_range、follow、reason，战技层整次扣费一次。

## 战场和回溯

- `Q.Battle.begin(army,battle_id)` 在开战、新增援或读入旧战场时调用。battle_id 为每场稳定的唯一字符串，读档保持不变。仅重置 unit.battle.personal。每个阵营开始调用 `Q.Battle.phase(army,team,phase_id,natural_ids)`，phase_id 是本场递增整数，同一阶段重复调用不会再恢复。natural_ids 含在自然格上的单位 ID。每次完成行动后调用 `Q.Battle.end_action(u,waited,moved)`，鼓舞只应重置 acted，不能重新 begin 或 phase。
- `Q.Battle.command(u,current_actor_id)` 读取当前指令。空字典表示没有主动，reason 非空禁用。调用 `Q.Battle.use(army,current_actor_id,targets,context)` 返回 ok、message、id。控制器保证当前本人行动且尚未终结，执行前做快照。Q157 四项均不占移动、攻击、特技槽和资源，返回后保留当前已走格数。A、B、C 范围含本人，S 按选择顺序传二至四个不同 ID，可含本人。C 的 free_path 只将原本可通行的普通地形费用降至 1 并忽略控制区，不能开放碰撞格、墙或水面，已结束的行动不受益。A、S 下次己方阶段开始失效，B 阶段结束失效，C 行动或阶段结束失效。
- 02、03 自动保护见下。10 净化使用 unit.battle.cleansable 字典，不可净化状态放别处。13 指定一名相邻友军，主控验证地形并传 swap_legal=true，成功后已换位并置 acted。16 的 remote 允许本次行动访问仓库。18 指定一名三格内同伴，对异常先调用 `prevent_status(target,resistible,commit)`。19 传 terrain_legal 与 cell，读 battle.personal.terrain 和 terrain_turns 作为自然格覆盖，存续三轮。20 的 stance 双防修正在 modifiers 内。21 攻击后、普通再移动前使用，读取 post_move=2，移动后终结，普通再移动已用时也须将 post_move 置为正数。25 的 no_counter 禁止普通敌军反击。26 能量耗尽后延长一轮，dragon_sealed 禁止龙化。
- `Q.Effects.modifiers(u,foe,army,ctx)` 是只读查询，非战斗查询可传空 foe。基础数值键均为增量。wt 在算攻速前应用，mag 仅作用魔力，attack 加攻击，damage 加该击伤害，flat 为受击固定减免，reduction、ignore_def、drain_pct、parry_pct、parry_chance 为百分数。follow_gap、crit_factor 为替换值，might_factor 与其他有效倍率取高。视野、控制区、费用折扣、龙形、再移动等按返回字段应用。
- ctx 可传 active、moved、straight、distance、original_weight、magic、incoming_magic、first、counter、faster、speed_follow、can_follow、active_art、guarded、enemy_phase、dodged、parried、building、forest、cover、natural、fog、weather（wind/rain/snow）、element（fire/dark）、burning、debuffed、secret、eligible_common、advanced、spell、eligible_gold、ordinary、art、avenging。dodged 和 parried 只对本战下一次反击生效。avenging 由主控对照上一敌阶段受击记录判断。费用只对合格普通物品或非剧情非刷取收入生效，同类优惠取高。
- `Q.Effects.event(kind,u,target,army,ctx)` 只在实际事件提交一次，无目标传 {}。每场防御交战前 defend 一次，主动攻击后 attack，受伤者 hurt 指向攻击来源。命中 hit 传实际 damage 和 push_legal，击杀 kill 传 canto、ordinary、strategic、spell，施法 cast 返回 free_cast，成功施加状态 status 传 extendable。治疗先加 modifiers.heal，实际恢复后 heal 传 before_hp、single。其余事件为 inspire、rescue、drop、chest、transform、death、summon。death 以莫尔迦娜为 u，阵亡者为 target，summon 传 legal、count、elite。返回的 push、return_mov、refund_spell、extra_turn、material、summon 由调用方执行，drained 已实扣恢复，禁止重复加血。额外移动须检查再移动资格和上限。
- 命中后依 Q275 只选一次 `Q.Battle.guard(original,army,commit)`，返回实际受击 ID。用实际受击者重算防御与减伤。玄岚招架由战斗层独立 1RN。先算协防，再把尚未按 HP 截断的最终伤害传给 `Q.Battle.split(actual,army,damage)`。shares 字典每项直接扣对应成员 HP，不再触发任何拦截、反伤或致命保护。剩余 damage 传 `Q.Battle.lethal(actual,army,damage,ctx,commit)`，ctx 中 guarded 表示代承，elena_support 为艾琳娜与实际受击者等级，roll 为凯尔 0 至 99 的独立 1RN。返回 source 为保命者或 0。主控只写一次实际 HP，已有保命生效时跳过。预测用深拷贝 army 串行模拟各段并在副本提交次数，不消费实战随机流。伤害、阶段、事件不可在动画回调里再调用一次。

## 重叠与待定参数

本工作树只含 c804b95 基线的 Combat、Growth、Careers。Combat 已处理攻速、地形、枪弓有效、斧保底和首击、剑追击、2RN 命中、暴击，个人模块只给差量。成长层已有托比门槛与伊芙核心槽，不在此重复加。合入主控的 Arts、支援、经济与装备实现未在本树运行。接入时核对主角和巴尔德光环、罗兰代承、艾琳娜保护、布鲁诺减重、亚修追击、拳套回避、协防与减伤上限、武器特效、吸血、治疗、经济折扣和战技次数，每个来源只留一个结算点。

未定内容包括绝大部分任务开放章和调查选项、特殊指令未注明的范围与时长、加雷斯守势双防 +4、普通召唤耗 1、奋勇一击命中 +15 与攻击 +3、三件样例外的专武数值、武器耐久 25 与最终战技参数。晨誓按 4、8、13 章解封，其他专武暂按任务、15 级、25 级各升一段。个人事件采用整备调查和结案，未制作独立地图、演出或 UI。


## 个人成长面板

```gdscript
const PersonalPanel = preload("res://personal/panel.gd")
var personal_panel := PersonalPanel.new()

func setup_personal() -> void:
    add_child(personal_panel)
    personal_panel.closed.connect(func() -> void:
        personal_panel.hide()
        # 主控在此刷新军团行、恢复上一层与输入。
    )

func show_personal(member: Dictionary, camp: Dictionary, cleared: int, facts: Dictionary) -> void:
    # 主控先关闭旧层输入，传入实际名册与据点字典。
    personal_panel.open(member, camp, cleared, facts)
```

open 只生成预览。整备进入时仍需主控调用 sync_party，实际选择走 execute 的二次校验。返回发出 closed，由主控 hide。绑定的单位和 camp 会在操作成功时原地更新，主控在保存与回溯时同时处理这两份数据。查看条件列出所有前置项，灰色按钮不可执行。对话的阅读位置不入档，调查进度与结案选择保留，遗信版按结案时状态回看。每人两条叙事选项互斥，结案前确认框默认返回重选，奖励相同。已完成可重温，不会再次授奖。

| 输入 | 选择 | 确定 | 返回 |
| --- | --- | --- | --- |
| 鼠标 | 悬停 | 左键按下并在同一按钮释放 | 右键或返回按钮 |
| 键盘 | 方向键、WASD、Tab、Shift+Tab | Enter、空格 | Esc |
| 手柄 | 十字键、左摇杆 | A | B |

### 条件映射

| 条件 | 主控传入的值 |
| --- | --- |
| 章节 | cleared 为已完成章节。每项任务开放章在 stories.gd 的 chapter 中 |
| 队伍 | 默认传正式队员。dead_XX、refused_XX、departed_XX、resting_XX、visitor_XX 为两个数字的角色编号。historical 或 camp.in_battle 禁止当代整备 |
| 加雷斯 | orders 运输令、survivors 幸存名单、intervention 有限干预、elm 白榆城调查 |
| 阿尔文 | capital 王都责任调查 |
| 卡西乌斯 | capital、aid 援助批示、prisoners 安置俘虏、spared 留命。coexist 为真时另需 public_trial、published 和阿尔文个人任务结案 |
| 议会与分路 | 实际 council_route 决定 01 军令。22 与 23 的互斥由招募和章节模块确定，面板提示并沿用真实成员身份，不新增入队判定 |

### 装备边界和验证

Gear 平铺字段为 weapon、kind、mt、hit、wt、crit、min_range、max_range、magic、durability、max_durability、forge、price、item_key、rune、light_delta、bound、required。专武使用空 item_key、bound 为角色编号。当前槽的 wt 含 gear_bonus.wt，其余容器用武器原重，armor、accessory、mount 不随换武器移动。个人保管栏与普通武器互换，行囊 bag 或仓库 camp.spares 内的专武按原下标换入换出，保留耐久。没有备用武器时卸下会选行囊中第一把符合职业、熟练度和绑定要求的普通武器，界面先显示名称。领取前检查当前装备、bag、camp.spares、个人保管栏和转职保管栏，多份或错误绑定会禁用操作。外部仓库仍须禁止复制与交易绑定物品。

在仓库根目录用 Godot 4.8 运行 `--headless --path game --import`、`--headless --path game --script ../tests/personal/test_personal.gd` 和 `--headless --path game --script ../tests/personal/test_panel.gd`。窗口验证使用 `--windowed --resolution 1280x720 --path game --script ../tests/personal/test_panel.gd`。可将环境变量 PERSONAL_SHOTS 指向已有临时目录保存 11 张窗口渲染截图。输入为视口注入的键鼠和手柄事件，装备以当前 Gear 契约的独立夹具验证，实际硬件和跨分支整合仍由主控验证。
