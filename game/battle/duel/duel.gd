extends Node2D

signal finished
signal impact(kind: String, critical: bool)
signal contact_material(kind: String, armor: bool, blocked: bool)
signal interrupted

const Portraits = preload("res://assets/portraits/atlas.gd")
const Ford = preload("res://battle/duel/ford.gd")
const Locations = preload("res://battle/duel/locations.gd")
const Art = preload("res://assets/pixel_art.gd")
const Rhythm = preload("res://battle/duel/rhythm.gd")
const Puppet = preload("res://battle/duel/puppet.gd")
const Crossing = preload("res://battle/duel/crossing.gd")
const ENTER := 0.78
const EXIT := 0.60
const IMPACT := Rhythm.IMPACT
const ACTOR_SCALE := 0.83
const FLOOR_Y := 565.0
const INK := Color("101629")
const GOLD := Color("ffd686")
const CREAM := Color("fff3d9")
const SKIP := Rect2(1084, 668, 174, 52)

var foreground := preload("res://battle/duel/foreground.gd").new()
var puppet := Puppet.new()
var art := Art.new()
var font := SystemFont.new()
var backdrop: Texture2D
var stages: Dictionary = {}
var units: Array[Dictionary] = []
var actors: Dictionary = {}
var cells: Array[Vector2] = []
var records: Array = []
var encounter := preload("res://battle/duel/encounter.gd").new()
var exchange: Array = []
var speech_time := 0.0
var elapsed := 0.0
var speed := 1.0
var boost := false
var preview_speed := 1.0
var map_parent := Transform2D.IDENTITY
var resume_board := false
var beats: Array[Rhythm] = []
var ending := 0.0
var reduced := false
var demo := false
var field: Node2D
var original: Transform2D
var sidebar: CanvasItem
var location := "白 榆 河 渡 口"


func _ready() -> void:
    font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei"])
    font.font_weight = 700
    hide()
    set_process(false)
    backdrop = Ford.new().landscape()
    stages[-1] = backdrop


func set_stage(chapter: int, route: String = "") -> void:
    foreground.chapter = chapter
    foreground.route = route
    if chapter >= 100:
        backdrop = Art.Extra.backdrop(chapter)
        return
    if chapter >= 5:
        var world := Art.World.backdrop(chapter,route)
        if world:
            backdrop = world
            return
    if not stages.has(chapter):
        var scene := Art.Frontier.backdrop(chapter)
        stages[chapter] = scene if scene else Locations.new().landscape(chapter)
    backdrop = stages[chapter]


func play(board: Node2D, a: Dictionary, b: Dictionary, events: Array, fast: bool, showcase := false, participants: Array = []) -> void:
    demo = showcase
    field = board
    original = board.transform
    # 冻结尚未完成的地图跟随，避免两套镜头在同一帧写入位置。
    resume_board = not demo and board.is_processing()
    if resume_board:
        board.set_process(false)
    units.assign([a, b] if a.team == 0 else [b, a])
    foreground.prepare(board,units,demo)
    actors = {a.id:a,b.id:b}
    for participant: Dictionary in participants:
        actors[participant.id] = participant
    cells.clear()
    for u: Dictionary in units:
        cells.append(board.to_global(Vector2(u.pos) * 32 + Vector2(16, 16)))
    map_parent = global_transform.affine_inverse()*board.global_transform*original.affine_inverse()
    records = events
    beats.clear()
    ending = ENTER if not demo else 0.0
    var remaining := {}
    # 近战从斜对面起步，后续事件继承落脚点。远程保留射击距离。
    var feet := Vector2(325,955)
    if not events.is_empty():
        var first: Dictionary = actors[events[0].source]
        if first.kind in ["sword","lance","axe","fist"]:
            feet = Vector2(362,807) if first.team==0 else Vector2(473,918)
    var previous := {}
    for event: Dictionary in events:
        var source: Dictionary = actors[event.source]
        var victim: Dictionary = actors[event.target]
        var display := event.duplicate()
        display.finishing = event.hit and event.damage>=hp_before(beats.size(),victim)
        var beat := Rhythm.new(source.kind,display,ending,Puppet.Stance.new(source).tier(),
            previous,beats.size()+1<events.size(),feet,source.team,Puppet.mount_id(source)>=0)
        feet = beat.planted
        previous = event
        # 只读演出账本。已结算事件不再扣减，零耐久也不移除武器。
        var uses: int = remaining.get(source.id,source.get("durability",-1))
        beat.exhausted = event.get("weapon_broken",false)
        if not event.get("committed",false) and uses > 0:
            for key in ["art_fee","cost"]:
                var fee: Dictionary = event.get(key,{})
                if fee.get("key","") == "durability" and (key == "cost" or event.get("payer",source.id) == source.id):
                    uses = maxi(0,uses-int(fee.amount))
                    remaining[source.id] = uses
                    if uses == 0: beat.exhausted = true
        beats.append(beat)
        ending = beat.end
    speech_time = 0.0
    if demo:
        exchange.clear()
    elapsed = 0.0
    speed = 1.65 if fast else 1.0
    if demo:
        speed *= clampf(preview_speed,0.1,2.0)
    show()
    queue_redraw()
    set_process(true)
    await finished


