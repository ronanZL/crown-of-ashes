# 章间整备与装备库

## 主控接入

在 1280×720 根界面挂载 preload("res://camp/hub.gd").new()，连接 command(key, unit_id)，禁用旧 HUD 和战场输入。每章胜利写回军团后调用 open(cleared, company.members, company.camp, company.choices, make)。各参数沿用上版契约，成员按整数 ID 索引。打开外部页面时 hide()，返回时 show() 并 refresh()。读档重建时重新 open() 即可。

- depart 进入 cleared + 1。last_playable 默认 4，主控在 open 前可设至 19。第 19 章后不发出征命令。flags.route9 取 A、B（旧档回退 flags.route_9），flags.route 取 A、B、C、S，控制地名与结局章名。若主控使用不同键名，请在接入处映射。地图第 10 章后增加马厩，第 14 章后转秋色。
- save 请求存档，menu 返回主菜单。成员页的 skills、careers、bonds、personal 均携带所选 unit_id。主控按接入情况设置 camp.has_bonds、has_personal、has_missions、has_visitors。后两项控制首页的 missions 和 visitors。第 3 章后自动加入 31，难民营可补招 07，检查 joined_XX、dead_XX、refused_XX 与名册。第 4 章应征由关卡判定。
- 下一章按 camp.order 的整数 ID 顺序选人并保留强制位。旧版 Company.party() 会重新按 ID 排序。主控逐章写入当代参战 ID 数组 camp.deployed，缺省按全体候选处理。历史视角 3、7、10、15 结束后传恢复的当代成员，不能传临时军团。请填入 camp.seed_value，默认 0。训练跨级和补招沿用上版 Growth._grow(unit, seed_value, changes)，并行名册合入后需核对内部签名。

## 职业与成长

主控收到 careers 后隐藏 Hub，在同层挂载 res://camp/career_panel.gd，调用 open(member, camp, cleared + 1)。收到 closed() 后隐藏面板、重新显示并刷新 Hub。方向键、十字键、左摇杆上下或滚轮选路线，回车或 A 二次确认，Esc、B 或右键取消／退出。鼠标点路线后点确认按钮。面板直接更新成员、库存和行记。

库存统一使用 camp.inventory，晋升之证 promotion、转业之证 transfer、王权之证 royal、龙血结晶 dragon_crystal、失落的契约 lost_contract。旧中文名只在首次读取时迁移，已有英文键优先。第 8 章出征前补发王权之证，royal_issued 防重复。后两种材料由剧情接入，特殊材料不可出售。训练和书籍按当前武器学派累计，职业熟练沿用 Careers.train。转职暂存与借用沿用 career.reserve 和 career.loan_uses，借用武器不进入可出售库存。

## 静态接口

加载 res://camp/gear.gd。以下操作均原地修改字典。战场内只传当前战局的单位，主控负责战斗快照和回溯。所有下标从 0 开始。

| 调用 | 时机和结果 |
| --- | --- |
| Gear.qualify(u) | 出战前对当代成员调用，按职业同步 allowed_kinds、rank_caps、allowed_mounts。法器仍用 magic，熟练读当前学派。 |
| Gear.prepare(u) | 兼容旧单位，补空槽、耐久和属性来源。已配装的属性不重复加。 |
| Gear.carry(previous, fresh, includes_bonus = true) | 在 Growth.carry 后逐个同 ID 单位调用。默认新单位已有前次个人属性（含装备加成），若传入裸属性请传 false。深拷贝武器、背包与熟练，不改坐标、战斗状态或复出策略。 |
| Gear.loan(army, camp) | 当代部署后调用。缺武器借训练武器，库存和参战行囊均无药时按空位借至多两份药。同一战斗不可反复领取。 |
| Gear.switch_weapon(u, index) | 与 u.bag 中的武器对换，返回 bool。战中自由换武器，其他槽位仅据点可改。 |
| Gear.use(u, index) | 成功返回 true 并移除一件。potion 恢复 10 生命，kit 恢复 10 耐久。key 与 torch 须由主控先验证目标，再消耗并应用开锁或照明。 |
| Gear.spend_staff(u) | 仅在独立杖指令成功时扣 1，零耐久返回 false。普攻、追击、反击不扣。Arts 已处理战技和协攻，禁止另扣。 |
| Gear.finish(u, camp) | 战后每个当代成员调用，收回借用品，战败归还购买的坐骑。先 finish 再写回当代名册。若主控已移除成员，可在移除前单独调用 Gear.return_mount(u, camp)。 |
| Gear.strip(u) 与 Gear.apply(u) | 更换职业或重算基础值前撤销增量，再更新 natural_mounted、natural_flying 以及各资格，最后重算装备。角色转职前请将不兼容槽位通过 Gear.change(u,camp,slot,"") 归库。 |

装备沿用 weapon、kind、mt、hit、wt、crit、min_range、max_range、magic、durability、max_durability。wt 已含防具重量，战斗不再加算。武器另存 price、forge、rune、light_delta、bound、required、item_key。原始个人武器默认不可售，未标价按 400 金计维修。bag 共四个位置，加当前武器为五格。包内物资是含 supply 键的字典，备用武器用与已装备武器相同的字段。armor、accessory、mount 分别存目录键。gear_bonus 为已计入单位的加成。职业可传 allowed_kinds、allowed_mounts、allowed_armor 字符串数组和 rank_caps 字典（武器类别到熟练数值上限）。缺省只换当前类别，护具和坐骑按职业名、武器类别与飞行属性筛选。proficiency 按 kind 记累计值。

## 账本与价格

