extends RefCounted

const Roster = preload("res://progression/roster.gd")
const Trial = preload("res://core/contracts/trial.gd")
const Portraits = preload("res://assets/portraits/atlas.gd")
const KINDS := ["sword","lance","axe","bow","fist","magic","staff","dragon"]
const TITLES := ["剑　突刺","枪　挺枪","斧　重劈","弓　贯射","拳套　震击","法器　魔弹","杖　圣光","龙石　吐息"]
const HEROES := [1,3,4,5,14,7,10,26,2,11]
# 常规选角仍在罗兰后回到「随武器」。步剑快捷键独立使用末位凯尔。
const ROLAND := 9
const KAEL := 10
const FOLLOW_TITLES := ["追击","暴击 → 普攻","双暴击","落空 → 追击","反击后暴击追击"]
enum Counter { ORIGINAL, LIGHT, HEAVY, ARMOR, SHIELD, PARRY, DUCK, LEAN, STEP, FALL }
const COUNTERS := ["反击","我方轻伤反击","重创反击","重甲受击","架势防御","偏转格挡","低身闪避","侧仰闪避","撤步闪避","我方倒地"]
const SCENES := ["普攻 → 暴击","普攻","暴击","闪避","格挡","反击","追击","击倒"]
const SCENE_KEYS := ["pair","normal","critical","dodge","block","counter","follow","defeat"]
const MOUNTS := ["随角色","步战","战马","飞龙","狮鹫"]
const BEASTS := ["","","courier","ember","bronze_beak"]
const OPTIONS := ["arena_actor","arena_mount","arena_speed","arena_play","back"]

const Prince = preload("res://battle/duel/prince.gd")
const HEIGHTS := [Prince.EDGE,160,Prince.SILHOUETTE,192,0,128]
const MODELS := ["单手 · D","旧版 · C 160","剪影 · D","旧版 · C 192","分件原版","旧版 · C 128"]
var model := 0:
    get:
        # 主场景通过 HEIGHTS[model] 传入试演档位，旧版仅属于王子。
        return 0 if actor in [ROLAND,KAEL] else model
var weapon := 0
var actor := 0
var mount := 0
var scene := 0
var counter_index := Counter.ORIGINAL
var follow_index := 0
const FINISH := ["击倒","暴击收招","首领战","残血获胜","昔日同伴","获得经验","升级"]
var finish_index := 0
var cast_id := 0
var slow := false


func showing_reaction() -> bool:
    return SCENE_KEYS[scene]=="counter" and counter_index!=Counter.ORIGINAL


func fighter() -> Dictionary:
    var unit := Roster.make(cast_id if cast_id>0 else (HEROES[weapon] if actor==0 else HEROES[actor-1]),Vector2i(2,5))
    if cast_id==0 and (unit.kind!=KINDS[weapon] or KINDS[weapon]=="staff"):
        unit.kind = KINDS[weapon]
        unit.weapon = "治疗杖" if unit.kind=="staff" else Roster.EQUIPPED[HEROES[weapon]]
    if showing_reaction():
        unit.merge({"on_foot":true,"mounted":false,"flying":false,"mount":""},true)
        if counter_index==Counter.ARMOR:
            unit.armored = true
        if counter_index==Counter.PARRY and unit.kind not in ["sword","lance","axe"]:
            unit.kind = "sword"
            unit.weapon = "铁剑"
    elif mount!=0:
        unit.on_foot = mount==1
        unit.mounted = mount>1
        unit.mount = BEASTS[mount]
    return unit


func strike(a: Dictionary, b: Dictionary, damage: int, crit := false, hit := true) -> Dictionary:
    return {"source":a.id,"target":b.id,"damage":damage,"hit":hit,"crit":crit}