func skip() -> void:
    if visible:
        boost = false
        exchange.clear()
        interrupted.emit()
        field.transform = original
        if resume_board:
            field.set_process(true)
            resume_board = false
        if sidebar:
            sidebar.modulate.a = 1.0
        set_process(false)
        hide()
        finished.emit()


func _process(delta: float) -> void:
    var before := elapsed
    elapsed += delta * (maxf(2.4,speed) if boost else speed)
    if not exchange.is_empty() and elapsed>=ENTER:
        # 固定在双方落地的一帧，避免提前触发暴击与打击音效。
        speech_time += elapsed-ENTER
        elapsed = ENTER-0.0001
        if speech_time>=2.05:
            exchange.pop_front()
            speech_time = 0.0
    for i in beats.size():
        var beat := beats[i]
        var hit: Dictionary = records[i]
        if hit.hit and hit.crit and before<=beat.start and elapsed>beat.start:
            impact.emit("glint",false)
        if hit.hit and before<beat.contact and elapsed>=beat.contact:
            impact.emit(beat.kind,hit.crit)
            if not demo:
                contact_material.emit(beat.kind,actors[hit.target].get("armored",false),hit.damage==0)
    if elapsed >= ending + EXIT:
        skip()
    else:
        if sidebar and not demo:
            sidebar.modulate.a = 1.0 - smoothstep(0.0,0.36,transition())
        if not demo and not reduced:
            var frame := Crossing.camera(map_parent*original,to_local(cells[0]),to_local(cells[1]),transition())
            field.transform = map_parent.affine_inverse()*frame
        queue_redraw()


func transition() -> float:
    if demo:
        return 1.0
    return smoothstep(0.0, ENTER, elapsed) * (1.0 - smoothstep(ending, ending + EXIT, elapsed))


func map_pair(z: float) -> void:
    if demo or z>=0.84:
        return
    # 在侧景下面绘制原格角色，保留棋盘坐标以采样火光、林荫和朝向。
    draw_set_transform_matrix(global_transform.affine_inverse()*field.global_transform)
    var leaving := elapsed>=ending
    for i in 2:
        var unit := units[i]
        var remaining := hp_before(records.size(),unit) if leaving else int(unit.hp)
        if remaining<=0:
            continue
        var cell := Vector2(unit.pos)*32+Vector2(16,16)
        var facing := Crossing.bearing(unit.pos,units[1-i].pos)
        if not reduced:
            Crossing.markers(self,cell,i,z)
        if field.get("actors") and field.get("_view") is Dictionary:
            var shown := unit.duplicate()
            shown.hp = remaining
            field.get("actors").draw(self,art,shown,cell,"idle" if reduced else "ready",z,facing,field.get("_view"))
        else:
            art.draw_unit(self,unit,cell,"idle",z)
    draw_set_transform(Vector2.ZERO)


