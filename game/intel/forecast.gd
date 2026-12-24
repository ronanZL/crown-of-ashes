extends RefCounted

const Cards = preload("res://ui/float_cards.gd")
const Arts = preload("res://skills/arts.gd")
const State = preload("res://personal/state.gd")
const Spells = preload("res://spells/book.gd")
const GOOD := Color("88f5b0")
const BAD := Color("ff8375")
const MID := HORIZONTAL_ALIGNMENT_CENTER
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT
const ICONS := {
    "sword":[".......##","......###",".....##+.","....##+..",".+.##+...","..+#+....","..++.....",".+..+....","+........"],
    "lance":["......###",".....####",".....###+","....+..+.","...++....","..+......",".+.......","+........","........."],
    "axe":["....+....","..##.+...","..###+...","..##++#..","...++###.","..++..##.",".++......","++.......","+........"],
    "bow":["...++++..","..+...#+.",".+...#.++","+...#..+.",".#.#...+.","..#....+.","..##..+..",".#..#+...","#........"],
    "magic":["....#....","...#+#...","..#+++#..",".#++#++#.","..#+++#..","...#+#...","....#....",".+++++++.",".#######."],
    "fist":["...##....",".##++###.",".++++++++",".##++###+","...++++++","##.+++++.","+++++++..",".+++++...","..####..."]
}


# 只读公开预测。早期章节的 Combat.preview 没有 steps。
static func draw(h: Variant, rect: Rect2, view: Dictionary) -> void:
    var card := Cards.Painter.new()
    card.h = h
    card.origin = rect.position.round()
    card.frame(530,316,Cards.GOLD)
    card.box(225,8,80,198,Cards.INK)
    card.line("预测",225,30,80,19,Cards.GOLD,MID,true)
    card.origin.x += 25
    card.blades()
    card.origin.x -= 25
    for i in 5:
        var y := 101+i*25
        card.box(13,y-20,504,1,Color("35475f"))
        card.line(["生命","伤害","命中","暴击","战场"][i],225,y,80,17,Cards.MIST,MID)
    var p: Dictionary = view.get("preview",{})
    if p.is_empty():
        card.line("暂无预测",12,245,506,20,Cards.MIST,MID)
        return
    var a: Dictionary = view.selected
    var d: Dictionary = view.target
    var art: String = view.get("art_id","")
    var steps: Array = p.get("steps",[])
    var fee: Dictionary = {} if steps.is_empty() else steps[0].get("art_fee",{})
    var old: Dictionary = view.get("previous_preview",{})
    _side(card,view,a,d,"attacker",15,art,fee)
    _side(card,view,d,a,"defender",309,"",{})
    card.box(9,209,512,25,Cards.INK)
    card.line("顺序",16,228,50,17,Cards.GOLD,MID,true)
    card.line(_order(p,a,d,art),76,228,435,18,Cards.PAPER,MID,true)
    card.line("战技" if art != "" else "追击",16,253,50,17,Cards.GOLD,MID,true)
    if art != "":
        card.line(view.get("art_name","战技"),78,253,156,18,Cards.PAPER)
        var price := _price(fee)
        if price == "" and not steps.is_empty():
            price = "免费"
        card.line(price,238,253,112,17,Cards.GOLD,MID)
        card.line("双方不追击",350,253,161,17,Cards.MIST,RIGHT)
    else:
        card.line(_condition(view),78,253,434,17,Cards.PAPER,MID)
    card.line("支援",16,278,50,17,Cards.GOLD,MID,true)
    card.line(_support(view),76,278,436,17,Cards.PAPER,MID)
    card.box(13,284,504,1,Cards.BRASS)
    card.line("生命与顺序按全命中、无暴击估算",15,304,278,16,Cards.MIST)
    if old.is_empty():
        card.line("橙色血条为预计损失",295,304,217,16,Cards.GOLD,RIGHT)
    else:
        card.line("对比换装前",293,304,85,16,Cards.MIST,RIGHT)
        card.line("有利",383,304,55,16,GOOD,MID,true)
        card.line("不利",438,304,66,16,BAD,MID,true)


