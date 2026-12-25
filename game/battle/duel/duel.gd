extends Node2D

signal finished
signal settling
signal impact(kind: String, critical: bool)
signal contact_material(kind: String, armor: bool, blocked: bool)
signal interrupted

const LandingFX = preload("res://battle/duel/rig19/landing_fx.gd")
const Cutin = preload("res://battle/duel/cutin.gd")
const Reactions = preload("res://battle/duel/reactions.gd")
const Ford = preload("res://battle/duel/ford.gd")
const Locations = preload("res://battle/duel/locations.gd")
const Art = preload("res://assets/pixel_art.gd")
const Rhythm = preload("res://battle/duel/rhythm.gd")
const Puppet = preload("res://battle/duel/puppet.gd")
const Crossing = preload("res://battle/duel/crossing.gd")
const Prince = preload("res://battle/duel/prince.gd")
const Formation = preload("res://battle/duel/rig19/formation.gd")
var company: Dictionary[int,Formation] = {}
var studying := false
var lab_paused := false
var lab_marks := false
var lab_hidden := false
const FACEOFF := 0.45
var prince := Prince.new()
var players: Dictionary[int,Prince] = {}
var sample_height := Prince.EDGE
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
var location := "白 榆 河 渡 口"
var show_victory := true
var overlap := false
var victory := ""
var victory_start := 0.0
var victory_duration := 0.0

# 仅在最后一击确实击倒对手且胜者仍在场时延长演出。战役判定和事件保持只读。
func finish_pose() -> void:
    victory = ""
    victory_start = ending
    victory_duration = 0.0
    if records.is_empty() or not show_victory:
        return
    var last: Dictionary = records.back()
    var winner: Dictionary = actors[last.source]
    var loser: Dictionary = actors[last.target]
    var hp := hp_before(records.size(),winner)
    if winner.team!=0 or winner.id!=units[0].id or loser.id!=units[1].id or hp<=0:
        return
    if not last.hit or hp_before(records.size()-1,loser)<=0 or hp_before(records.size(),loser)>0:
        return
    if loser.get("former_ally",false):
        victory = "somber"
    elif hp*4<=winner.max_hp:
        victory = "tired"
    elif loser.get("rank","")=="boss":
        victory = "boss"
    else:
        victory = "critical" if last.crit else "cool"
    victory_duration = 0.36 if reduced else float({"cool":0.65,"critical":1.03,"boss":1.55,"tired":0.85,"somber":1.0}[victory])
    if not reduced and players.has(winner.id):
        victory_duration = maxf(1.16,victory_duration)
        if players[winner.id].modern() and victory not in ["tired","somber"]:
            victory_duration = maxf(1.16,victory_duration*Rhythm.Style.tempo(winner.id).w)
    ending += victory_duration

var field: Node2D
var original: Transform2D
var sidebar: CanvasItem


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