func caption(s: String, x: float, y: float, size: int, tint: Color) -> void:
    var pos := Vector2(x - 200, y)
    draw_string_outline(font, pos, s, HORIZONTAL_ALIGNMENT_CENTER, 400, size, 5, Color(INK, tint.a))
    draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_CENTER, 400, size, tint)


func hp_before(index: int, unit: Dictionary) -> int:
    var hp: int = unit.hp
    for j in index:
        if records[j].target == unit.id:
            hp -= records[j].damage
    return maxi(0,hp)


func gauges(index: int, t: float, alpha: float) -> void:
    var current: Dictionary = records[index]
    var title := "先 攻" if index == 0 else "反 击"
    for j in index:
        if records[j].source == current.source:
            title = "追 击"
            break
    if current.has("covered"):
        title = "代 承"
    elif current.has("guard_id"):
        title = "协 防"
    elif current.get("assist",false):
        title = "协 攻"
    draw_rect(Rect2(0, 0, 1280, 114), Color(INK, alpha * 0.94))
    draw_rect(Rect2(0, 112, 1280, 2), Color(GOLD, alpha * 0.75))
    caption(title, 640, 60, 30, Color(GOLD, alpha))
    caption("第 %d 击" % [index + 1], 640, 91, 17, Color(CREAM, alpha))
    for i in 2:
        var u := units[i]
        if current.get("assist",false) and actors[current.source].team == i and t < 0.98:
            u = actors[current.source]
        if current.has("covered") and actors[current.target].team == i and t < 0.98:
            u = actors[current.target]
        var x := 52 + i * 680
        var color := Color("75d9ff") if i == 0 else Color("ff8d79")
        var hp := hp_before(index, u)
        var shown := float(hp)
        if current.target == u.id:
            shown -= mini(hp,current.damage) * smoothstep(IMPACT, IMPACT + 0.18, t)
        caption(u.name, x + 72, 54, 28, Color(color, alpha))
        caption(u.weapon, x + 240, 52, 20, Color(CREAM, alpha))
        caption("%d / %d" % [roundi(shown), u.max_hp], x + 438, 54, 24, Color(CREAM, alpha))
        draw_rect(Rect2(x, 72, 496, 13), Color("384058", alpha))
        draw_rect(Rect2(x, 72, 496.0 * hp / u.max_hp, 13), Color(GOLD, alpha))
        draw_rect(Rect2(x, 72, 496.0 * shown / u.max_hp, 13), Color(color, alpha))
    caption("演 武 场   /   试 映" if demo else location, 147, 704, 18, Color(GOLD, alpha))
    if alpha<0.01:
        return
    if sidebar and sidebar.get("bindings") and sidebar.get("controls")!="touch":
        preload("res://ui/prompts.gd").strip(self,font,sidebar.get("bindings"),sidebar.get("controls")!="keys",[["accept","加速中" if boost else "长按加速"],["panel","跳过"]],Vector2(1080,696),26,390,false)
    else:
        caption("跳过  ››",1140,704,20,Color(CREAM,alpha))


func glint(pos: Vector2, size: float, color: Color) -> void:
    for axis in [Vector2.RIGHT, Vector2.DOWN]:
        draw_line(pos - axis * size, pos + axis * size, color, maxf(1, size * 0.15))
    draw_circle(pos, size * 0.24, color)


