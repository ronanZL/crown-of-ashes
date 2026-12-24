extends Node2D

signal finished
signal impact(kind: String, critical: bool)
signal interrupted

const Portraits = preload("res://assets/portraits/atlas.gd")
const Ford = preload("res://battle/duel/ford.gd")
const Locations = preload("res://battle/duel/locations.gd")
const Art = preload("res://assets/pixel_art.gd")
const Rhythm = preload("res://battle/duel/rhythm.gd")
const Puppet = preload("res://battle/duel/puppet.gd")
const ENTER := 0.78
const EXIT := 0.60
const IMPACT := Rhythm.IMPACT
const INK := Color("101629")
const GOLD := Color("ffd686")
const CREAM := Color("fff3d9")
const SKIP := Rect2(1000, 668, 280, 52)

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
var map_scale := 1.0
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
    units.assign([a, b] if a.team == 0 else [b, a])
    actors = {a.id:a,b.id:b}
    for participant: Dictionary in participants:
        actors[participant.id] = participant
    cells.clear()
    for u: Dictionary in units:
        cells.append(board.to_global(Vector2(u.pos) * 32 + Vector2(16, 16)))
    map_scale = board.global_scale.x
    records = events
    beats.clear()
    ending = ENTER if not demo else 0.0
    for event: Dictionary in events:
        var source: Dictionary = actors[event.source]
        var beat := Rhythm.new(source.kind, event, ending)
        beats.append(beat)
        ending = beat.end
    speech_time = 0.0
    if demo:
        exchange.clear()
    elapsed = 0.0
    speed = 1.65 if fast else 1.0
    show()
    queue_redraw()
    set_process(true)
    await finished


func skip() -> void:
    if visible:
        exchange.clear()
        interrupted.emit()
        field.transform = original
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
    if elapsed >= ending + EXIT:
        skip()
    else:
        if sidebar and not demo:
            sidebar.modulate.a = 1.0 - smoothstep(0.0,0.36,transition())
        if not demo and not reduced:
            field.transform = original
            var focus := (cells[0] + cells[1]) * 0.5
            var z := transition()
            var factor := 1.0 + z * 0.85
            field.scale *= factor
            field.position = focus.lerp(Vector2(640,360), z) + (original.origin - focus) * factor
        queue_redraw()


func transition() -> float:
    if demo:
        return 1.0
    return smoothstep(0.0, ENTER, elapsed) * (1.0 - smoothstep(ending, ending + EXIT, elapsed))


func caption(s: String, x: float, y: float, size: int, tint: Color) -> void:
    var pos := Vector2(x - 200, y)
    draw_string_outline(font, pos, s, HORIZONTAL_ALIGNMENT_CENTER, 400, size, 5, Color(INK, tint.a))
    draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_CENTER, 400, size, tint)


func hp_before(index: int, unit: Dictionary) -> int:
    var hp: int = unit.hp
    for j in index:
        if records[j].target == unit.id:
            hp -= records[j].damage
    return hp


func gauges(index: int, t: float, alpha: float) -> void:
    var current: Dictionary = records[index]
    var title := "先 攻" if index == 0 else "反 击"
    for j in index:
        if records[j].source == current.source:
            title = "追 击"
            break
    if demo:
        title = "暴 击" if current.crit else "普 通"
    elif current.has("covered"):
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
            shown -= current.damage * smoothstep(IMPACT, IMPACT + 0.18, t)
        caption(u.name, x + 72, 54, 28, Color(color, alpha))
        caption(u.weapon, x + 240, 52, 20, Color(CREAM, alpha))
        caption("%d / %d" % [roundi(shown), u.max_hp], x + 438, 54, 24, Color(CREAM, alpha))
        draw_rect(Rect2(x, 72, 496, 13), Color("384058", alpha))
        draw_rect(Rect2(x, 72, 496.0 * hp / u.max_hp, 13), Color(GOLD, alpha))
        draw_rect(Rect2(x, 72, 496.0 * shown / u.max_hp, 13), Color(color, alpha))
    caption("演 武 场   /   试 映" if demo else location, 147, 704, 18, Color(GOLD, alpha))
    if sidebar and sidebar.get("bindings") and sidebar.get("controls")!="touch":
        preload("res://ui/prompts.gd").strip(self,font,sidebar.get("bindings"),sidebar.get("controls")!="keys",[["back","跳过"]],Vector2(1160,696),26,224,false)
    else:
        caption("跳过  ››",1140,704,20,Color(CREAM,alpha))