- camp.gold 初始 1500，ore 与 rare 为普通矿和稀有矿。settled 记录最高已结算章，必须逐章调用。1、2、4 各 1200，5、6、8、9 各 1800，11–14 各 2500，17、18 各 3200。每次同时给 3 普通矿，8、11、13、14、17、18 另给 1 稀有矿。参战者随身武器恢复耐久上限的 30% 向上取整。第 6 章后补给两张晋升证。主控无需重复结算。历史视角、序章、议会、终章无常规军饷或矿石。
- cycle 记录整备周期。2、6、9 沿用上期，14 后与 15 后分别刷新，19 沿用 18。ap 从 3 点起，10 后 4 点，15 后 5 点。stock 记录限购品已购数，退货不重置。sessions 和 activities 记录训练及活动，bonds 是按有序 ID 对累计的支援增量，journal 存军团行记。
- ledger.bounty(unique_battle_id, opening_cycle) 仅供主控在真实悬赏胜利后调用，两次各 300、150 金和 2 矿，claims 按唯一战斗编号防重。无战场入口或免费领奖按钮，经验减半与演练复原归战场。民生目标、剧情专项款和战利品由关卡另行处理。
- inventory 为字符串到数量。catalog.gd 的 items() 返回 318 项，含 160 件武器、52 件防具、49 件饰品、24 种坐骑、10 枚符文、11 本训练书、12 种补给与证书。证书键为 promotion、transfer。物资车出售库存和换下的普通武器，spares 保留每把武器独立状态。已装符文须先拆卸才可出售。装备库在编队成员页。铁匠铺按 4、8、10、14 章开放 +2 至 +5，五类铁武器 +3 后各可选三条改锻路线。按当前武器操作，使用备用武器前先换装。
- 原型取值包括部分青铜与特殊武器数值、护具和坐骑价格、训练书 +10/+40、基础药和修理包 +10、基价至少 1600 的装备全修需 1 稀有矿。芙蕾雅参战加 5% 军饷，在队即享商品和维修折扣，后续可按个人技阶段细分。坐骑改变移动、属性与 mounted/flying，特殊地形、额外种族弱点与独立骑乘图像需战场接入。基础坐骑由职业自带，购买的坐骑在卸下后可转给其他合格成员。

## 收藏图鉴

从营地首页、市集或成员装备库进入，市集还可直接打开远行商队。左右选择分类，上下选择物品，Q/E、肩键或滚轮翻页，Tab/Y 切换预览成员。鼠标点类别、物品、翻页或成员按钮。连续两次回车、A 或点击购买按钮才成交，Esc、B、右键取消或返回。图鉴可直接向对应商家购买，使用同一账本、折扣、章节门槛和限购库存。换装仍在成员装备库。图鉴的属性比较在副本执行，不符合职业的装备也可查看假设变化。

- camp.collection 为物品键到 true 的字典。每个目录键只计一次，售出、消耗、改锻不抹去原记录。进营和打开图鉴时按库存、备用武器、装备、行囊、镶嵌符文与转职暂存补记。无法反推旧档过去已用完的物品。奖励代码若在同一整备内直接写 inventory 并立即消耗，须在消耗前调用 ledger.record_collection()。借用品、强化等级和商队筛选不另计。收藏按战役保存，单周目军饷不保证买齐。
- 47 件商队商品同时要求完成指定章节及已收集 6 种物品，SS 商品需 12 种。每种每周期仅 1 件。门槛、非基准装备价格和数值均为试行值。稀有商品按新整备周期回补，卖出和读档不刷新。特殊证书仍按剧情处理，不在交易目录内。
- 物理武器沿用剑枪斧弓拳分类。短弓、轻弩 1–2，狙击弓 3，长弓、重弩 2–3。部分剑、拳、杖、龙石用 magic 走魔力对魔防。法器可限定理、光、暗或古代学派。新装备只使用现有属性和战斗公式，不提供独立法术次数、吸血、元素异常、特殊兵种倍率或地图攻城弩。杖的独立治疗、钥匙开锁和火把照明仍需主控按目标接入。
- 每类坐骑三品种。重甲、法袍和各飞行系受职业限制。符文可在铁匠铺镶嵌、拆卸。九本专门训练书按职业资格给对应类别 +20，允许训练未装备的副武器。药物和修理用品装入行囊后在营地即可使用，也支持 Gear.use。缝合树脂可同时恢复生命和耐久，任一需要时即可用。

## 独立验证

从仓库根目录先运行 Godot 4.8 的 --headless --path game --import。以下路径逐个用 --headless --path game --script 执行。营地、装备、职业的 view.gd 另用 --rendering-method gl_compatibility --path game --script 执行，截图留在对应测试目录。所有夹具均在内存中建立。

- ../tests/collection/state.gd 批量验证目录唯一性、首个供货章节、稀有门槛与补货、装备资格、射程和实际预测、还原及记录。../tests/collection/view.gd 验证分类、翻页、切换成员、取消和购买，窗口运行另存三张截图。
- ../tests/arsenal/state.gd 与 ../tests/arsenal/view.gd。../tests/arsenal/gear_view.gd 无头继承旧装备界面用例，显式开启 has_bonds。
- ../tests/camp/state.gd 与 ../tests/camp/view.gd
- ../tests/gear/equipment.gd、../tests/gear/economy.gd 与 ../tests/gear/view.gd

Q262 第 5 章用 1800 金购两铁武器和三药，两次各修 10 耐久，再强化一次，余 510 金。下表为含开局金、未消费的全部入账。满额悬赏从第 4 章后起算 13 个周期，芙蕾雅全程为假设对照组，不改变实际入队章节。

| 情形 | 金币 | 普通矿 | 稀有矿 |
| --- | ---: | ---: | ---: |
| 纯主线 | 28700 | 39 | 6 |
| 满额悬赏 | 34550 | 91 | 6 |
| 芙蕾雅全程参战 | 30060 | 39 | 6 |