func critical_cue(beat: Rhythm, attacker: int, u: Dictionary) -> void:
    var p := inverse_lerp(beat.start,beat.cue,elapsed)
    var style := Puppet.Stance.new(u)
    var a := smoothstep(0, 0.20, p) * (1.0 - smoothstep(0.78, 1, p))
    if a <= 0.001:
        return
    var d := 1 if attacker == 0 else -1
    var x := 640 - d * 48
    var hue := GOLD if beat.tier == 1 else style.hue
    var light := Color(hue, a)
    draw_rect(Rect2(0,114,1280,557), Color(INK, 0.94 * a))
    # 特写只保留头像和斜向光带。
    var origin := Vector2(x, 380)
    var offset := (p-0.5)*d*96.0 if not reduced else 0.0
    var band := Transform2D(-0.065*d if not reduced else 0.0,Vector2(640+offset,362))
    draw_set_transform_matrix(band)
    draw_rect(Rect2(-720,-156,1440,312), Color("311f39", a))
    for i in 38:
        var streak := fmod(i * 273.0 + (0 if reduced else p * 760), 1700) - 850
        draw_rect(Rect2(d * streak, i * 47 % 243 - 122, 80 + i * 61 % 320, 2 + i % 5), Color("c56642", 0.28 * a))
    draw_line(Vector2(-720,-156),Vector2(720,-156),light,5)
    draw_line(Vector2(-720,-164),Vector2(720,-164),light,1)
    draw_set_transform(Vector2.ZERO)
    if beat.tier == 3:
        draw_set_transform(origin+Vector2(offset+302*d,0),0,Vector2.ONE*2.2)
        style.crest(self,Vector2.ZERO,a)
        draw_set_transform(Vector2.ZERO)
    if a > 0.02:
        var portrait := Portraits.portrait(u.id,"resolve") if u.team == 0 else null
        if portrait:
            var size := 4.6 if reduced else 4.3+smoothstep(0,0.88,p)*0.72
            draw_set_transform(origin+Vector2(offset,0),0,Vector2.ONE*size)
            draw_texture(portrait,Vector2(-48,-56),Color(Color.WHITE,a))
        else:
            var zoom := 8.0 if reduced else 7.5+smoothstep(0,0.88,p)*1.2
            puppet.closeup(self,u,origin+Vector2(offset,-6),zoom,a)
        draw_set_transform(Vector2.ZERO)
    # 发梢可越过上沿，肩甲在下沿收口。
    var left := band*Vector2(-720,156)
    var right := band*Vector2(720,156)
    draw_colored_polygon(PackedVector2Array([left,right,Vector2(right.x,671),Vector2(left.x,671)]),
        Color(INK,a))
    draw_line(left,right,light,5)
    draw_line(left+Vector2(0,8),right+Vector2(0,8),light,1)


func arrow(tip: Vector2, axis: Vector2, fade: float, embedded: bool) -> void:
    var tail := tip - axis * 105
    var normal := axis.orthogonal()
    draw_line(tail,tip,Color(INK,fade),9)
    draw_line(tail,tip,Color("ffc676",fade),4)
    for side in [-1,1]:
        draw_line(tail + axis * 23,tail + normal * side * 8,Color(CREAM,fade),5)
        if not embedded:
            draw_line(tip - axis * 18 + normal * side * 8,tip,Color(CREAM,fade),6)


