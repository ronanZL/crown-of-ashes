# 法术与杖指令

入口为 `const Grimoire = preload("res://spells/grimoire.gd")`。本模块不创建场景，不写玩家文件。所有公开方法均为静态方法。当前工作树的行囊、地图和战斗主循环尚未切换到这些入口。

## 行囊与整备菜单

预载 `const SpellCommands = preload("res://spells/commands.gd")`。菜单只依赖传入的会话对象，不预载 Match。使用以下两个调用后直接 return，避免父菜单重复记录行动、结束单位或覆盖消息。

- 战场行囊在原有 ask 返回后先恢复 mode 为 selected 或 moved。选中法术与杖时，在行囊通用 record_action 之前调用 `await SpellCommands.choose(self)`。请先在入场、读档时完成下文的 prepare。攻击法术只切换当前选择，清空 art_id，再调用 update_range。战场继续负责点选敌人和交战预测。地图指令通过 targets、preview_map 和 cast 选目标、落点和确认，确认前再次校验，成功路径依次调用 record_action、cast、update_terrain、refresh 和 await finish_unit。finish_unit 之后保留主控产生的模式。
- 整备技能页选修按钮调用 `await SpellCommands.study(self)`。使用 skill_unit、campaign.company.camp 和 campaign.chapter + 1。技能页准备后须与现有流程一致清掉成员的 battle。确认付款时二选一，按课程扣金币或对应训练书。学习、取消均恢复原模式，不结束战场行动。
- 会话提供 `ask(title, body, options) -> String`。每页最多六条内容，另有 prev、next 和 return，合计至多九项。坐标按左上角第 1 列第 1 行显示，内部 cell_x_y 使用零基坐标。每层返回只退出当前步骤，末级退出恢复原提示。field 直接引用 campaign.flags.spell_field，主控的 update_terrain 负责将其叠加到关卡地图。

## 主控接入顺序

1. 新地图在 Growth.carry、Gear.carry 和 Gear.qualify 后调用 `Grimoire.prepare(army, chapter)`，替代同位置的 Arts.prepare。新地图清除上一战的 battle。续战、读档、回溯、招募与升级后可重复 prepare，已有余量和减免记录不会刷新。chapter 是本场章号。正式同伴按当前职业学习，临时单位和敌人保留原战斗逻辑。
2. 行囊页用 `Grimoire.actions(u)`。每行含 id、name、description、reason、effect、school、range（Vector2i）、uses、selected 和 advanced。reason 非空时禁用。使用者、目标必须是同一份 army 内的原字典。预移动预测整队深拷贝后，取副本内各单位。
3. effect 为 attack 时调用 `Grimoire.select(u, id)`，成功返回空串，只在 battle 内记选择，不结束行动。取消时恢复进入菜单前的 battle.grimoire.active。无选择时装备法器默认魔弹 bolt。普通攻击法术用 `Grimoire.targets(u, id, rows, army, field)` 取得可选敌格。战技改用 `Grimoire.art_actions(u)` 和 `Grimoire.range_for(u, art_id)`，最终以 preview 非空为准。耗尽次数的法术不能反击，下一次行动可切回魔弹。
4. 其他 effect 走地图菜单。用同一 targets 列目标格。warp、recall 先选同伴格 p，再调用 `Grimoire.targets(u, id, rows, army, field, p)` 列落点。用 `Grimoire.preview_map(u, id, p, rows, army, field, dest)` 预览。无需落点时省略 dest。返回 ok、message，成功另含 heal、clean、ward、extra、target、dest，改地形时另含 tile。确认前记录行动快照，再用同参数调用 `Grimoire.cast`。失败不扣资源和行动，成功直接写回位置、状态、治疗、杖耐久或法术次数、熟练度和 acted。刷新地形、移动范围与关卡事件，进入原有行动结束流程。不要重复扣杖或训练。若向治疗和辅助发角色经验，由主控调用成长接口。
5. 交战预测改用 `Grimoire.preview(a,d,rows,army,art_id,assist,field)`，实战用 `Grimoire.resolve(a,d,rows,army,rng,art_id,assist,field)`。与 Arts 的顺序一致，末尾增加可选 field。敌方阶段也要走这两个入口，才能处理我方反击、护盾和剩余次数。预测不写单位、不取随机数。resolve 只推进传入的随机流，返回原格式事件。按 source/target 对事件逐个扣 damage，之后、清退阵亡者之前调用一次 `Grimoire.commit(army, events)` 替代 Arts.commit。内部已调用 Arts.commit，重复提交同一事件不再付费，预测 steps 不可提交。范围法术的 splash 事件可能指向第三人，主控须按 ID 查找，不可假定只有两位演员。若双人演武场无法展示多人伤害，外围事件使用地图演出。blood 为另付 5 HP 的单位 ID，drain 为战后恢复量，二者由 commit 执行。
6. 每个阵营阶段开始用 `Grimoire.reset_phase(army, team, turn)` 替代 Arts.reset_phase，turn 传新阶段所属轮次。刷新行动标记仍归主控。相同阶段重复调用不重复造成燃烧伤害。跨战清掉 field 和 battle，保留角色 spells 与 staff。回溯须一次恢复 army、field、关卡 flags、turn 和 rng.state，并丢弃旧事件，不重新抽取随机结果。

