extends RefCounted

const Mandates := preload("res://content/council/mandates.gd")
const PROMPTS := {
    "canyon":[
        "皇女举起白旗。复仇军正沿河向村子推进。",
        ["truce","停战救村","帝国后卫撤出，中桥开放，须救两村"],
        ["pursue","追击元帅","须击败帝国后卫长，放弃救村与皇女入队"],
    ],
    "levy":[
        "烽台下的储粮只够村里过冬。军医请求征用。",
        ["spare","留下口粮","村民保有冬粮"],["levy","强征口粮","全军恢复八点生命，信望大幅下降，计入强权"],
    ],
    "marshal":[
        "卡西乌斯解下佩剑。「是我亲手杀了你父亲。我不会让皇帝替我认罪。」",
        ["trial","拘押公审","保留公审程序与两人共存机会，暂不判决"],
        ["exchange","释放换撤军","王都收复后可向使团追查，关闭共存"],
        ["investigate","邀请协查","只作临时合作，关闭共存"],
        ["execute","处决","永久关闭元帅招募，须再次确认"],
        ["wait","暂缓","可安置战俘、调查饥荒、与皇女谈话"],
    ],
    "execution":[
        "处决不可挽回。皇女要求安置俘虏，并承诺不集体报复。",
        ["execute_now","确认处决","元帅永久死亡，皇女入队另需安置俘虏与承诺"],
        ["back","撤回命令","重选程序"],
    ],
    "prisoners":[
        "战俘里有随军的车夫和厨娘。皇女问你会怎样处置他们。",
        ["pledge","救治并承诺不株连","安置俘虏，作出不集体报复的承诺"],
        ["house","分营安置","安置俘虏，不作额外承诺"],
    ],
    "roland_early":[
        "罗兰仍在断后。现在结束救援将永久失去他。",
        ["wait","继续营救","第八轮末前可开门、对话或用双绞盘"],
        ["give_up","放弃救援","须再次确认，罗兰将牺牲"],
    ],
    "roland_confirm":[
        "现在落闸，罗兰将永远留在档案区。确认放弃吗？",
        ["accept_loss","确认放弃","罗兰剧情牺牲，永久离队"],["back","撤回命令","继续救援"],
    ],
    "collapse":[
        "第八声钟响，侧廊坍塌。罗兰没有撤出。",
        ["retry","重试救援","本次失败，可回溯到塌陷前"],
        ["accept_loss","确认放弃罗兰","罗兰剧情牺牲，永久离队，继续主线"],
    ],
    "publish":[
        "莉赛特把封蜡递给你。「他们还在门外。让他们听到多少？」",
        ["public","公开关键事实","公布开门、进军与弑君的责任，保留和解路径"],
        ["limited","有限公开","只公布受害名单，保留案卷"],
        ["seal","封锁档案","以王令威慑议会，计入强权，关闭公开和解"],
        ["wait","继续调查","可补查第八人资料与圣塔档案"],
    ],
    "magic":[
        "无星之环留下引流禁术。启用它可以立刻压低守卫的力量。",
        ["seal_spell","封存术式","拒绝禁术"],["authorize","授权禁术","敌方力量降低三点，计入强权"],
    ],
    "autonomy":[
        "雾民请你把水闸钥匙交给各村。",
        ["local","由各地自行议决","支持地方自治，保留停塔路线"],["royal","由王室掌管","不支持自治，关闭停塔路线"],
    ],
    "mother":[
        "伊蕾娜按住水镜。「我会毁塔。你要带着这面镜子去找第八个人吗？」",
        ["memory","进入古代记忆","结束森林行动，未准备的疏散和自治无法在议会补办"],
        ["wait","先安置居民","继续访问疏散点、自治席与工坊"],
    ],
    "ancient":[
        "七座塔已经接通。天衡要求你指定承受灾害的边境。",
        ["share","递交共担方案","议会将否决并抹去你的姓名，石版可提前抄录"],
        ["wait","先留下记录","回到石版，保留方案副本"],
    ],
    "recall":[
        "记忆正在消散。尚未抄下的石版在水中映出最后一次倒影。",
        ["copy","临摹倒影","补回第八人的古代资料，结束回忆"],
        ["later","返回当代","可在议会表决前重读回忆"],
    ],
    "papers":[
        "卷宗室按年代排放。取出缺失的证词、档案副本或回忆。",
        ["eighth_ruins","白榆证词","核对废墟里的第八道刻痕"],
        ["eighth_archive","王都副本","拼回被裁去的署名栏"],
        ["eighth_history","古代回忆","重新辨认刻石上的共担公式"],
        ["wait","返回","保留调查进度"],
    ],
    "towers":[
        "各地抄录的读数能还原灾害转移的路径。",
        ["tower_abbey","修道院","比对运送日期与圣塔波动"],
        ["tower_elm","白榆城","比对河床裂痕和停祭日"],
        ["tower_capital","王都","查阅受益地区税册"],
        ["tower_forest","森林","核对双泉记录"],
        ["wait","返回","保留调查进度"],
    ],
    "routes":[
        "查哪一案的条件？",
        ["A","复仇的王冠","常规复国"],["B","染血的黎明","四项强权行为中至少两项"],
        ["C","无王之国","灾害转移、两地疏散与自治"],["S","群星之约","资料、调查、支持、方案、执行人和主动提案"],
        ["wait","返回","继续访问议事厅"],
    ],
    "trade":[
        "联邦请你调解商路争端。若开放渡口，粮商须允许难民同行。",
        ["charter","签署护航公约","开放渡口，联邦提供书面支持"],["wait","暂不签署","以后仍可受理"],
    ],
    "hunt":[
        "诺德猎户愿意担任山地向导，条件是禁止圈占公共猎场。",
        ["charter","归还猎场路权","保护公共猎场，诺德提供书面支持"],["wait","暂不签署","以后仍可受理"],
    ],
    "plan":[
        "公共研究台已还原七塔回路。怎样处理超过上限的魔力？",
        ["cap","限制各地用量并分摊余灾","形成完整改造方案，下一步指定执行人"],
        ["wait","继续校验","暂不定稿"],
    ],
    "executor":[
        "改造方案需要有人接管七塔。两支公共队伍均已通过演练。",
        ["engineers","普通工程组","按公开图纸分段调试"],
        ["mist","雾民代表","按流域调度七塔"],["wait","稍后指派","表决前仍可指派"],
    ],
}