func sample() -> Dictionary:
    # 每次新建演员和演出记录，任意搭配仅用于动作展示。
    var a := fighter()
    var roster := Trial.roster()
    var b: Dictionary = roster[8]
    var ranged: bool = a.kind in ["bow","magic","staff","dragon"]
    if showing_reaction():
        # 弓箭引出架势防御和低身，斧劈引出撤步，其余由右侧枪骑士进攻。
        if counter_index in [Counter.SHIELD,Counter.DUCK] or (ranged and counter_index in [Counter.LIGHT,Counter.HEAVY]):
            b = roster[5]
        elif counter_index==Counter.STEP:
            b = roster[3]
    elif ranged:
        b.merge({"kind":"bow","weapon":"钢弓"},true)
    var normal := strike(a,b,5)
    var events := [normal]
    match SCENE_KEYS[scene]:
        "pair": events.append(strike(a,b,15,true))
        "critical": events = [strike(a,b,15,true)]
        "dodge": events = [strike(a,b,0,false,false)]
        "block": events = [strike(a,b,0)]
        "counter":
            match counter_index:
                Counter.ORIGINAL: events.append(strike(b,a,4))
                Counter.LIGHT: events.append(strike(b,a,2))
                Counter.HEAVY: events.append(strike(b,a,10,true))
                Counter.ARMOR: events = [strike(b,a,3)]
                Counter.SHIELD,Counter.PARRY: events = [strike(b,a,0)]
                Counter.DUCK,Counter.LEAN,Counter.STEP: events = [strike(b,a,0,false,false)]
                Counter.FALL: events = [strike(b,a,a.hp)]
        "follow":
            match follow_index:
                0: events.append(strike(a,b,6))
                1: events = [strike(a,b,15,true),normal]
                2: events = [strike(a,b,15,true),strike(a,b,15,true)]
                3: events = [strike(a,b,0,false,false),strike(a,b,6)]
                4: events = [normal,strike(b,a,4),strike(a,b,15,true)]
        "defeat":
            if finish_index==2: b.rank = "boss"
            if finish_index==3: a.hp = 1
            if finish_index==4: b.former_ally = true
            events = [strike(a,b,b.hp,finish_index==1)]
    # 只给试演演员补足生命，避免连击中途倒下或触发意外击倒。
    if SCENE_KEYS[scene]!="defeat" and not (showing_reaction() and counter_index==Counter.FALL):
        for unit: Dictionary in [a,b]:
            var required := 1
            for event: Dictionary in events:
                if event.target==unit.id:
                    required += int(event.damage)
            unit.hp = maxi(unit.hp,required)
            unit.max_hp = maxi(unit.max_hp,unit.hp)
    return {"a":a,"b":b,"events":events}


func select(key: String) -> void:
    match key:
        "arena_model": model = (model+1)%HEIGHTS.size()
        "arena_actor": actor = 0 if actor>=ROLAND else actor+1
        "arena_sword":
            actor = next_sword()
            weapon = 0
            mount = 1
        "arena_mount": mount = (mount+1)%MOUNTS.size()
        "arena_speed": slow = not slow
        _:
            var index := SCENE_KEYS.find(key.trim_prefix("arena_"))
            if index>=0:
                counter_index = (counter_index+1)%COUNTERS.size() if index==scene and SCENE_KEYS[index]=="counter" else 0
                follow_index = (follow_index+1)%FOLLOW_TITLES.size() if index==scene and SCENE_KEYS[index]=="follow" else 0
                finish_index = (finish_index+1)%FINISH.size() if index==scene and SCENE_KEYS[index]=="defeat" else 0
                scene = index


func next_sword() -> int:
    if actor==ROLAND: return KAEL
    if actor==KAEL: return 0
    return ROLAND if actor in [0,1] and weapon==0 else 0


func neighbor(keys: Array, key: String, op: String) -> String:
    var i := maxi(keys.find(key),0)
    var col := floori(i/8.0)
    var row := i%8
    if op in ["up","down"]:
        row = posmod(row+(1 if op=="down" else -1),keys.size()-16 if col==2 else 8)
    else:
        col = posmod(col+(1 if op=="right" else -1),3)
        if col==2:
            row = clampi(row-(24-keys.size()),0,keys.size()-17)
        elif i>=16:
            row += 24-keys.size()
    return keys[col*8+row]


func option(h: Control, key: String, title: String, x: int, row: int, chosen: bool) -> void:
    h.button(key,("◆  " if chosen else "")+title,x,155+row*59,302,52)
    var button: Button = h.buttons[key]
    button.add_theme_color_override("font_color",h.GOLD if chosen else h.IVORY)
    button.add_theme_stylebox_override("normal",h.style(Color("27435a") if chosen else Color("192940"),
        h.GOLD if chosen else h.EDGE))


