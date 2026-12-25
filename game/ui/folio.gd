extends RefCounted

const Faces = preload("res://assets/portraits/atlas.gd")
const Roster = preload("res://progression/roster.gd")
const Trial = preload("res://core/contracts/trial.gd")
const LABELS := ["平静","紧张","微笑","悲伤","愤怒","坚定","错愕","沉思"]
const ACCENTS := ["fac566","8bc6ed","76dbdb","ff9869","9fdb98"]
const LINES := ["我不能再失去任何人！","到此为止。","看准了！","给我让开！","找到破绽了。"]
const SCENES := ["普攻接暴击","普通连击","双暴击","反击后追击","落空后追击","首击暴击"]
var opened := false
var hero := 1
var expression := 0
var scene := 0


func select(key: String) -> void:
    match key:
        "folio_prev": hero = posmod(hero-2,5)+1
        "folio_next": hero = hero%5+1
        "folio_mood": expression = (expression+1)%LABELS.size()
        "folio_scene": scene = (scene+1)%SCENES.size()


func prepare(h: Control) -> void:
    h.button("folio_prev","‹  上一人",62,553,142,54)
    h.button("folio_next","下一人  ›",217,553,142,54)
    h.button("folio_mood","神态   "+LABELS[expression]+"  ›",372,553,202,54)
    h.button("folio_scene",SCENES[scene]+"  ›",587,553,222,54)
    h.button("folio_play","试演招式",822,553,200,54,true)
    h.button("back","返回",1035,553,183,54)


# 与演武场及战役名册隔离，事件只供 Duel 播放。
func sample() -> Dictionary:
    var a := Roster.make(hero,Vector2i(2,5))
    var b: Dictionary = Trial.roster()[8]
    if a.kind=="bow":
        b.merge({"kind":"bow","weapon":"钢弓"},true)
    var events := []
    for token: String in [["hit","crit"],["hit","hit"],["crit","crit"],["hit","counter","crit"],
            ["miss","hit"],["crit"]][scene]:
        var reverse := token=="counter"
        events.append({"source":b.id if reverse else a.id,"target":a.id if reverse else b.id,
            "crit":token=="crit","hit":token!="miss","damage":0 if token=="miss" else (10 if token=="crit" else 4)})
    return {"a":a,"b":b,"events":events}


func draw(h: Control) -> void:
    var unit := Roster.make(hero,Vector2i.ZERO)
    var tint := Color(ACCENTS[hero-1])
    h.box(21,21,1238,678,Color("0b1526f5"))
    h.label("人物画廊",64,86,220,33,h.IVORY,HORIZONTAL_ALIGNMENT_LEFT,true)
    h.label("%02d  /  05" % hero,278,84,155,19,tint)
    h.label(unit.name+"   ·   "+unit.role,452,85,392,31,tint,h.CENTER,true)
    h.label(unit.weapon,922,82,295,22,h.IVORY,h.RIGHT)
    var mood: String = Faces.EXPRESSIONS[expression]
    for i in 3:
        var x := 62+i*392
        var col: Color = h.MUTED if i==0 else tint
        h.box(x,112,372,368,Color("101d32"))
        for j in 32:
            h.box(x,112+j*11,372,11,Color(col,(j/31.0)*0.19))
        h.box(x,112,372,2,col)
        var label: String = ["原版  ·  "+(LABELS[expression] if expression<6 else "平静"),"新版  ·  "+LABELS[expression],"暴击特写"][i]
        h.label(label,x,150,372,19,col,h.CENTER,true)
        var tex := Faces.portrait(hero,mood if expression<6 else "neutral") if i==0 else Faces.display(hero,mood if i==1 else "critical",false)
        var w := 264 if i==0 else 326
        var height := roundi(w*tex.get_height()/float(tex.get_width()))
        h.draw_texture_rect(tex,Rect2(x+(372-w)*0.5,480-height,w,height),false)
        h.box(x,480,372,2,col)
    h.label("「"+LINES[hero-1]+"」",62,526,1156,24,h.IVORY,h.CENTER,true)
    h.label("选择神态与招式，再试演当前人物。试演不影响战役。",64,660,750,18,h.MUTED)