static func _side(c: Cards.Painter, v: Dictionary, u: Dictionary, foe: Dictionary,
        key: String, x: int, art: String, fee: Dictionary) -> void:
    var p: Dictionary = v.preview[key]
    var old: Dictionary = v.get("previous_preview",{}).get(key,{})
    var left := key == "attacker"
    var tint := Cards.BLUE if u.team == 0 else Cards.RED
    var status := "进攻" if left else "可反击"
    if p.count == 0:
        status = "无法反击" if not left else "无法攻击"
    elif p.count == 2:
        status = "战技连击" if art != "" else ("可追击" if left else "反击×2")
    var color := tint
    if not old.is_empty() and p.count != old.count:
        color = GOOD if (p.count > old.count) == left else BAD
    c.box(x-4,8,214,28,Cards.NIGHT.lerp(tint,0.22))
    c.box(x-4,8,214,2,tint)
    c.line(u.name,x,30,134,20,tint,HORIZONTAL_ALIGNMENT_LEFT,true)
    c.line(status,x+135,30,71,17,color,RIGHT,true)
    var finite: bool = u.has("durability") and not u.get("infinite",false)
    var weapon: String = u.get("weapon","—")
    var spell := Spells.active(u)
    if spell != "" and Spells.TABLE.has(spell):
        weapon = Spells.TABLE[spell][0]+" · "+weapon
    var offset := 0
    if ICONS.has(u.kind):
        var glyph: Array = ICONS[u.kind]
        for row in glyph.size():
            for col in 9:
                var pixel: String = glyph[row][col]
                if pixel in ["#","+"]:
                    c.box(x+2*col,40+2*row,2,2,Cards.PAPER if pixel == "#" else Cards.GOLD)
        offset = 23
    c.line(weapon,x+offset,56,(120 if finite else 206)-offset,18)
    if finite:
        var wear: int = fee.amount if fee.get("key") == "durability" else 0
        var text := "耐久 %d" % u.durability
        if wear > 0:
            text += "→%d" % maxi(0,u.durability-wear)
        c.line(text,x+121,56,85,16,BAD if u.durability <= wear else Cards.MIST,RIGHT)
    c.bar(x,65,206,u,p.remaining_hp,tint)
    var risk: bool = p.remaining_hp <= 0
    var hp_color := _change(p,old,"remaining_hp",left,Cards.PAPER)
    c.line("%d → %d" % [u.hp,p.remaining_hp],x,101,126 if risk else 206,21,hp_color,MID,true)
    if risk:
        c.line("阵亡风险" if left else "预计击杀",x+126,101,80,17,BAD if left else GOOD,MID,true)
    for i in 3:
        var stat: String = ["damage","hit","crit"][i]
        var value := "—"
        var ink := Cards.MIST
        if p.count > 0:
            value = str(p[stat]) + ("" if i == 0 else "%")
            if i == 0 and p.count == 2:
                value += " + %d" % p.follow_damage
            ink = _change(p,old,stat,left,Cards.GOLD if i == 0 else Cards.PAPER)
        c.line(value,x,126+i*25,206,21,ink,MID,true)
    # 代承使首击改用实际承伤者的属性。面板亦取首击。
    for step: Dictionary in v.preview.get("steps",[]):
        if step.source != u.id:
            continue
        if step.has("covered"):
            for member: Dictionary in v.units:
                if member.id == step.target:
                    foe = member
                    break
        break
    var effect := _effect(u,foe,p,art,v.preview,left)
    var terrain := _terrain(u,v.rows)
    if effect != "":
        # 双层像素箭头标出特效。
        for j in 2:
            for k in 4:
                c.box(x+6-2*k,185+j*7+k*2,3,3,Cards.GOLD)
                c.box(x+6+2*k,185+j*7+k*2,3,3,Cards.GOLD)
        c.line(effect,x+17,201,86,16,Cards.GOLD)
    var ground := GOOD if "+" in terrain else Cards.MIST
    if effect != "":
        c.line(terrain,x+104,201,102,16,ground,RIGHT)
    else:
        c.line(terrain,x,201,206,16,ground,MID)


static func _change(p: Dictionary, old: Dictionary, stat: String, left: bool, base: Color) -> Color:
    if old.is_empty():
        return base
    var delta: int = p[stat]-old[stat]
    if stat == "damage":
        delta += p.follow_damage if p.count == 2 else 0
        delta -= old.follow_damage if old.count == 2 else 0
    if delta == 0:
        return base
    return GOOD if (delta > 0) == left else BAD


static func _terrain(u: Dictionary, rows: Array) -> String:
    if not Arts.Combat._on_board(u.pos,rows):
        return ""
    var tile: String = rows[u.pos.y][u.pos.x]
    if tile == "f" and not u.get("flying",false):
        return "林 防+1 避+20"
    return Cards.LAND.get(tile,"")