func prepare(h: Control) -> void:
    var modern: bool = HEIGHTS[model] in [Prince.EDGE,Prince.SILHOUETTE]
    var foot_sword := mount==1 if actor==ROLAND else actor in [0,1,KAEL] and mount<=1
    for i in 8:
        var cutting := i==0 and modern and foot_sword
        option(h,"demo_"+KINDS[i],"剑　斜砍" if cutting else TITLES[i],106,i,i==weapon)
    for i in 8:
        var title: String = SCENES[i]
        if SCENE_KEYS[i]=="counter":
            title = "%s  %d/%d  ›" % [COUNTERS[counter_index],counter_index+1,COUNTERS.size()]
        if SCENE_KEYS[i]=="follow":
            title = "%s  %d/%d  ›" % [FOLLOW_TITLES[follow_index],follow_index+1,FOLLOW_TITLES.size()]
        if SCENE_KEYS[i]=="defeat":
            title = "%s  %d/%d  ›" % [FINISH[finish_index],finish_index+1,FINISH.size()]
        option(h,"arena_"+SCENE_KEYS[i],title,454,i,i==scene)
    var u := fighter()
    var auto_sword := actor==0 and weapon==0 and mount==1
    var cast_title: String = "随武器" if actor==0 else u.name
    if auto_sword: cast_title = u.name+" · 选定可换版"
    var riding: String = "随角色 · 切到步战可换人" if mount==0 and actor==0 and weapon==0 else MOUNTS[mount]
    if showing_reaction(): riding = MOUNTS[mount]+" · 本段步战"
    var captions := ["角色　"+cast_title+"   ›",
        "骑乘　"+riding+"   ›","慢动作　"+("开  ×0.5" if slow else "关  ×1"),
        "开始试演　"+TITLES[weapon].get_slice("　",0),"返回主菜单"]
    var keys := OPTIONS.duplicate()
    # 副屏固定两行各三格。选定王子时保留版本键，其余配置复用此格。
    if u.id==1 and Prince.eligible(u) and not auto_sword:
        keys.insert(3,"arena_model")
        captions.insert(3,"王子步剑　"+MODELS[model]+"   ›")
    else:
        var next := next_sword()
        var next_id: int = HEROES[0] if next==0 else HEROES[next-1]
        var name: String = Roster.Data.MEMBERS[next_id].name
        keys.insert(3,"arena_sword")
        captions.insert(3,"步剑换人　→ "+name)
    for i in keys.size():
        h.button(keys[i],captions[i],802,320+i*52,372,50,keys[i]=="arena_play")


func draw(h: Control) -> void:
    h.box(0,0,1280,720,Color("07132888"))
    h.box(74,48,1132,590,Color("101b2bf2"))
    h.frame(Rect2(74,48,1132,590),h.GOLD)
    h.label("演 武 场",106,99,220,35,h.IVORY,HORIZONTAL_ALIGNMENT_LEFT,true)
    h.label("重复选择「反击」「追击」「击倒」切换片段，击倒末两项试演成长",328,97,846,21,h.MUTED,h.RIGHT)
    h.box(106,114,1068,1,h.EDGE)
    for i in 3:
        h.label(["武 器   /   立即试演","招 式   /   选择片段","出 场   /   试演配置"][i],106+348*i,142,302,18,h.GOLD,HORIZONTAL_ALIGNMENT_LEFT,true)
    var u := fighter()
    h.box(802,155,372,161,Color("1d354c"))
    h.draw_texture_rect(Portraits.display(u.id,"resolve"),Rect2(810,161,132,154),false)
    var signature: bool = Prince.standard_actor(u) or (Prince.eligible(u) and HEIGHTS[model]==Prince.EDGE)
    h.label(u.name,952,190 if signature else 202,213,27,h.IVORY,HORIZONTAL_ALIGNMENT_LEFT,true)
    if signature:
        h.label(Prince.Rhythm.Style.NOTES[u.id],952,217,213,17,h.MUTED)
    h.label(u.role+"  ·  "+u.weapon,952,244,213,19,h.BLUE)
    var title: String = FOLLOW_TITLES[follow_index] if SCENE_KEYS[scene]=="follow" else SCENES[scene]
    if SCENE_KEYS[scene]=="counter": title = COUNTERS[counter_index]
    if SCENE_KEYS[scene]=="defeat": title = FINISH[finish_index]
    h.label(title,952,288,213,21,h.GOLD,HORIZONTAL_ALIGNMENT_LEFT,true)
    var hint := "选「步剑换人」轮换艾德里安、罗兰、凯尔"
    if weapon!=0:
        if Prince.standard_actor(u):
            hint = "个人步战 · "+u.name+"　可开启慢动作查看发力和收招"
        else:
            hint = "角色选「随武器」、骑乘选「步战」可查看标准动作"
    elif actor==0 and weapon==0 and mount==0:
        hint = "骑乘切到「步战」，可轮换艾德里安、罗兰、凯尔"
    elif actor==1 and weapon==0 and mount<=1:
        hint = "选「角色」换人，再用「步剑换人」切换三位剑士"
    if showing_reaction():
        hint = "偏转格挡时，非剑枪斧武器临时换为铁剑" if counter_index==Counter.PARRY else "重复选择「反击」查看我方步战受击与闪避"
    h.label(hint+"　·　试演不影响战役与存档",84,676,744,18,h.IVORY)
