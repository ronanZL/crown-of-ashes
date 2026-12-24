extends RefCounted

const Frontier := preload("res://content/frontier/scenarios.gd")
const Losses := preload("res://content/council/losses.gd")
const START := [
    Vector2i(2,7),Vector2i(3,7),Vector2i(2,6),Vector2i(2,8),
    Vector2i(3,6),Vector2i(3,8),Vector2i(1,6),Vector2i(1,8),
    Vector2i(1,7),Vector2i(3,5),Vector2i(3,9),Vector2i(2,5),
    Vector2i(2,9),Vector2i(1,5),Vector2i(1,9),Vector2i(4,7),
]
const ANCIENTS := ["无名绘图师","塞维兰","筑垒者","引水人","守灯人","刻印师","司风者","记事官"]
const STORY := {
    11:[
        "第十一章　黑翼之下","黑翼峡谷","烽台决断，王子到东哨",
        "先到烽台。停战须救南北两村，追击须破帝国后卫。王子抵东哨。第八轮末前必须完成。",
        [
            ["斥候","谷底是复仇军。帝国后卫在跟他们交火，两边的箭都落进了村子。"],
            ["薇洛妮卡","再追半天你就能看见元帅的旗帜。肯停半天，我就放下中桥，和你一起救人。"],
            ["艾德里安","点起烽台的火。第八声号角前，我们得赶到东哨。"],
        ],
        [["斥候","山口那面黑旗停了。元帅在等您。"],["艾德里安","把父王那柄断剑带上。我有一句话要当面问他。"]],
    ],
    12:[
        "第十二章　父亲的敌人","封境关","取批示，击败元帅后入帐",
        "取封境批示，击败卡西乌斯，再由王子去帅帐。可安置战俘、查赈灾簿、与皇女谈话。",
        [
            ["艾德里安","你杀他的时候，认得他的脸吗？"],
            ["卡西乌斯","认得。我见过他在饥荒求援书上落笔。他要边关一扇门也不许开。"],
            ["艾德里安","把那份批示给我看。拔剑的账，我们另外算。"],
        ],
        [["艾德里安","卷尾那行字是父王写的。最后一个音节，他习惯往回勾。"],["传令兵","王都来信。举着王旗等您的人，是公主殿下。"]],
    ],
    13:[
        "第十三章　没有王冠的国王","王都档案区","护两证人和档案，王子登殿",
        "敌占档案三轮即败。护证人取档案，王子登殿。第八轮末塌陷前，罗兰须经侧闸到西北出口或用双盘接应。",
        [
            ["莉赛特","别跪。我让他们把王座搬走了，那里要摆两张证人席。"],
            ["艾德里安","你手里的信……母亲的笔迹？"],
            ["莉赛特","寄出那天，她已经下葬三年了。先带证人出来，档案区只撑得过八声钟。"],
        ],
        [["莉赛特","这封信是从翡翠古森林寄来的。母亲在等我们。"],["艾德里安","这次换你带路。"]],
    ],
    14:[
        "第十四章　母亲的敌人","翡翠古森林","测双泉，验灾流，赴林心",
        "测量双泉，到水镜核验灾害去向，再由王子去林心。可疏散两地、议自治、访工坊和猎场。",
        [
            ["米蕾雅","把这两只铜杯分别放在两眼泉下。一边的水越清，另一边的树就死得越快。"],
            ["伊蕾娜","艾德里安，别叫卫兵。我已经在这片林子里等了你八年。"],
            ["艾德里安","母亲，我想先看看你打算毁掉什么，又打算让谁承担后果。"],
        ],
        [["伊蕾娜","我只找到了摧毁七塔的办法。还有一个人，曾经想过另一条路。"],["艾德里安","七个人的壁画上，怎么会有八道影子？"]],
    ],
    15:[
        "第十五章　第八位英雄","长夜旧址","点亮七塔，绘图师到天衡",
        "操控八位建造者，踏亮七座塔基。任意人可以代点，绘图师须活着到天衡。可抄录石版。",
        [
            ["记事官","七座塔都分好了名字。你的名字要刻在哪里？"],
            ["无名绘图师","先别刻。把每座塔的魔力上限画在这张图上，多出来的灾害由各地分担。"],
            ["塞维兰","诸侯愿意出石料，却不肯让自己的田地分走一场洪水。把图带到天衡前。"],
        ],
        [["塞维兰","七票反对。照议会的命令，把第八人的名字凿去。"],["记事官","那就让这一页空着。总有一天，读到这里的人会数一数。"]],
    ],
    16:[
        "第十六章　最后的议会","五方议事厅","查资格、补证，确认一案",
        "无强制战斗。到案台查资格，访卷宗、调查台、委托席和研究台补缺。王子到议席表决。",
        [
            ["塞维兰","我是七位建造者中最后活着的那个人。塔给了我七百年，也替我说了七百年的神谕。"],
            ["天衡","保全文明。放弃北境、河谷及东南诸郡。"],
            ["联邦代表","五方的印信已分开保管。谁也不能再替所有人答应。"],
            ["艾德里安","请把空白的那一页也放到桌上。今天，每一案都得有人说出它的代价。"],
        ],
        [["书记官","议案落印。五方各执一份，再不能悄悄刮去其中一行。"],["艾德里安","开门吧。让外面等候的人先听见结果。"]],
    ],
}