func glint(pos: Vector2, size: float, color: Color) -> void:
    for axis in [Vector2.RIGHT, Vector2.DOWN]:
        draw_line(pos - axis * size, pos + axis * size, color, maxf(1, size * 0.15))
    draw_circle(pos, size * 0.24, color)


func critical_cue(beat: Rhythm, attacker: int, u: Dictionary) -> void:
    var p := (elapsed - beat.start) / Rhythm.REVEAL
    var a := smoothstep(0, 0.20, p) * (1.0 - smoothstep(0.78, 1, p))
    if a <= 0.001:
        return
    var d := 1 if attacker == 0 else -1
    var x := 640 - d * 260
    var light := Color(GOLD, a)
    draw_rect(Rect2(0,114,1280,557), Color(INK, 0.75 * a))
    # A gilt diagonal band wipes in from the attacker's side.
    var origin := Vector2(x, 365)
    var offset := (1.0 - a) * d * -1320 if not reduced else 0.0
    draw_set_transform(Vector2(640 + offset,362), -0.065 * d if not reduced else 0.0)
    draw_rect(Rect2(-720,-128,1440,256), Color("311f39", a))
    for i in 38:
        var streak := fmod(i * 273.0 + (0 if reduced else p * 760), 1700) - 850
        draw_rect(Rect2(d * streak, i * 47 % 243 - 122, 80 + i * 61 % 320, 2 + i % 5), Color("c56642", 0.28 * a))
    for side in [-1,1]:
        draw_line(Vector2(-720,side * 128),Vector2(720,side * 128),light,5)
        draw_line(Vector2(-720,side * 136),Vector2(720,side * 136),light,1)
    draw_set_transform(Vector2.ZERO)
    if a > 0.02:
        var portrait := Portraits.portrait(u.id,"resolve") if u.team == 0 else null
        if portrait:
            var size := 4.0 if reduced else 3.8+p*0.45
            draw_set_transform(origin+Vector2(offset,0),0,Vector2.ONE*size)
            draw_texture(portrait,Vector2(-48,-56),Color(Color.WHITE,a))
        else:
            puppet.draw(self,u,origin + Vector2(offset,168),1.34,"idle",0.0,a)
        draw_set_transform(Vector2.ZERO)
    var title_x := 640 + d * 180
    caption(u.name + "   /   " + u.weapon, title_x, 316, 22, Color(CREAM, a))
    caption("暴  击", title_x, 416, 88, light)
    for i in 12:
        var axis := Vector2.RIGHT.rotated(TAU * i / 12)
        var center := Vector2(title_x,364) + axis * Vector2(208,105) * (1.0 if reduced else 0.96 + 0.14 * p)
        glint(center, 7 + 8 * sin(PI*p), Color(CREAM, a))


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
        var power := 1.32 if event.crit else 1.0
        var contact := pos - Vector2(22*d,0)
        var hot := Color(tint, fade)
        if not reduced:
            glint(contact, 48 * fade * power, hot)
        match "guard" if event.damage == 0 else beat.kind:
            "guard":
                for j in 2:
                    var axis := 0.0 if d > 0 else PI
                    draw_arc(contact-Vector2(54*d,0),66+j*12+k*18,axis-1.1,axis+1.1,10,hot,6-j*3)
            "axe", "sword":
                var heavy := beat.kind == "axe"
                var arc := PackedVector2Array()
                for j in 17:
                    var s := j / 16.0
                    arc.append(contact + Vector2(d * ((s - 0.5) * 102 - 240 * pow(s - 0.5, 2)), (s - 0.5) * (284 if heavy else 230)))
                draw_polyline(arc, Color("ff9540", fade * 0.68), (28 if heavy else 13) * power)
                draw_polyline(arc, hot, (11 if heavy else 5) * power)
                if heavy and not reduced:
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
            if event.crit and not reduced:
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
        text = ("暴击 " if event.crit else "") + "−%d" % event.damage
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
    var dead: bool = landed and event.damage >= hp_before(index, victim)
    var severe: bool = event.hit and event.damage > 0 and (event.crit or event.damage*3 >= victim.max_hp)
    var kick := beat.impulse(t) if landed else 0.0
    if severe and not event.crit and not reduced: kick *= 1.32
    var heavy := beat.kind == "axe"
    var hit_pos := Vector2(640 + d * 315, 404 if Puppet.mount_id(victim) >= 0 else 425)
    var shake := Vector2.ZERO
    if landed and not reduced:
        var age := elapsed - beat.contact
        var force := beat.shake * (1.0 - smoothstep(0, 0.26, age))
        shake = Vector2(d * cos(age*78), sin(age*92) * (1.0 if heavy else 0.45)) * force
    var blend := smoothstep(0.18, 0.79, zoom)
    if not demo:
        draw_rect(Rect2(0,0,1280,720),Color(INK,0.42 * sin(PI * zoom)))
    draw_texture_rect(backdrop, Rect2(shake, Vector2(1280,720)).grow(0 if reduced else 15 * blend), false, Color(Color.WHITE,blend))
    if event.crit and not reduced:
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
        var side := -1.0 if i == 0 else 1.0
        var actor := striker if i == attacker else victim
        var home := Vector2(640 + side * 315,565)
        var cell := field.to_global(Vector2(units[i].pos)*32 + Vector2(16,16))
        var closeup := smoothstep(0.23,0.85,zoom)
        var arc := sin(PI*closeup) if not reduced else 0.0
        var pos := (cell+Vector2(0,11*field.global_scale.x)).lerp(home,closeup) + shake
        pos.y -= (62+side*32)*arc
        var size := lerpf(map_scale*0.10 if reduced else field.global_scale.x*0.10,1.0,closeup)
        var opacity := smoothstep(0.29,0.36,zoom)
        var alive := hp_before(index,units[i]) > 0
        var defeated: bool = i != attacker and dead and actor.id == units[i].id
        # 地图图块跟随实际棋盘相机，仅在离开格子时切换到战斗骨架。
        if zoom < 0.32 and alive and not defeated:
            draw_set_transform(pos-Vector2(0,110*size),0,Vector2.ONE*size*10)
            art.draw_unit(self,units[i],Vector2.ZERO,"idle",elapsed)
            draw_set_transform(Vector2.ZERO)
        if opacity <= 0:
            continue
        var pose := "idle"
        var phase := fmod(elapsed*1.15,1.0)
        var stride := -1.0
        if (i == attacker and support) or (i != attacker and victim.id != units[i].id):
            var step := smoothstep(0.0,0.18,t)*(1.0-smoothstep(0.80,0.98,t))
            if alive:
                puppet.draw(self,units[i],pos+Vector2(side*160,-25)*step,size*(1.0-0.26*step),
                    "idle",phase,opacity)
            pos.x += side*550*(1.0-step)
        if i == attacker:
            var load := smoothstep(0.03,0.20,t) - smoothstep(0.22,0.36,t)
            var dash := smoothstep(0.23 if heavy else 0.15, IMPACT,t) - smoothstep(0.69,0.97,t)
            var distance := beat.distance
            if not ranged and Puppet.mount_id(striker) >= 0:
                distance *= 0.78
            pos.x += d * ((630-distance)*dash - (44 if heavy else 23)*load)
            if heavy and not reduced:
                pos.y -= 48 * (smoothstep(0.25,0.39,t) - smoothstep(0.39,IMPACT,t))
            if not reduced and event.crit and not ranged:
                pos.y -= (24 if heavy else 45)*sin(PI*smoothstep(0.20,IMPACT,t))
            if t > 0 and t < Puppet.RECOVER:
                pose = "critical" if event.crit else "attack"
                phase = t/Puppet.RECOVER
                if not ranged and t >= 0.15 and t < 0.40:
                    stride = inverse_lerp(0.15,0.40,t)
            if not ranged and t >= Puppet.RECOVER and t < 0.98:
                pose = "return"
                phase = inverse_lerp(0.70,0.98,t)
            if not ranged and not reduced and dash > 0.02 and dash < 0.98:
                for j in 5:
                    var dust := fmod(t*7+j*0.2,1.0)
                    var trail := Vector2(d*(-1 if t<0.5 else 1)*(48+100*dust),-dust*32)
                    draw_rect(Rect2(pos+trail,Vector2(17,7)),Color(GOLD,0.48*(1.0-dust)))
        elif event.hit:
            var guarding: bool = event.damage == 0 or event.has("guard_id") or event.has("covered")
            recoil = Vector2(d*kick*beat.recoil*(0.35 if guarding else 1.0),kick*(12 if heavy else -7))
            pos += recoil
            if dead:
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
            pos += Vector2(d*106,-32)*dodge
        var hp := hp_before(index,actor)
        var ready := 0.0
        if i != attacker:
            if landed: hp -= event.damage
            if hp > 0 and index+1 < records.size() and records[index+1].source == actor.id:
                ready = smoothstep(0.78,0.93,t)
        elif index > 0 and records[index-1].target == actor.id:
            ready = 1.0-smoothstep(0,0.18,t)
        puppet.draw(self,actor,pos,size,pose,phase,opacity,stride,hit_pos.y,reduced,
            hp,ready,1.0 if severe else 0.0)
        if i == attacker:
            missile = puppet.missile_origin
    if casting:
        spell(t,missile,hit_pos,landed,beat.kind == "dragon")
    if bow and t >= 0.28:
        var flight := inverse_lerp(0.28, IMPACT, t)
        if flight < 1.0 or (not event.hit and flight < 1.85):
            var tip := missile.lerp(hit_pos-Vector2(d*30,0),flight)
            tip.y -= 47*sin(PI*flight)
            arrow(tip, Vector2(d,-0.31*cos(PI*flight)),1.0,false)
        elif landed and event.damage > 0 and t < 0.82:
            var age := elapsed - beat.contact
            var vibration := 0.0 if reduced else sin(age * 96) * 0.19 * exp(-age * 9)
            var tip := hit_pos + shake + recoil - Vector2(26*d,0)
            arrow(tip, Vector2(d,0.31+vibration),1.0-smoothstep(0.67,0.82,t),true)
    effects(event,beat,t,hit_pos + shake,d)
    if elapsed < beat.cue and event.crit:
        critical_cue(beat,attacker,striker)
    gauges(index,t,smoothstep(0.45,1.0,zoom))
    if not exchange.is_empty() and speech_time>0:
        var frame := Rect2(238,540,804,102)
        draw_rect(frame,Color("0c1429f5"))
        draw_rect(frame,GOLD,false,2)
        var line: Array = exchange.front()
        draw_string(font,Vector2(266,576),line[0],HORIZONTAL_ALIGNMENT_LEFT,750,22,GOLD)
        draw_string(font,Vector2(266,616),line[1],HORIZONTAL_ALIGNMENT_LEFT,750,23,CREAM)


func spell(t: float, hand: Vector2, target: Vector2, hit: bool, fire: bool) -> void:
    if t < 0.09 or t >= 0.67:
        return
    var tint := Color("ffad4f") if fire else Color("7fe5ff")
    var origin := hand + Vector2(0,-15)
    var windup := smoothstep(0.09,0.27,t)
    var fade := 1.0 - smoothstep(0.31,0.45,t)
    if fade > 0:
        for i in 2:
            draw_arc(origin,windup*(44+i*15),t*8,TAU+t*8,6,Color(tint,fade),3)
        glint(origin,23*windup,Color(CREAM,fade))
    var flight := maxf(0.0,(t-0.28)/(IMPACT-0.28))
    if hit:
        flight = minf(flight,1.0)
    for i in 13:
        var progress := maxf(0.0,flight-i*0.024)
        var point := origin.lerp(target,progress)
        point.y -= sin(PI*progress)*60
        var power := windup * (1.0-i/13.0) * (1.0-smoothstep(IMPACT,0.62,t))
        draw_circle(point,26*power,Color(tint,0.54*power))
        draw_circle(point,14*power,Color(CREAM,power))