static func _effect(u: Dictionary, foe: Dictionary, p: Dictionary, art: String,
        preview: Dictionary, left: bool) -> String:
    if p.count == 0:
        return ""
    if foe.get("armored",false):
        if art == "armor":
            return "破甲×3"
        if preview.has("steps") and u.id == 20 and Arts.Relics.equipped(u):
            return "破甲×3" if u.get("personal",{}).get("tier",0) >= 2 else "破甲×2"
    if foe.get("flying",false):
        if u.kind == "bow":
            return "对空×3"
        for e: Dictionary in preview.get("steps",[]):
            if e.source == u.id and e.has("spell") and Spells.TABLE[e.spell][10] == "wind":
                return "对空×2"
    elif u.kind == "lance" and foe.get("mounted",false):
        return "克骑×2"
    if u.kind == "sword" and p.count == 2 and art == "":
        return "追击×1.2"
    if u.kind == "axe" and art == "" and left and u.max_range == 1:
        return "首击命中+5"
    return ""


static func _order(p: Dictionary, a: Dictionary, d: Dictionary, art: String) -> String:
    var order: Array[String] = []
    var steps: Array = p.get("steps",[])
    for e: Dictionary in steps:
        if e.get("splash",false):
            continue
        if e.source == a.id:
            order.append("进攻" if "进攻" not in order else ("连击" if art != "" else "我方追击"))
        elif e.source == d.id:
            if "反击" in order or "先制反击" in order:
                order.append("敌方追击")
            else:
                order.append("先制反击" if order.is_empty() else "反击")
        else:
            order.append("协攻")
    if steps.is_empty():
        order.append("进攻")
        if p.defender.count > 0 and p.attacker.damage < d.hp:
            order.append("反击")
        if p.attacker.count == 2 and p.attacker.remaining_hp > 0 and p.attacker.damage < d.hp:
            order.append("我方追击")
        elif p.defender.count == 2 and p.defender.remaining_hp > 0 and p.defender.damage < a.hp:
            order.append("敌方追击")
    return "  →  ".join(order)


static func _gap(u: Dictionary, note: String) -> int:
    if (u.name+"·") in note:
        var skills := note.get_slice(u.name+"·",1).get_slice(" · ",0)
        if "孤猎" in skills:
            return 2
    if u.id == 32 and State.stage(u) >= 3 and not State.read(u).get("suppressed",false):
        return 3
    return 4


static func _condition(v: Dictionary) -> String:
    var note: String = v.preview.get("note","")
    var result := "双方无追击"
    if v.preview.attacker.count == 2:
        result = "我方可追击"
    elif v.preview.defender.count == 2:
        result = "敌方可追击"
    if not v.preview.has("steps") and v.selected.has("spd") and v.target.has("spd"):
        var a := Arts.Combat.Combatant.new(v.selected,v.rows,{})
        var d := Arts.Combat.Combatant.new(v.target,v.rows,{})
        return "%s   ·   攻速 %d 对 %d，领先4点可追击" % [result,a.speed,d.speed]
    var mine := _gap(v.selected,note)
    var theirs := _gap(v.target,note)
    if mine != theirs:
        return "%s   ·   攻速差门槛  我方%d / 敌方%d" % [result,mine,theirs]
    return result+"   ·   攻速领先%d点且未受限" % mine


static func _price(fee: Dictionary) -> String:
    if fee.is_empty():
        return ""
    return "%s−%d" % [Arts.LABEL.get(fee.key,fee.key),fee.amount]


static func _name(v: Dictionary, id: int) -> String:
    for u: Dictionary in v.units:
        if u.id == id:
            return u.name.left(4)
    return ""


static func _support(v: Dictionary) -> String:
    var p: Dictionary = v.preview
    var parts: Array[String] = []
    var shared := 0
    var support_fee := ""
    for e: Dictionary in p.get("steps",[]):
        if e.has("guard_id"):
            parts.append("%s协防−%d" % [_name(v,e.guard_id),e.prevented])
        if e.has("covered"):
            parts.append("%s代承%d" % [_name(v,e.target),e.damage])
        if e.has("save_id"):
            parts.append("致命保护")
        for amount: int in e.get("shares",{}).values():
            shared += amount
        if e.get("assist",false):
            support_fee = _price(e.get("cost",{}))
    if p.has("assist"):
        var s: Dictionary = p.assist
        var text := "%s协攻 %d伤 %d%%" % [_name(v,s.source),s.damage,s.hit]
        if parts.size() < 2 and support_fee != "":
            text += " "+support_fee
        parts.append(text)
    if shared > 0:
        parts.append("分担%d" % shared)
    if parts.is_empty():
        for branch: Dictionary in p.get("branches",[]):
            var crit: Dictionary = branch.get("critical",{})
            if crit.has("guard_id"):
                return "若暴击，%s协防后伤害%d" % [_name(v,crit.guard_id),crit.damage]
        if v.get("art_id","") != "" or not v.get("assist",true):
            return "协攻关闭"
        return "本次预计无支援"
    return "  ·  ".join(parts)
