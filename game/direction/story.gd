extends RefCounted

const Book := preload("res://skills/bond_book.gd")
const Faces := preload("res://assets/portraits/atlas.gd")
const PLAYERS: Texture2D = preload("res://assets/vignettes/players.png")
const SCENES: Texture2D = preload("res://assets/vignettes/scenes.png")
const TOKENS: Texture2D = preload("res://assets/vignettes/tokens.png")
const MOMENTS := ["晨誓","三个饼","红绳","缝在袋口","罗盘"]
const EXTRAS := ["奥斯温","帝国军官","村妇","摆渡人","车夫","北境孩子","传令兵","维克托","旅人","伊蕾娜","塞维兰","无名绘图师","守墓人"]
const ROLES := {"副官":"传令兵","卫士":"传令兵","守军":"传令兵","门卒":"传令兵","斥候":"旅人",
    "书记官":"无名绘图师","记事官":"无名绘图师","联邦代表":"维克托"}
const PRINCE := "艾德里安"
const PARTNERS := ["奥斯温","村妇","埃里克","车夫","奥菲莉娅","塞西莉亚","托比","副官","守墓人",
    "多里安","卫士","薇洛妮卡","卡西乌斯","莉赛特","伊蕾娜","记事官","塞维兰"]
const GOLD := Color("ffd48c")
const PALE := Color("fff2db")
const MUTED := Color("bfd4e3")
const CENTER := HORIZONTAL_ALIGNMENT_CENTER


static func mood(line: String) -> String:
    for word: String in ["殒命","死了","失去","连誓词","没能"]:
        if word in line:
            return "grief"
    for word: String in ["杀","别想","赶出去","收起来！","搜遍","看着我"]:
        if word in line:
            return "angry"
    for word: String in ["谢谢","孩子都在","平安","歇脚","还有汤","太好"]:
        if word in line:
            return "smile"
    for word: String in ["守住","发誓","必须","接过","交给我","跟紧","托付"]:
        if word in line:
            return "resolve"
    return "tense" if "！" in line or "？" in line or "哭" in line else "neutral"


# 无历史依赖，跳页、回看、读档时仍按相同场次定位。
static func casting(view: Dictionary) -> Array:
    var chapter: int = view.chapter
    var speaker: String = view.speech.speaker
    var opening: bool = view.get("opening",true)
    var lead: String = {3:"薇洛妮卡",7:"加雷斯",10:"奥斯温",15:"无名绘图师"}.get(chapter,PRINCE)
    var peer: String = PARTNERS[chapter] if chapter >= 0 and chapter < PARTNERS.size() else "传令兵"
    if not opening:
        peer = {0:"罗兰",2:"摆渡人",3:"北境孩子",6:"书记官",11:"斥候",12:"传令兵",16:"书记官"}.get(chapter,peer)
        if chapter >= 17:
            peer = "书记官"
        if chapter == 15:
            lead = "塞维兰"
    if chapter == 0 and opening:
        var page := int(str(view.get("page","1")).get_slice("/",0))
        if page in [8,9]:
            lead = "奥斯温"
            peer = "卡西乌斯"
        elif page == 3:
            peer = "莉赛特"
        elif page in [4,10]:
            peer = "艾琳娜"
    elif chapter == 1 and opening and speaker in ["村妇","艾琳娜"]:
        lead = "艾琳娜"
    elif chapter == 4 and (speaker == "赫克托" or (opening and speaker == "奥菲莉娅")):
        lead = "赫克托"
    elif chapter == 9 and "港" in view.get("title",""):
        peer = "伊莎贝尔"
    if speaker not in [lead,peer,"作战令","天衡","旁白"]:
        peer = speaker
    return [view.speech.get("left",lead),view.speech.get("right",peer)]


static func scene(view: Dictionary) -> int:
    var chapter: int = view.chapter
    match chapter:
        0:
            return 0 if view.get("opening",true) and int(str(view.get("page","1")).get_slice("/",0)) < 4 else 1
        1: return 2
        2: return 3 if view.get("flags",{}).get("bridge_cut",false) else 8
        3: return 4
        4: return 5 if view.get("opening",true) else 6
        7: return 1
        5,14,15: return 6
        6,11,12: return 5
    return 6 if "塔" in view.get("location","") else 7