const DEPLOY := {
    11:[[7,4],[7,10],[10,5],[10,9],[13,4],[13,10],[14,6],[14,8],[16,5],[16,9],[17,6],[17,7]],
    12:[[6,4],[6,10],[8,7],[9,5],[9,9],[11,6],[11,8],[12,7],[14,7],[16,6],[16,8],[17,7]],
    13:[[7,4],[7,10],[9,7],[10,4],[10,10],[12,6],[12,8],[14,4],[14,10],[15,7],[16,8],[17,7]],
    14:[[7,5],[7,9],[8,7],[10,4],[10,10],[12,6],[12,8],[13,4],[13,10],[15,6],[15,8],[16,7]],
    15:[[6,3],[6,11],[8,7],[9,4],[9,10],[11,7],[14,3],[14,11],[16,6],[16,8],[17,7],[18,7]],
}
const SURVIVORS := {
    "elm_school":"学舍的孩子如今教人识字，他认出了名册上的同窗。",
    "elm_forge":"老铁匠拿出了当年敲响警报的铁锤。",
    "elm_clinic":"诊所的药师交出了第四十七天的病历。",
    "elm_pier":"东桥船夫记得第一道逆流涌来的时刻。",
}


static func _lines(entries: Array) -> Array:
    var result := []
    for entry: Array in entries:
        result.append({"speaker":entry[0],"text":entry[1]})
    return result


static func testimony(flags: Dictionary) -> String:
    var lines := PackedStringArray()
    for key: String in SURVIVORS:
        if key in flags.get("elm_survivors",[]):
            lines.append(SURVIVORS[key])
    return "档案馆的旧抄本保留着白榆城的口供。" if lines.is_empty() else "".join(lines)


static func story(index: int, flags: Dictionary) -> Dictionary:
    var entry: Array = STORY[index]
    var intro := _lines(entry[4])
    if index == 11:
        intro.push_front({"speaker":"书记官","text":testimony(flags)})
    if index == 13:
        intro.append({"speaker":"书记官","text":testimony(flags)})
        if not flags.get("roland_guard",false):
            intro.append({"speaker":"守军","text":"断后的任务交给我们。救出证人，带走档案！"})
    return {"title":entry[0],"location":entry[1],"brief":entry[2],"objective":entry[3],
        "lead":41 if index == 15 else 1,"intro":intro,"outro":_lines(entry[5])}


static func _ancients() -> Array:
    var team := []
    var kinds := ["sword","captain","lance","bow","axe","sword","captain","bow"]
    for i in 8:
        var u := Frontier.soldier(kinds[i],41+i,ANCIENTS[i],START[i],23)
        u.hp += 18
        u.max_hp = u.hp
        u.str += 8
        u.def += 7
        u.spd += 5
        u.res += 8
        team.append(u)
    return team


static func _modern(index: int, party: Array, flags: Dictionary, make: Callable) -> Array:
    var team := []
    var by_id := {}
    for u: Dictionary in party:
        if u.team == 0 and u.id >= 1 and u.id <= 34:
            by_id[u.id] = u
            flags["joined_%02d" % u.id] = true
    var order := [1]
    if index == 13:
        order.append(18)
        if by_id.has(2):
            order.append(2)
    if index == 14:
        order.append(19)
    if index != 16:
        for id: int in by_id:
            if id not in order:
                order.append(id)
    var selected := []
    for id: int in order:
        if not Losses.fieldable(id,flags,selected) or flags.get("refused_%02d" % id,false):
            continue
        var pos: Vector2i = START[team.size()]
        if index == 13 and id == 2:
            pos = Vector2i(6,7)
        var ally: Dictionary = by_id[id].duplicate(true) if by_id.has(id) else make.call(id,pos)
        ally.erase("battle")
        ally.pos = pos
        ally.hp = ally.max_hp
        ally.acted = false
        team.append(ally)
        selected.append(id)
        flags["joined_%02d" % id] = true
        if team.size() == START.size():
            break
    if index == 13:
        flags.roland_guard = team.any(func(u: Dictionary) -> bool: return u.id == 2)
    Losses.prepare(index,team,flags)
    return team


static func deploy(index: int, party: Array, flags: Dictionary, make: Callable) -> Array:
    var army := _ancients() if index == 15 else _modern(index,party,flags,make)
    if index == 16:
        return army
    var level: int = [17,19,21,23,23][index-11]
    var kinds := ["axe","sword","lance","bow","axe","bow","sword","lance","axe","bow","lance","captain"]
    var names := ["复仇军","黑翼卫兵","焚卷者","无星守卫","长夜灾影"]
    for i in 12:
        var p: Array = DEPLOY[index][i]
        var title: String = names[index-11]
        if index == 11 and i >= 6:
            title = "帝国后卫"
        if index == 12 and i == 11:
            title = "卡西乌斯"
        var foe := Frontier.soldier(kinds[i],101+i,title,Vector2i(p[0],p[1]),level)
        foe.hp += 8 + (7 if i == 11 else 0)
        foe.max_hp = foe.hp
        foe.str += 4
        foe.def += 3
        foe.spd += 2
        foe.res += 5
        if i == 11:
            foe.rank = "boss"
        army.append(foe)
    return army