func effects(event: Dictionary, beat: Rhythm, t: float, pos: Vector2, d: float) -> void:
    if t < IMPACT or t > 0.96:
        return
    var p := clampf((t - IMPACT) / 0.49, 0, 1)
    var tint := GOLD if event.crit else CREAM
    if event.hit and event.damage == 0: tint = Color("9de9ff")
    var k := clampf(p / (0.62 if event.crit else 0.43), 0, 1)
    if event.hit and k < 1.0:
        var fade := 1.0 - k
        var power := 1.0 + beat.tier*0.15
        var contact := pos - Vector2(22*d,0)
        var hot := Color(tint, fade)
        if not reduced:
            glint(contact, 48 * fade * power, hot)
        match "guard" if event.damage == 0 else beat.kind:
            "guard":
                for j in 2:
                    var axis := 0.0 if d > 0 else PI
                    draw_arc(contact-Vector2(54*d,0),66+j*12+k*18,axis-1.1,axis+1.1,10,hot,6-j*3)
            "sword":
                var axis := Vector2(d,0.16 if beat.follow else (-0.18 if beat.tier>0 else 0.0))
                draw_line(contact-axis*114,contact+axis*(40+64*k),Color("8deaff",fade*0.6),12*power)
                draw_line(contact-axis*94,contact+axis*(43+64*k),hot,4*power)
            "axe":
                var arc := PackedVector2Array()
                for j in 17:
                    var s := j / 16.0
                    arc.append(contact + Vector2(d * ((s - 0.5) * 102 - 240 * pow(s - 0.5, 2)), (s - 0.5) * 284))
                draw_polyline(arc, Color("ff9540", fade * 0.68), 28 * power)
                draw_polyline(arc, hot, 11 * power)
                if not reduced:
                    for j in 9:
                        var v := Vector2((j-4)*42, -100 - (j*47 % 104))
                        var at := Vector2(contact.x,550) + v * k + Vector2(0,185*k*k)
                        draw_rect(Rect2(at,Vector2(12,8)), Color("ffc27b",fade))
            "lance":
                for j in [-1,0,1]:
                    var from := contact + Vector2(-d*186, j*19)
                    draw_line(from, contact + Vector2(d*(65+80*k),0),hot,7 if j==0 else 3)
            "fist":
                for n in 2:
                    var wave := clampf(k - n*0.23, 0, 1)
                    if wave > 0 or n == 0:
                        draw_arc(contact, (23+90*wave)*power,0,TAU,32,hot,9-5*wave)
            "magic", "staff", "dragon":
                var hue := Color("ff9048") if beat.kind == "dragon" else Color("76ecff")
                for j in 2:
                    var radius := (40+64*k+j*13)*power
                    draw_arc(contact,radius,0,TAU,6+j*6,Color(hue,fade),4)
            "bow":
                for j in [-1,1]:
                    draw_line(contact+Vector2(-d*85,j*23)*k,contact+Vector2(68*d,0),hot,3)
        var count := 18 if event.crit else (5 if beat.kind == "bow" else 9)
        if reduced: count = 3
        for i in count:
            var ray := Vector2.RIGHT.rotated(i * TAU / count + 0.36)
            var reach := (36 + sqrt(k) * (60 + i*17%58)) * power
            var start := contact + ray * reach
            draw_line(start, start + ray * fade * (22 if beat.kind == "bow" else 46), hot, 5 * fade)
            if beat.tier > 0 and not reduced:
                glint(start,14 * fade,hot)
    if not event.hit and not reduced and p < 0.42:
        var slip := p/0.42
        for j in 3:
            var line := pos+Vector2((slip*78-48-j*11)*d,25*j-35)
            draw_line(line,line+Vector2(68*d,-17),Color(CREAM,0.85*(1-slip)),4-j)
    var text := "闪避"
    if event.hit and event.damage == 0:
        text = "格挡"
    elif event.hit:
        text = "−%d" % event.damage
    caption(text, pos.x, pos.y - 126 - 74 * sqrt(p), 57 if event.crit else 42,
        Color(tint, 1.0 - smoothstep(0.70, 1.0, p)))