func play(board: Node2D, a: Dictionary, b: Dictionary, events: Array, fast: bool, showcase := false, participants: Array = [], allow_overlap := false) -> void:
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
    var height := sample_height if demo else Prince.EDGE
    players.clear()
    prince.select_actor(units[0],height)
    if prince.density!=0: players[units[0].id] = prince
    # 协攻、代承只为实际登场的我方角色准备独立图集。
    var seen := {units[0].id:true,units[1].id:true}
    for event: Dictionary in events:
        for id: int in [event.source,event.target]:
            if seen.has(id): continue
            seen[id] = true
            var actor: Dictionary = actors[id]
            if actor.team!=0: continue
            var extra := Prince.new()
            extra.select_actor(actor,height)
            if extra.density!=0: players[id] = extra
    company.clear()
    for id: int in seen:
        if players.has(id): continue
        var soldier := Formation.new()
        if soldier.equip(actors[id]): company[id] = soldier
    # 每场只在首击之前对峙一次，反击与追击沿用原时间轴。
    ending = (0.0 if demo else ENTER) + (0.12 if reduced else FACEOFF)
    var remaining := {}
    # 近战从斜对面起步，后续事件继承落脚点。远程保留射击距离。
    var feet := Vector2(325,955)
    if not events.is_empty():
        var first: Dictionary = actors[events[0].source]
        if first.kind in ["sword","lance","axe","fist"]:
            feet = Vector2(362,807) if first.team==0 else Vector2(473,918)
        if first.id==4 and first.team==0 and first.kind=="axe" and events[0].crit and players.has(4):
            feet.x = 390
    if not events.is_empty() and company.has(events[0].source) and company[events[0].source].riding:
        feet = Vector2(290,990)
    var previous := {}
    for event: Dictionary in events:
        var source: Dictionary = actors[event.source]
        var victim: Dictionary = actors[event.target]
        var display := event.duplicate()
        # 只把同一对交锋者的 A→B→A 识别为反击后再进攻。
        var n := beats.size()
        display.riposte = n>=2 and previous.source==event.target and previous.target==event.source \
            and records[n-2].source==event.source and records[n-2].target==event.target
        display.finishing = event.hit and event.damage>=hp_before(beats.size(),victim)
        if players.has(source.id) and players[source.id].modern():
            display.bank = true
            display.performer = source.id
            display.same_next = n+1<events.size() and events[n+1].source==event.source and events[n+1].target==event.target
        var beat := Rhythm.new(source.kind,display,ending,Puppet.Stance.new(source).tier(),
            previous,beats.size()+1<events.size(),feet,source.team,Puppet.mount_id(source)>=0)
        if source.kind=="axe" and beat.cut=="strike" and not beat.linked and event.crit and not event.hit:
            beat.cut = "critical"
        if beat.cut!="" and source.kind in ["lance","axe","fist"]:
            var reach := players[source.id].tip_at(beat.cut,0.6,ACTOR_SCALE)
            # 对准敌方胸前而非模型中心。长兵器在贴身反击后先收步。
            beat.planted.x = feet.y-maxf(104.0,reach.x+22)
            beat.distance = absf(beat.planted.x-feet.x)
        if company.has(source.id):
            if source.kind in ["axe","lance","sword"] and company.has(victim.id) and company[victim.id].riding:
                beat.margin = 68.0 if company[source.id].riding else 52.0
            beat.linked = n+1<events.size() and events[n+1].source==source.id and events[n+1].target==victim.id
            company[source.id].plan(beat,display,source.team,ACTOR_SCALE,reduced)
        if company.has(victim.id) and company[victim.id].riding:
            beat.recoil *= 0.48 if source.kind!="lance" else 0.78
        elif company.has(source.id) and company[source.id].riding and source.kind!="bow":
            beat.recoil *= 1.75
        feet = beat.planted
        feet[source.team] += beat.withdraw
        if beat.cut!="" and not reduced and players[source.id].prepare_steps():
            var next_crit: bool = beat.linked and events[n+1].hit and events[n+1].crit
            beat.plan(event.hit,display.finishing,next_crit)
            feet.x = beat.exit_x
        if not reduced and (company.has(victim.id) or (players.has(victim.id) and players[victim.id].prepare_responses())):
            var answers: bool = n+1<events.size() and events[n+1].source==victim.id and events[n+1].target==source.id
            var withdrawn := beat.end-beat.recovery
            beat.defend(answers,display.finishing,event.crit or event.damage*3>=victim.max_hp)
            beat.end = maxf(beat.end,beat.recovery+withdrawn)
            if event.hit and event.damage==0:
                var block := Reactions.sample(event,victim,beat,IMPACT,false,false)
                if company.has(victim.id):
                    var y := players[source.id].tip_at(beat.cut,0.6,ACTOR_SCALE).y if beat.cut!="" else -130.0
                    if company.has(source.id): y = company[source.id].reach(beat.formation_clip,ACTOR_SCALE).y
                    beat.guard_point = company[victim.id].intercept(beat,block.reaction,ACTOR_SCALE,y)
                else:
                    beat.guard_point = players[victim.id].defense_point(block.reaction,ACTOR_SCALE)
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
    finish_pose()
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
    overlap = allow_overlap and victory in ["cool","critical"] and not reduced and not fast
    if overlap:
        # 仅在所有命中已播放后释放结算。画面仍从旧快照读取血量。
        units = units.duplicate(true)
        actors = actors.duplicate(true)
        await settling
    else:
        await finished


func release_settlement() -> void:
    if overlap:
        overlap = false
        settling.emit()


func skip() -> void:
    if visible:
        boost = false
        exchange.clear()
        company.clear()
        interrupted.emit()
        field.transform = original
        if resume_board:
            field.set_process(true)
            resume_board = false
        if sidebar:
            sidebar.modulate.a = 1.0
        set_process(false)
        hide()
        release_settlement()
        finished.emit()


func lab_seek(delta_frames: int) -> void:
    if not demo or not visible: return
    lab_paused = true
    elapsed = clampf((roundf(elapsed*60)+delta_frames)/60,0,ending+EXIT-0.001)
    queue_redraw()