static func _actor(hud, who: String, right: bool, active: bool, expression: String, time: float) -> void:
    var id := Book.NAMES.find(who)
    var extra := EXTRAS.find(ROLES.get(who,who))
    if id <= 0:
        id = Faces.COUNT + 1 + (extra if extra >= 0 else EXTRAS.find("旅人"))
    var phase := time + fmod(id * 1.71,3.8)
    var blink := time >= 0.0 and fmod(phase,3.8) < 0.14
    var rise := roundi(2.5*sin(phase*2.3)) if time >= 0.0 else 0
    var tint := Color.WHITE if active else Color(0.59,0.63,0.74)
    var y := (8 if active else 26) + rise
    hud.draw_set_transform(Vector2(1236 if right else 44,y),0,Vector2(-4 if right else 4,4))
    if id <= Faces.STUDIES.size():
        var eyes := "closed" if blink and expression in ["neutral","resolve","smile"] else expression
        var bust := Faces.display(id,eyes,false)
        var height := 106.0*bust.get_height()/bust.get_width()
        hud.draw_texture_rect(bust,Rect2(-5,108-height,106,height),false,tint)
    elif id <= Faces.COUNT and not blink:
        hud.draw_texture(Faces.portrait(id,expression),Vector2.ZERO,tint)
    else:
        var index := id - 1 + (0 if blink else EXTRAS.size())
        var frame := index % 2 * 6 + maxi(0,Faces.MOODS.find(expression))
        hud.draw_texture_rect_region(PLAYERS,Rect2(0,0,96,112),Rect2(frame*96,floori(index/2.0)*112,96,112),tint)
    hud.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)


static func emotion(speech: Dictionary, active: bool, time: float) -> String:
    var key := "mood" if active else "listener"
    var result: String = speech.get(key,mood(speech.text) if active else "neutral")
    for beat: Dictionary in speech.get("beats",[]):
        if time < 0.0 or time >= beat.at:
            result = beat.get(key,result)
    return result


static func draw(hud, view: Dictionary, elapsed: float, line_time: float = -1.0) -> void:
    var speech: Dictionary = view.speech
    var pair := casting(view)
    var time := -1.0 if view.get("reduced",false) else elapsed
    var panel := scene(view)
    hud.draw_texture_rect_region(SCENES,Rect2(0,0,1280,440),Rect2(0,110*panel,320,110))
    if time >= 0.0 and panel in [1,4,6]:
        for j in 32:
            var x := int(4*fposmod(53*j+sin(time+j)*3,320))
            var y := int(4*fposmod(j*17+time*(7+j%6)*(1 if panel==4 else -1),110))
            hud.box(x,y,4,4,PALE if panel==4 else GOLD)
    if view.chapter in range(MOMENTS.size()) and MOMENTS[view.chapter] in speech.text:
        hud.draw_texture_rect_region(TOKENS,Rect2(496,143,288,240),Rect2(0,80*view.chapter,96,80))
    for i in 2:
        if pair[i] == "":
            continue
        var active: bool = pair[i] == speech.speaker
        var expression := emotion(speech,active,time if time<0 or line_time<0 else line_time)
        var id := Book.NAMES.find(pair[i])
        if expression not in (Faces.EXPRESSIONS if id in range(1,6) else Faces.MOODS):
            expression = "neutral"
        _actor(hud,pair[i],i==1,active,expression,time)
    var title: String = view.get("title","")
    var place: String = view.get("location","")
    var brief: String = view.get("brief","")
    if view.chapter in [0,1]:
        place = "王都 · 庆典之夜" if view.chapter==0 else "边境 · 无名村落"
        brief = "护送王子至南门　·　可营救西侧平民" if view.chapter==0 else "守住民居，全灭山贼　·　可到访铁匠铺与猎屋"
    if not view.get("opening",true):
        brief = "全队撤离" if view.chapter == 0 else ("民居安全" if view.chapter == 1 else "作战结束　·　第 %d 回合" % view.get("turn",1))
    hud.box(434,12,412,76,Color("0b1429db"))
    hud.box(462,87,356,2,GOLD)
    hud.label(place,446,39,388,17,MUTED,CENTER)
    hud.label(title,446,74,388,26,PALE,CENTER,true)
    hud.box(0,432,1280,288,Color("0a1122"))
    hud.box(0,432,1280,3,GOLD)
    hud.box(86,437,1108,229,Color("122135"))
    hud.frame(Rect2(86,437,1108,229),Color("906d49"))
    hud.label(speech.speaker,132,482,320,29,GOLD,HORIZONTAL_ALIGNMENT_LEFT,true)
    hud.label(brief,464,480,680,19,MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
    hud.box(132,493,1012,1,Color("576074"))
    var size := 24
    while size>14 and hud.regular.get_multiline_string_size(speech.text,HORIZONTAL_ALIGNMENT_LEFT,1012,size,-1,TextServer.BREAK_GRAPHEME_BOUND).y > 83:
        size -= 1
    hud.draw_multiline_string(hud.regular,Vector2(132,531),speech.text,HORIZONTAL_ALIGNMENT_LEFT,1012,size,-1,PALE,TextServer.BREAK_GRAPHEME_BOUND)
    hud.label(view.get("page",""),132,623,108,18,MUTED)
