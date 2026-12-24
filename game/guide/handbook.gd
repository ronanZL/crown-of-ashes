extends RefCounted

# 分类名、目录摘要、条目列表。每条的短句也显示在分类页，方便速查。
const SECTIONS := [
    ["序章 · 救人与撤离", "从第一步到南门，全队如何脱险", [
        ["第一步", "选蓝方，再点蓝格", "选罗兰往西南走，落脚前先看通往平民的路线。"],
        ["救出平民", "在西侧「平民」格结束行动", "让任一同伴站上地标，选「救援平民」。只经过那一格救不到人。"],
        ["掩护王子", "打开威胁范围再安排站位", "让同伴挡住来敌，给艾德里安留一条向南的路。"],
        ["南门撤离", "艾德里安在南门结束行动", "王子撤离就会过关。想救人请先去西侧，清敌并非必需。"],
    ]],
    ["攻击 · 武器与药品", "选武器、读预测、换装和恢复", [
        ["指令攻击", "先选武器，再点射程内的敌军", "也可以直接点敌军看预测，先比较双方损血再决定。"],
        ["比较武器", "预测中按肩键或点上一把、下一把", "普通攻击可切换武器，确认攻击才换装。取消可保留原装备。"],
        ["读懂预测", "先查反击，再看命中和追击", "两段伤害分开显示。若首击没能击倒敌人，要能扛住反击。"],
        ["立即换装", "移动前点「武器」换装不耗行动", "从序章起每人都带青铜备用武器。移动后选「攻击」挑选武器。"],
        ["基础药", "恢复 10 点生命，消耗行动", "序章起随身携带。先撤到安全格，再从道具用药。"],
    ]],
    ["交锋 · 克制与追击", "按目标选武器，按距离避开反击", [
        ["枪对骑兵", "对地面骑兵，枪的威力翻倍", "先算武器威力，再加力量、扣物防。对飞行坐骑无此加成。"],
        ["弓对飞兵", "对飞行目标，弓的威力变为三倍", "让弓手守住飞兵来路，也要让己方飞兵避开敌弓。"],
        ["剑与斧", "剑擅追击，近战斧适合先手", "剑追击伤害乘 1.2 向下取整。纯近战斧主动普攻首击命中 +5。"],
        ["攻速差", "普攻时快 4 点通常可追击", "双方都可能追击。被动、剩余次数和射程也会影响出手。"],
        ["射程", "站在敌方射程外发起攻击", "敌人够不到你就无法反击。换武器后再检查一次预测。"],
    ]],
    ["战技 · 被动与协攻", "第二章起使用，先在整备中装备", [
        ["装配", "整备进入「编队与特技」", "主动与被动分别计槽。槽满先卸同类，还要核对武器限制。"],
        ["发动战技", "选人后切换战技，再选敌人", "狙击让弓的最大射程增加一格，命中 +15。出手前检查费用。"],
        ["战技取舍", "主动战技会放弃速度追击和协攻", "已能追击时，先比较普通攻击的总伤害。双星本身能打两段。"],
        ["被动生效", "满足条件自动生效", "装备凝神后，原地出手命中 +15。试着比较移动前后的预测。"],
        ["协攻", "让支援伙伴的武器也能打到目标", "普通攻击预测中可关闭协攻。想保留伙伴的武器耐久时再关。"],
    ]],
    ["地形 · 属性与状态", "树林、渡河、攻防计算与异常状态", [
        ["树林掩护", "地面单位物防 +1、回避 +20", "普通步兵进林耗 2 点移动，重甲和骑兵通常耗 3 点。飞行无加成。"],
        ["渡河", "普通地面单位要找桥", "飞行单位、海盗和海霸王可直接过河。石墙连飞兵也过不去。"],
        ["物理与魔法", "力量对物防，魔力对魔防", "物理攻击通常用力量加武器威力再减物防。对重甲可试魔法。"],
        ["速度与体格", "武器超出体格的重量会拖慢攻速", "重量 8、体格 5 就损失 3 点攻速。换轻武器可能避免被追击。"],
        ["技巧与幸运", "技巧助命中和暴击，幸运助回避", "幸运还能降低敌方暴击率。普通暴击通常造成三倍伤害。"],
        ["破甲与迟缓", "破甲减 4 物防，迟缓减 4 攻速", "先用裂甲重击命中，再让队友用物理攻击跟进。同名状态不叠加。"],
        ["其他减益", "目盲减 20 命中，猎印减 15 回避", "诅咒减 5 魔防，虚弱减 3 攻击。受影响时重新看预测。"],
    ]],
    ["招募 · 回合与回溯", "守民居、访地标、撤销与重试", [
        ["第一章招募", "到铁匠铺和猎屋分别结束行动", "附近留出空格让新人加入，下回合才能指挥。清敌前记得走访。"],
        ["守住民居", "别让山贼在民居结束行动", "派人守住红框民居，再分兵招募。消灭全部山贼即可过关。"],
        ["待机与结束回合", "待机只结束当前角色的行动", "全员行动后自动轮到敌军。提前结束回合会放弃剩余行动。"],
        ["撤销移动", "确认行动前取消可退回原位", "若已进入攻击预测，先退出预测再撤销移动，不耗回溯次数。"],
        ["战役回溯", "每章 5 次，空闲或失败时可用", "回到上次行动前，随机状态也会恢复。提前结束回合也算一次。"],
        ["保存与重试", "我方空闲时可手动保存战役", "重新挑战会从本章入场时重来。白榆河试炼没有战役存档和回溯。"],
    ]],
    ["操作 · 手柄与双屏", "默认键位、改键、触控与显示布局", [
        ["移动与确认", "方向键或 WASD，手柄用十字键或左摇杆", "按 Enter 或手柄 A 确认。鼠标左键可直接选人、点格或点按钮。"],
        ["取消与跳过", "右键、Esc 或手柄 B 逐层返回", "交战时长按 A 或 Enter 加速，按 Start 或 Tab 跳过，结果仍会结算。"],
        ["切换队友", "Q 或 LB 上一人，空格或 RB 下一人", "在棋盘上快速找到未行动队友。按 Tab 或 Start 打开菜单或指令。"],
        ["常用指令", "手柄 X 详情，Y 威胁，Select 全览", "手柄扳机缩放、右摇杆平移。键盘 X 待机，E 结束回合，T 切换威胁。"],
        ["触控与分区", "点选角色和落脚格，轻触按钮确认", "默认单屏。设置中可开启双屏连接独立副屏，或手动模拟上下分区。"],
        ["独立双屏", "上屏看战场，下屏看属性和预测", "需要系统支持扩展显示，镜像只能显示相同画面。副屏无触控可用主屏。"],
    ]],
]