func lab_info() -> String:
    if beats.is_empty(): return ""
    var i := 0
    while i+1<beats.size() and elapsed>=beats[i].end: i+=1
    var b := beats[i]
    var stage := "对峙"
    if elapsed>=ending: stage="退场"
    elif elapsed>=victory_start: stage="胜姿"
    elif elapsed>=b.recovery: stage="撤步"
    elif elapsed>=b.release: stage="收招"
    elif elapsed>=b.contact: stage="命中停顿" if records[i].hit else "避开"
    elif elapsed>=b.cue: stage="出手"
    elif elapsed>=b.start: stage="蓄势"
    var clip := b.cut if b.formation_clip=="" else b.formation_clip
    var names := {"strike":"普攻","critical":"暴击","second":"暴击追击","follow":"追击","finish":"双暴击","riposte":"反击后暴击","draw":"回身追击","miss":"落空追击"}
    clip = names.get(clip,clip)
    return "%s · %s  第 %d 帧 / %d" % [clip,stage,roundi(elapsed*60),ceili((ending+EXIT)*60)]


func _process(delta: float) -> void:
    if demo and lab_paused: return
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
        if hit.hit and hit.crit and before<=beat.start+beat.entry and elapsed>beat.start+beat.entry:
            impact.emit("glint",false)
        if hit.hit and before<beat.contact and elapsed>=beat.contact:
            impact.emit(beat.kind,hit.crit)
            if not demo:
                contact_material.emit(beat.kind,actors[hit.target].get("armored",false),hit.damage==0)
    if overlap and elapsed >= victory_start + victory_duration*0.65:
        release_settlement()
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
    if beats[index].answering and elapsed>=beats[index].recovery:
        title = "接 招"
    if victory!="" and elapsed>=victory_start:
        title = "收 势"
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
        # 失血残影在收招前退至真实血量，防止零血时仍像满槽。
        var trail := lerpf(float(hp),shown,smoothstep(0.66,0.87,t))
        draw_rect(Rect2(x, 72, 496.0 * trail / u.max_hp, 13), Color(GOLD, alpha))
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


func arrow(tip: Vector2, axis: Vector2, fade: float, embedded: bool) -> void:
    var tail := tip - axis * 105
    var normal := axis.orthogonal()
    draw_line(tail,tip,Color(INK,fade),9)
    draw_line(tail,tip,Color("ffc676",fade),4)
    for side in [-1,1]:
        draw_line(tail + axis * 23,tail + normal * side * 8,Color(CREAM,fade),5)
        if not embedded:
            draw_line(tip - axis * 18 + normal * side * 8,tip,Color(CREAM,fade),6)