func _draw() -> void:
    if not visible or beats.is_empty():
        return
    var index := 0
    while index + 1 < beats.size() and elapsed >= beats[index].end:
        index += 1
    var beat := beats[index]
    var t := beat.phase(elapsed)
    var zoom := transition()
    var event: Dictionary = records[index]
    var striker: Dictionary = actors[event.source]
    var attacker: int = striker.team
    var support: bool = event.get("assist",false) and striker.id != units[attacker].id
    var d := 1.0 if attacker == 0 else -1.0
    var bow := beat.kind == "bow"
    var casting := beat.kind in ["magic","dragon","staff"]
    var ranged := bow or casting
    var landed: bool = event.hit and t >= IMPACT
    var victim: Dictionary = actors[event.target]
    var knocked_down: bool = landed and event.damage >= hp_before(index, victim)
    var severe: bool = event.hit and event.damage > 0 and (event.crit or event.damage*3 >= victim.max_hp)
    var kick := beat.impulse(t) if landed else 0.0
    if severe and not event.crit and not reduced: kick *= 1.32
    var heavy := beat.kind == "axe"
    var hit_pos := Vector2(beat.feet[1-attacker], FLOOR_Y-(161 if Puppet.mount_id(victim)>=0 else 140)*ACTOR_SCALE)
    var shake := Vector2.ZERO
    if landed and not reduced:
        var age := elapsed - beat.contact
        var force := beat.shake * (1.0 - smoothstep(0, 0.26, age))
        shake = Vector2(d * cos(age*78), sin(age*92) * (1.0 if heavy else 0.45)) * force
    var blend := smoothstep(0.45, 0.84, zoom)
    if not demo:
        draw_rect(Rect2(0,0,1280,720),Color(INK,0.42 * sin(PI * zoom)))
        map_pair(zoom)
    Crossing.landscape(self,backdrop,zoom,shake,reduced)
    if beat.tier > 0 and not reduced:
        draw_rect(Rect2(0,114,1280,557),Color(INK,0.45 * smoothstep(0.05,0.34,t) * (1.0-smoothstep(IMPACT,0.65,t))))
        if t > 0.30 and t < 0.60:
            var pulse := smoothstep(0.30,IMPACT,t) * (1.0-smoothstep(IMPACT,0.60,t))
            for j in 32:
                var ray := Vector2.RIGHT.rotated(j*TAU/32)
                var near := hit_pos + ray * (160 + j*31%80)
                var edge := near + ray * (160 + j*43%185)
                var width := ray.orthogonal() * (4 + j%7)
                draw_colored_polygon(PackedVector2Array([near,edge-width,edge+width]), Color(GOLD,pulse*0.36))
    var missile := Vector2.ZERO
    var recoil := Vector2.ZERO
    for i in [1 - attacker, attacker]:
        var actor := striker if i == attacker else victim
        var home := Vector2(beat.feet[i],FLOOR_Y)
        var advance := beat.advance(t)
        if i==attacker:
            home.x = lerpf(home.x,beat.planted[i],advance)
        # 战场和交战使用独立的站位，靠叠化交接，避免角色沿直线飘回地图。
        var pos := home+shake
        var size := ACTOR_SCALE
        var opacity := smoothstep(0.44,0.78,zoom)
        var alive := hp_before(index,units[i]) > 0
        if opacity <= 0:
            continue
        var pose := "idle"
        var phase := fmod(elapsed*0.68,1.0)
        var stride := -1.0
        if (i == attacker and support) or (i != attacker and victim.id != units[i].id):
            # 协攻与代承在原站位换人，不让替补以待机姿势横穿画面。
            var step := smoothstep(0.0,0.13,t)*(1.0-smoothstep(0.79,0.98,t))
            if alive and step<1:
                puppet.draw(self,units[i],pos,size,"idle",phase,opacity*(1.0-step))
            opacity *= step
        var ground := pos.y
        var travel := 0.0
        if i == attacker:
            travel = beat.distance
            var settle := 1.0 if beat.chained else 0.87
            if t<settle:
                pose = "critical" if beat.tier>0 else "attack"
                var motion := t if t<IMPACT else remap(t,IMPACT,settle,IMPACT,Puppet.RECOVER)
                phase = motion/Puppet.RECOVER
                if advance>0 and advance<1:
                    stride = advance
            if not ranged and not reduced and travel>80 and advance>0.72 and t<IMPACT:
                var dust := smoothstep(0.72,1.0,advance)
                for j in 4:
                    var trail := Vector2(-d*(26+j*14+32*dust),-dust*(9+4*j))
                    draw_rect(Rect2(pos+trail,Vector2(11,4)),Color(GOLD,0.42*(1.0-dust)))
        elif event.hit:
            var guarding: bool = event.damage == 0 or event.has("guard_id") or event.has("covered") or event.has("save_id")
            recoil = Vector2(d*kick*beat.recoil*(0.35 if guarding else 1.0),0.0)
            if knocked_down:
                pose = "defeat"
                phase = inverse_lerp(IMPACT,0.97,t)
                if not reduced:
                    var retreat := d*(beat.recoil+68)*smoothstep(0.63,0.94,t)
                    pos.x += retreat
                    recoil.x += retreat
            elif guarding and t >= 0.35 and t < 0.78:
                pose = "block"
                phase = inverse_lerp(0.35,0.78,t)
            elif landed and t < 0.87:
                pose = "hurt"
                phase = inverse_lerp(IMPACT,0.87,t)
        elif t >= 0.31 and t < 0.84:
            pose = "dodge"
            phase = inverse_lerp(0.31,0.84,t)
            var dodge := smoothstep(0.31,IMPACT,t)-smoothstep(0.60,0.84,t)
            recoil.x = d*42*dodge
        var hp := hp_before(index,actor)
        var ready := 0.0
        if i != attacker:
            if landed: hp -= event.damage
            if hp > 0 and index+1 < records.size() and records[index+1].source == actor.id:
                ready = smoothstep(0.78,0.93,t)
        elif beat.counter:
            ready = 1.0-smoothstep(0,0.18,t)
        var link := 0.0
        if i==attacker and beat.kind=="sword":
            if beat.follow:
                link = 1.0-smoothstep(0.0,0.26,t)
            if beat.chained and beats[index+1].follow:
                link += smoothstep(0.61,0.96,t)
        puppet.draw(self,actor,pos,size,pose,phase,opacity,stride,hit_pos.y,reduced,
            hp,ready,1.0 if severe else 0.0,ground,travel,beat.follow and i==attacker,
            absf(beat.planted.y-beat.planted.x),absf(recoil.x) if not knocked_down else 0.0,link)
        if i == attacker:
            missile = puppet.missile_origin
    foreground.draw(self,0.0 if reduced else elapsed,blend,shake)
    if casting:
        spell(t,missile,hit_pos+shake,landed,beat.kind)
    if bow and t >= Rhythm.BOW_LOOSE:
        var flight := inverse_lerp(Rhythm.BOW_LOOSE, IMPACT, t)
        if flight < 1.0 or (not event.hit and flight < 1.85):
            var tip := missile.lerp(hit_pos-Vector2(d*30,0),flight)
            tip.y -= 8*sin(PI*flight)
            var slope := (hit_pos.y-missile.y-25*cos(PI*flight))/maxf(80,absf(hit_pos.x-missile.x))
            arrow(tip,Vector2(d,slope).normalized(),1.0,false)
        elif landed and event.damage > 0 and t < 0.82:
            var age := elapsed - beat.contact
            var vibration := 0.0 if reduced else sin(age * 96) * 0.19 * exp(-age * 9)
            var tip := hit_pos + shake + recoil - Vector2(26*d,0)
            arrow(tip, Vector2(d,0.08+vibration),1.0-smoothstep(0.67,0.82,t),true)
    effects(event,beat,t,hit_pos + shake,d)
    feedback(event,beat,t,hit_pos,d,knocked_down)
    gauges(index,t,smoothstep(0.45,1.0,zoom))
    if elapsed >= beat.start and elapsed < beat.cue and beat.tier > 0:
        critical_cue(beat,attacker,striker)
    if not exchange.is_empty() and speech_time>0:
        var frame := Rect2(238,540,804,102)
        draw_rect(frame,Color("0c1429f5"))
        draw_rect(frame,GOLD,false,2)
        var line: Array = exchange.front()
        draw_string(font,Vector2(266,576),line[0],HORIZONTAL_ALIGNMENT_LEFT,750,22,GOLD)
        draw_string(font,Vector2(266,616),line[1],HORIZONTAL_ALIGNMENT_LEFT,750,23,CREAM)