static func open(game: Object) -> void:
    var prior: String = game.mode
    if prior not in ["idle", "selected", "moved"]:
        return
    var message: String = game.message
    var section := -1
    var page := -1
    while true:
        var title := "战场手册"
        var body := "选择主题查看要点。按取消逐层返回战场。"
        var options: Array = []
        if section < 0:
            options = index_options(SECTIONS, "关闭手册", "继续当前行动")
        else:
            var entries: Array = SECTIONS[section][2]
            title += "    /    " + SECTIONS[section][0]
            if page < 0:
                body = "选择一项查看详解，也可在详解中连续翻页。"
                options = index_options(entries, "返回目录", "查看其他主题")
            else:
                var entry: Array = entries[page]
                title = "%d / %d    %s    ·    %s" % [page + 1, entries.size(), entry[0], entry[1]]
                body = entry[2]
                options = [
                    {"id":"next", "text":"下一条", "impact":entries[(page + 1) % entries.size()][0]},
                    {"id":"prev", "text":"上一条", "impact":entries[page - 1][0]},
                    {"id":"return", "text":"返回本节", "impact":SECTIONS[section][0]},
                    {"id":"close", "text":"关闭手册", "impact":"继续当前行动"},
                ]
        var answer: String = await game.ask(title, body, options)
        if answer == "return":
            if page >= 0:
                page = -1
            elif section >= 0:
                section = -1
            else:
                break
        elif answer in ["next", "prev"]:
            page = posmod(page + (1 if answer == "next" else -1), SECTIONS[section][2].size())
        elif answer.begins_with("guide_"):
            if section < 0:
                section = answer.to_int()
            else:
                page = answer.to_int()
        else:
            break
    game.message = message
    game.mode = prior
    game.refresh()


static func index_options(rows: Array, back: String, detail: String) -> Array:
    var options := []
    for i in rows.size():
        options.append({"id":"guide_%d" % i, "text":rows[i][0], "impact":rows[i][1]})
    options.append({"id":"return", "text":back, "impact":detail})
    return options


static func tip(view: Dictionary) -> String:
    var mode: String = view.get("mode", "")
    if view.get("team", 0) != 0 or view.get("confirmation", "") != "":
        return ""
    var chapter: int = view.get("chapter", -1)
    var saved: bool = view.get("flags", {}).get("civilian_saved", false)
    if mode == "idle":
        if chapter == 0:
            return "平民已脱险，护送王子到南门" if saved else "可先让罗兰到西侧平民格救人"
        if chapter == 1:
            var flags: Dictionary = view.get("flags", {})
            if not flags.get("bruno_recruited", false):
                return "守住民居，清敌前可到铁匠铺招募"
            if not flags.get("lia_recruited", false):
                return "守住民居，清敌前可到猎屋招募"
            return "守住民居，消灭剩余山贼"
        return "打开威胁范围，先看敌军能打到哪里" if not view.get("threat", false) else ""
    if mode == "preview":
        if view.get("art_name", "普通攻击") != "普通攻击":
            return "战技不靠攻速追击，确认前看清费用"
        if chapter >= 0:
            return "点上一把或下一把比较，确认才换装" if view.get("mobile",false) else "左右比较可用武器，确认攻击才换装"
        return "先看敌方反击，再决定是否出手"
    if mode not in ["selected", "moved"]:
        return ""
    var unit: Dictionary = view.get("selected", {})
    var site: String = view.get("markers", {}).get(unit.get("pos"), "")
    if chapter == 0:
        if site == "平民" and not saved:
            return "选「救援平民」救出平民"
        if site == "南门":
            if unit.get("id") != 1:
                return "把南门让给艾德里安，他才能撤离"
            return "在此结束行动就撤离，想救人请稍等" if not saved else "选「撤离」让全队撤离"
    if chapter == 1 and site in ["铁匠铺", "猎屋"]:
        return "留出相邻空格，在这里待机招募"
    if mode == "moved":
        return "取消可撤销移动，不消耗回溯次数" if chapter >= 0 else "取消可撤销这次移动"
    if chapter >= 2 and view.get("art_name", "普通攻击") != "普通攻击":
        return "切回普通攻击，可比较追击与协攻"
    if chapter >= 0:
        return "选攻击可先挑武器，也能直接点敌军" if view.get("commands",[]).any(func(row): return row.id=="strike") else "选择蓝格移动，原地确认可选指令"
    return "点蓝格移动，点射程内敌军看预测"