## 数据边界和地图

- u.spells 为永久 ID 数组，Growth.carry 已支持。battle.grimoire 保存 active、uses 和 free。法器原字段始终不变，只有交战副本套用法术射程、元素、标签、法器威力与命中修正。法术威力和命中以学徒法器 4/90 为基准取差，重量和暴击来自实装。战技费用和普攻、追击、反击、协攻由 Arts 结算，有限法术在副本和结算期间临时映射 battle.spell_uses，原值随即还原。无限魔弹战技仍消耗 battle.mana。实体杖优先使用当前装备，其次为名册的独立 u.staff。每次成功的杖指令扣 1 耐久。
- 在战斗快照的 flags 内保留独立字典，例如 `var field: Dictionary = flags.get_or_add("spell_field", {})`。只需为空字典即可开始。地图重建时在剧情生成的基础 rows 上调用 `Grimoire.terrain(rows, field)` 返回副本，供地图绘制、寻路和 AI 共用。field.tiles 保存 Vector2i 到原地格、结果格和效果的映射。剧情改变原格后不覆盖新地形。冰面按桥、土垒与林地按森林结算，本战持续。碎岩只对显式标记的石墙生效。
- 可选字段 blocked 为不可选格，visible 为当前阵营可见格，protected 为剧情保护格，breakable 为可碎墙格，均为 Vector2i 数组。zones 为 Vector2i 到整数战区的字典，省略按 0。weather 支持 rain 和 storm，单位 battle.wet 也视为潮湿。迷雾时由主控在每个阵营预测前更新可见集合。传送不可穿墙、跨区或落入占用格、河流、墙和保护格。剧情固定单位设 immovable 或 battle.anchored。地图交互采用曼哈顿距离和本工作树六种地形编码。攻击法术受墙阻挡，法器魔弹与其他法术一样检查视线。
- 选修训练在战前使用 `Grimoire.courses(u,camp,chapter)` 与 `Grimoire.study(u,camp,chapter,id,use_book)`，后者原子消耗对应学派训练书一份或金币，战中禁用。任务实际发奖时可调用 `Grimoire.learn(u,id,chapter)`，返回是否首次学会；不绕过个人、职业、熟练及章号门槛。通用法术随章与职业自动习得，天赋另查等级，转职保留记录。

## 内容与试行规则

32 项有限法术、无限魔弹及 5 种杖指令。九个天赋位对应艾德里安、诺埃尔、奥菲莉娅、塞西莉亚、莉赛特、米蕾雅、伊莎贝尔、莫尔迦娜和西格。具体章号、熟练门槛、次数、威力、射程与高级标签见 book.gd 的 TABLE、TALENTS、ADVANCED。选修课连弧、守夜祷文、黑夜帷幕定价 600 金，诺埃尔 Lv.15 后 450 金。九个示例法术沿用 docs/equipment.md，其余命名、学习进度、效果与平衡为试行值。

- 爆炎和陨石以中心命中为条件，外围相邻敌人按各自魔防与减伤受一半普通伤害，不独立暴击。范围、雷暴和深渊吞噬限主动一击，禁叠加战技、协攻和反击施放。火命中点燃，目标阶段开始损 3 HP，保留至少 1。潮湿时火威力减 2，雷加 3。风对飞行威力翻倍。冰锥、蚀影等复用 Arts 状态。深渊吞噬施放需至少 6 HP。汲血按实伤一半战后恢复，阵亡者不恢复。
- 诺埃尔 Lv.25 基础攻击次数加 2，Lv.35 每战至多两种不同高级攻击各首次减耗 1。奥菲莉娅火系修正复用 Arts，Lv.35 普通火法击杀退还一次，战略法术除外。含两位治疗者的部分阶段效果、自然地形加成与西格暗法吸取。此处未实现完整个人技树、召唤、独立天气演变、持续地形的专属贴图或专属动画。

## 独立验证

在仓库根目录导入 game 后运行 Godot 4.8，参数分别为 `--headless --path game --script ../tests/spells/state.gd` 和 `--headless --path game --script ../tests/spells/field.gd`。前者覆盖全部指令可达、射程、职业、费用、战技、协攻、范围、天气和 Chronicle 内存重放。后者覆盖杖、净化、护盾、传送、非法落点、视线、地形写回和快照。另运行 `--headless --path game --script ../tests/spells/commands.gd`，以异步模拟会话检查分页、返回、施法、快照、失效确认与选修付款。均不读写玩家记录。