func spell(t: float, hand: Vector2, target: Vector2, hit: bool, kind: String) -> void:
    if t < 0.09 or t >= 0.67:
        return
    var fire := kind == "dragon"
    var tint := Color("ffad4f") if fire else Color("7fe5ff")
    if kind == "staff":
        var glow := smoothstep(0.10,0.31,t)*(1.0-smoothstep(IMPACT,0.67,t))
        glint(hand,36*glow,Color(CREAM,glow))
        var pillar := target if hit or t <= IMPACT else target+Vector2(0,130*smoothstep(IMPACT,0.67,t))
        for j in range(-2,3):
            var top := Vector2(pillar.x+j*26,114)
            var length := smoothstep(0.26+abs(j)*0.03,IMPACT,t)
            draw_line(top,top.lerp(pillar+Vector2(j*18,18),length),Color("a1ffdb",glow*0.50),12)
        return
    var origin := hand
    var windup := smoothstep(0.09,0.27,t)
    var fade := 1.0 - smoothstep(0.31,0.45,t)
    if fade > 0:
        for i in 2:
            draw_arc(origin,windup*(44+i*15),t*8,TAU+t*8,6,Color(tint,fade),3)
        glint(origin,23*windup,Color(CREAM,fade))
    var flight := maxf(0.0,(t-0.28)/(IMPACT-0.28))
    if hit:
        flight = minf(flight,1.0)
    if fire:
        # 龙息自口部持续喷出，前端随飞行进度扩宽，闪避时越过原目标。
        var strength := smoothstep(0.28,0.37,t)*(1.0-smoothstep(IMPACT,0.62,t))
        if strength > 0:
            var front := origin.lerp(target,flight)
            var colors := [Color("ed5129"),Color("ffb238"),CREAM]
            for layer in 3:
                var outline := PackedVector2Array()
                for i in 46:
                    var j := i if i <= 22 else 45-i
                    var f := j/22.0
                    var at := origin.lerp(front,f)
                    var sway := 0.0 if reduced else sin(f*12-t*34)
                    at.y += sway*17*f
                    var radius := strength*(9+f*37)*(1.0-layer*0.36)
                    radius *= 0.84+0.16*sin(i*5.0+layer)
                    at.y += radius*(-1 if i <= 22 else 1)
                    outline.append(at.round())
                if absf(front.x-origin.x) > 46 and strength > 0.28:
                    draw_colored_polygon(outline,Color(colors[layer],strength*0.89))
                draw_circle(front,(31-layer*11)*strength,Color(colors[layer],strength))
        return
    for i in 13:
        var progress := maxf(0.0,flight-i*0.024)
        var point := origin.lerp(target,progress)
        point.y -= sin(PI*progress)*60
        var power := windup * (1.0-i/13.0) * (1.0-smoothstep(IMPACT,0.62,t))
        draw_circle(point,26*power,Color(tint,0.54*power))
        draw_circle(point,14*power,Color(CREAM,power))