static func ask(flags: Dictionary, key: String) -> Dictionary:
    flags.operation_pending = key
    var prompt: Array = []
    if key == "vote":
        prompt.append("天衡准备放弃三个地区。请选择战略，或返回大厅补查。")
        var status := Mandates.eligibility(flags)
        for code: String in Mandates.ROUTES:
            if status[code].ready:
                var title: String = Mandates.ROUTES[code]
                prompt.append([code,"主动提出共担" if code == "S" else title,Mandates.warning(flags,code)])
        prompt.append(["wait","返回议事厅","到案台查询各案缺项，或补证、研究、争取支持"])
    elif key.begins_with("ratify_"):
        var route := key.right(1)
        prompt = ["确认选择《%s》？%s 表决后各地委托与未完成招募将关闭。" % [
            Mandates.ROUTES[route],Mandates.warning(flags,route)],
            ["confirm","确认表决","锁定战略，进入终局"],["back","返回议案","不锁定路线"]]
        if route == "B":
            prompt[1] = ["confirm","确认并交还紧急军权","反抗军成立，避免因军权与罗兰决裂"]
            var impact := "保留军权，反抗军成立"
            if flags.get("joined_02",false) and not flags.get("dead_02",false):
                impact = "罗兰将隐退" if Mandates.can_retire(flags) else "罗兰将叛离"
            prompt.insert(2,["retain","确认并拒还军权",impact])
    else:
        prompt = PROMPTS[key]
    var choices := []
    for item: Array in prompt.slice(1):
        if key in ["papers","towers"] and item[0] != "wait" and flags.get(item[0],false):
            continue
        if key == "papers" and item[0] == "eighth_history" and not flags.get("ancient_vote",false) and not flags.get("council_open",false):
            continue
        choices.append({"id":item[0],"text":item[1],"impact":item[2]})
    return {"result":"","message":prompt[0],"choices":choices}
