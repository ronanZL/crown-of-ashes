extends RefCounted

const Roster = preload("res://progression/roster.gd")
const Trial = preload("res://core/contracts/trial.gd")
const Portraits = preload("res://assets/portraits/atlas.gd")
const KINDS := ["sword","lance","axe","bow","fist","magic","staff","dragon"]
const TITLES := ["剑　突刺","枪　挺枪","斧　重劈","弓　贯射","拳套　震击","法器　魔弹","杖　圣光","龙石　吐息"]
const HEROES := [1,3,4,5,14,7,10,26]
const SCENES := ["普攻 → 暴击","普攻","暴击","闪避","格挡","反击","追击","击倒"]
const SCENE_KEYS := ["pair","normal","critical","dodge","block","counter","follow","defeat"]
const MOUNTS := ["随角色","步战","战马","飞龙","狮鹫"]
const BEASTS := ["","","courier","ember","bronze_beak"]
const OPTIONS := ["arena_actor","arena_mount","arena_speed","arena_play","back"]

var weapon := 0
var actor := 0
var mount := 0
var scene := 0
var slow := false


func fighter() -> Dictionary:
    var unit := Roster.make(HEROES[weapon] if actor==0 else HEROES[actor-1],Vector2i(2,5))
    unit.kind = KINDS[weapon]
    unit.weapon = "治疗杖" if unit.kind=="staff" else Roster.EQUIPPED[HEROES[weapon]]
    if mount!=0:
        unit.mounted = mount>1
        unit.mount = BEASTS[mount]
    return unit


func strike(a: Dictionary, b: Dictionary, damage: int, crit := false, hit := true) -> Dictionary:
    return {"source":a.id,"target":b.id,"damage":damage,"hit":hit,"crit":crit}


func sample() -> Dictionary:
    # 每次新建演员和演出记录，任意搭配仅用于动作展示。
    var a := fighter()
    var b: Dictionary = Trial.roster()[8]
    if a.kind in ["bow","magic","staff","dragon"]:
        b.merge({"kind":"bow","weapon":"钢弓"},true)
    var normal := strike(a,b,5)
    var events := [normal]
    match SCENE_KEYS[scene]:
        "pair": events.append(strike(a,b,15,true))
        "critical": events = [strike(a,b,15,true)]
        "dodge": events = [strike(a,b,0,false,false)]
        "block": events = [strike(a,b,0)]
        "counter": events.append(strike(b,a,4))
        "follow": events.append(strike(a,b,6))
        "defeat": events = [strike(a,b,b.hp)]
    return {"a":a,"b":b,"events":events}


func select(key: String) -> void:
    match key:
        "arena_actor": actor = (actor+1)%(HEROES.size()+1)
        "arena_mount": mount = (mount+1)%MOUNTS.size()
        "arena_speed": slow = not slow
        _:
            var index := SCENE_KEYS.find(key.trim_prefix("arena_"))
            if index>=0:
                scene = index


func neighbor(keys: Array, key: String, op: String) -> String:
    var i := maxi(keys.find(key),0)
    var col := floori(i/8.0)
    var row := i%8
    if op in ["up","down"]:
        row = posmod(row+(1 if op=="down" else -1),OPTIONS.size() if col==2 else 8)
    else:
        col = posmod(col+(1 if op=="right" else -1),3)
        if col==2:
            row = clampi(row-3,0,4)
        elif i>=16:
            row += 3
    return keys[col*8+row]


func option(h: Control, key: String, title: String, x: int, row: int, chosen: bool) -> void:
    h.button(key,("◆  " if chosen else "")+title,x,155+row*59,302,52)
    var button: Button = h.buttons[key]
    button.add_theme_color_override("font_color",h.GOLD if chosen else h.IVORY)
    button.add_theme_stylebox_override("normal",h.style(Color("27435a") if chosen else Color("192940"),
        h.GOLD if chosen else h.EDGE))


func prepare(h: Control) -> void:
    for i in 8:
        option(h,"demo_"+KINDS[i],TITLES[i],106,i,i==weapon)
    for i in 8:
        option(h,"arena_"+SCENE_KEYS[i],SCENES[i],454,i,i==scene)
    var u := fighter()
    var captions := ["角色　"+("随武器" if actor==0 else u.name)+"   ›",
        "骑乘　"+MOUNTS[mount]+"   ›","慢动作　"+("开  ×0.5" if slow else "关  ×1"),
        "开始试演　"+TITLES[weapon].get_slice("　",0),"返回主菜单"]
    for i in OPTIONS.size():
        h.button(OPTIONS[i],captions[i],802,332+i*59,372,52,i==3)


func draw(h: Control) -> void:
    h.box(0,0,1280,720,Color("07132888"))
    h.box(74,48,1132,590,Color("101b2bf2"))
    h.frame(Rect2(74,48,1132,590),h.GOLD)
    h.label("演 武 场",106,99,220,35,h.IVORY,HORIZONTAL_ALIGNMENT_LEFT,true)
    h.label("选择招式与出场角色，点按武器即可试演",328,97,846,21,h.MUTED,h.RIGHT)
    h.box(106,114,1068,1,h.EDGE)
    for i in 3:
        h.label(["武 器   /   立即试演","招 式   /   选择片段","出 场   /   试演配置"][i],106+348*i,142,302,18,h.GOLD,HORIZONTAL_ALIGNMENT_LEFT,true)
    var u := fighter()
    h.box(802,155,372,161,Color("1d354c"))
    h.draw_texture_rect(Portraits.portrait(u.id,"resolve"),Rect2(810,161,132,154),false)
    h.label(u.name,952,202,213,27,h.IVORY,HORIZONTAL_ALIGNMENT_LEFT,true)
    h.label(u.role+"  ·  "+u.weapon,952,244,213,19,h.BLUE)
    h.label(SCENES[scene],952,288,213,21,h.GOLD,HORIZONTAL_ALIGNMENT_LEFT,true)
    h.label("自由搭配仅展示动作，不影响战役与存档",84,676,720,18,h.IVORY)