func feedback(event: Dictionary, beat: Rhythm, t: float, target: Vector2, d: float, down: bool) -> void:
    var fade := smoothstep(0.32,IMPACT,t)*(1.0-smoothstep(0.87,0.995,t))
    if fade <= 0:
        return
    var guard: int = event.get("guard_id",event.get("save_id",-1))
    if fade > 0.02 and (guard >= 0 or event.has("covered")):
        var helper: Dictionary = actors.get(guard,{})
        var label := "代承" if event.has("covered") else "协防"
        if event.has("save_id"): label = "救援"
        if event.has("prevented") and t >= IMPACT: label += "  减伤 %d" % event.prevented
        if not helper.is_empty():
            label = helper.name+"  "+label
        caption(label,target.x,627,24,Color("a3eeff",fade))
        var shield := PackedVector2Array()
        for point in [Vector2(0,-86),Vector2(48,-62),Vector2(40,22),Vector2(0,73),
                Vector2(-40,22),Vector2(-48,-62),Vector2(0,-86)]:
            shield.append(target+Vector2(-d*83,0)+point*fade)
        draw_colored_polygon(shield,Color("69c9ff",fade*0.23))
        draw_polyline(shield,Color("a8f6ff",fade),4)
    if t < IMPACT:
        return
    var source: Dictionary = actors[event.source]
    if beat.exhausted or source.get("durability",-1) == 0:
        var center := Vector2(640-315*d,590)
        var scatter := smoothstep(IMPACT,0.79,t)
        if beat.exhausted and not reduced:
            for i in 7:
                var chip := center+Vector2((i-3)*31,-64-i*37%53)*scatter
                chip.y += 118*scatter*scatter
                draw_rect(Rect2(chip,Vector2(7,4)),Color("ffbd85",1.0-scatter))
        var notice := "武器损坏" if event.get("weapon_broken",false) else "耐久已耗尽"
        caption(notice,640-315*d,626,24,Color("ffbc7e",fade))
    if down:
        caption("击 倒",target.x,181,35,Color(GOLD,smoothstep(0.63,0.71,t)*fade))