func effects(event: Dictionary, t: float, pos: Vector2) -> void:
    if t < IMPACT or t > 0.96:
        return
    var p := clampf((t - IMPACT) / 0.49, 0, 1)
    var tint := GOLD if event.crit else CREAM
    if event.hit and event.damage == 0: tint = Color("9de9ff")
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
    var heavy := beat.kind == "axe"
    var hit_pos := Vector2(beat.feet[1-attacker], FLOOR_Y-(161 if Puppet.mount_id(victim)>=0 else 140)*ACTOR_SCALE)
    if beat.cut!="" and beat.kind in ["lance","axe","fist"]:
        hit_pos.y = FLOOR_Y+players[striker.id].tip_at(beat.cut,0.6,ACTOR_SCALE).y
    if company.has(striker.id) and not ranged:
        hit_pos.y = FLOOR_Y+company[striker.id].reach(beat.formation_clip,ACTOR_SCALE).y
    elif ranged and company.has(victim.id) and company[victim.id].riding:
        hit_pos.y = FLOOR_Y-204
    if beat.responding and not event.hit:
        # 抬高落空射线，让箭和枪尖掠过闪避者的头肩。
        if bow: hit_pos.y = FLOOR_Y-215*ACTOR_SCALE
        elif beat.kind=="lance": hit_pos.y = FLOOR_Y-182*ACTOR_SCALE
    var blocking := beat.guard_point!=Vector2.ZERO
    var intercept := Vector2(beat.feet[1-attacker],FLOOR_Y)+beat.guard_point
    if blocking:
        hit_pos = intercept+Vector2(30*d if bow else 0.0,0)
    var shake := Vector2.ZERO
    var silhouette := prince.density==Prince.SILHOUETTE
    if landed and not reduced and not silhouette:
        var age := elapsed - beat.contact
        var force := beat.shake * (1.0 - smoothstep(0, 0.26, age))
        shake = Vector2(d * cos(age*78), sin(age*92) * (1.0 if heavy else 0.45)) * force
    var blend := smoothstep(0.45, 0.84, zoom)
    if not demo:
        draw_rect(Rect2(0,0,1280,720),Color(INK,0.42 * sin(PI * zoom)))
        map_pair(zoom)
    var pan := beat.tracking(elapsed) if not reduced else 0.0
    Crossing.landscape(self,backdrop,zoom,shake+Vector2(pan*0.22,0),reduced)
    shake.x += pan
    if beat.tier > 0 and not reduced and not silhouette:
        draw_rect(Rect2(0,114,1280,557),Color(INK,0.45 * smoothstep(0.05,0.34,t) * (1.0-smoothstep(IMPACT,0.65,t))))
        if t > 0.30 and t < 0.60:
            var pulse := smoothstep(0.30,IMPACT,t) * (1.0-smoothstep(IMPACT,0.60,t))
            for j in 32:
                var ray := Vector2.RIGHT.rotated(j*TAU/32)
                var near := hit_pos + shake + ray * (160 + j*31%80)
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
            if beat.kind=="sword" and beat.cut!="":
                advance = Rhythm.Style.step(actor.id,beat.thrust(),t)
            elif beat.kind=="sword" and players.has(actor.id) and beat.tier==0:
                advance = smoothstep(0.14,0.43,t)
            home.x = beat.foot_x(elapsed) if beat.stepping else lerpf(home.x,beat.planted[i],advance)
            if beat.formation_clip!="":
                var p := clampf(inverse_lerp(beat.cue,beat.contact,elapsed),0,1)
                home.x = lerpf(beat.feet[i],beat.planted[i],lerpf(p,smoothstep(0,1,p),0.46))
                home.x += beat.withdraw*beat.exit_progress(elapsed)
            if blocking and not ranged:
                # 进攻者止步于招架点，保留原骨架伸展量，收招再归位。
                home.x += (beat.guard_point.x+beat.margin*d)*smoothstep(0.04,0.40,t)*(1.0-smoothstep(0.61,0.98,t))
        # 战场和交战使用独立的站位，靠叠化交接，避免角色沿直线飘回地图。
        var pos := home+shake
        var size := ACTOR_SCALE
        var opacity := smoothstep(0.44,0.78,zoom)
        var alive := hp_before(index,units[i]) > 0
        if opacity <= 0:
            continue
        var reaction := ""
        var pose := "idle"
        var phase := fmod(elapsed*0.68,1.0)
        var stride := -1.0
        if (i == attacker and support) or (i != attacker and victim.id != units[i].id):
            # 协攻与代承在原站位换人，不让替补以待机姿势横穿画面。
            var step := smoothstep(0.0,0.13,t)*(1.0-smoothstep(0.79,0.98,t))
            if alive and step<1:
                if company.has(units[i].id):
                    company[units[i].id].paint(self,pos,size,opacity*(1-step),"idle",phase,beat,t,elapsed,false,"",0,reduced)
                elif players.has(units[i].id):
                    players[units[i].id].draw(self,pos,size,opacity*(1.0-step),"idle",phase,beat,t,"",0.0,reduced)
                else:
                    puppet.draw(self,units[i],pos,size,"idle",phase,opacity*(1.0-step))
            opacity *= step
        var ground := pos.y
        var travel := 0.0
        if i == attacker:
            travel = beat.distance
            var settle := 1.0 if beat.chained else 0.87
            if (elapsed>=beat.cue or (beat.cut!="" and beat.follow)) and t<settle:
                pose = "critical" if beat.tier>0 or beat.leap else "attack"
                var motion := t if t<IMPACT else remap(t,IMPACT,settle,IMPACT,Puppet.RECOVER)
                phase = motion/Puppet.RECOVER
                if advance>0 and advance<1:
                    stride = advance
            var stepping := beat.step_clip(elapsed)
            if stepping!="":
                pose = stepping
                phase = beat.step_phase(elapsed)
            if not beat.stepping and not ranged and not reduced and travel>80 and advance>0.72 and t<IMPACT:
                var dust := smoothstep(0.72,1.0,advance)
                for j in 4:
                    var trail := Vector2(-d*(26+j*14+32*dust),-dust*(9+4*j))
                    draw_rect(Rect2(pos+trail,Vector2(11,4)),Color(GOLD,0.42*(1.0-dust)))
        else:
            var state := Reactions.sample(event,victim,beat,t,knocked_down,reduced)
            reaction = state.reaction
            pose = state.pose
            if pose!="idle":
                phase = state.phase
            if beat.responding:
                if beat.answering and elapsed>=beat.recovery:
                    pose = "ready"
                    phase = clampf(inverse_lerp(beat.recovery,beat.end,elapsed),0,1)
                elif pose!="idle":
                    pose = reaction
            recoil = state.offset*Vector2(d,1)
            pos += recoil
        var hp := hp_before(index,actor)
        var ready := 0.0
        if i != attacker:
            if landed: hp -= event.damage
            if hp > 0 and index+1 < records.size() and records[index+1].source == actor.id:
                ready = smoothstep(0.78,0.93,t)
        elif beat.counter:
            ready = 1.0-smoothstep(0,0.18,t)
        var link := 0.0
        if i==attacker and beat.kind in Puppet.Keys.BRIDGE:
            if beat.follow:
                link = 1.0-smoothstep(0.0,0.26,t)
            if beat.chained and beats[index+1].follow:
                link += smoothstep(0.61,0.96,t)
        var closing := victory if i==attacker and elapsed>=victory_start else ""
        var progress := 0.0
        if closing!="":
            progress = 1.0 if reduced else clampf((elapsed-victory_start)/victory_duration,0,1)
        if lab_marks:
            draw_line(pos-Vector2(27,0),pos+Vector2(27,0),Color.CYAN,3)
        if company.has(actor.id):
            company[actor.id].paint(self,pos,size,opacity,pose,phase,beat,t,elapsed,i==attacker,closing,progress,reduced)
            if company[actor.id].riding and i==attacker and not reduced and not ranged:
                LandingFX.draw(self,home+shake+Vector2(68*d,0),d,elapsed-beat.release,beat.tier>0,false)
        elif players.has(actor.id):
            players[actor.id].draw(self,pos,size,opacity,pose,phase,beat,t,closing,progress,reduced)
        else:
            puppet.draw(self,actor,pos,size,pose,phase,opacity,stride,hit_pos.y,reduced,
                hp,ready,1.0 if severe else 0.0,ground,travel,beat.follow and i==attacker,
                absf(beat.planted.y-beat.planted.x),0.0,link,reaction,beat.chain_mode if i==attacker else "",closing,progress)
        if i == attacker:
            if beat.stepping and not silhouette and opacity>0.98:
                var land := Vector2(beat.foot_x(beat.landing)+(32 if beat.leap else 0),FLOOR_Y)
                LandingFX.draw(self,land+shake,d,elapsed-beat.landing,beat.leap,reduced)
                if beat.exit_clip!="" and not beat.chained:
                    LandingFX.draw(self,Vector2(beat.exit_x,FLOOR_Y)+shake,-d,elapsed-beat.end+0.04,false,reduced)
            missile = players[actor.id].outlet if players.has(actor.id) else puppet.missile_origin
            if company.has(actor.id): missile = company[actor.id].outlet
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
    if not silhouette:
        var spark := intercept if blocking else hit_pos-Vector2(beat.margin*d,0)
        Reactions.draw(self,event,victim,beat,t,spark+shake,d,knocked_down,reduced)
    if lab_marks:
        var mark := (intercept if blocking else hit_pos-Vector2(beat.margin*d,0))+shake
        draw_arc(mark,13,0,TAU,24,Color.YELLOW,2)
        draw_circle(mark,3,Color.WHITE)
    if lab_hidden:
        if elapsed >= beat.start+beat.entry and elapsed < beat.cue and beat.tier>0 and not silhouette:
            Cutin.draw(self,beat,attacker,striker)
        return
    effects(event,t,hit_pos+shake)
    feedback(event,beat,t,hit_pos+Vector2(pan,0),d,knocked_down)
    if not studying: gauges(index,t,smoothstep(0.45,1.0,zoom))
    if elapsed >= beat.start+beat.entry and elapsed < beat.cue and beat.tier > 0 and not silhouette:
        Cutin.draw(self,beat,attacker,striker)
    if victory=="boss" and elapsed>=victory_start:
        var quotes := ["守住了。我们继续走。","都还站得稳吗？","走吧，大家在等我们。","这下，村里能睡个安稳觉了。","听，风声又回来了。"]
        var line: String = quotes[striker.id-1] if striker.id in range(1,6) else "前路已经打开了。"
        draw_rect(Rect2(333,505,614,54),Color("101729ef"))
        caption(line,640,541,24,CREAM)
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
