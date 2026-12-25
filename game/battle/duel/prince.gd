extends RefCounted

const Puppet = preload("res://battle/duel/puppet.gd")
const Rhythm = preload("res://battle/duel/rhythm.gd")
const EDGE := -1
const SILHOUETTE := -2
const Edge = preload("res://assets/prince/edge_frames160.gd")
const DATA := {EDGE:Edge,SILHOUETTE:Edge,128:preload("res://assets/prince/frames128.gd"),
    160:preload("res://assets/prince/frames160.gd"),192:preload("res://assets/prince/frames192.gd")}
const Atlas = preload("res://battle/duel/rig19/atlas.gd")
var data: GDScript
const LOADOUT := {2:"sword",11:"sword",3:"lance",4:"axe",5:"bow",14:"fist",7:"magic",10:"staff",26:"dragon"}
const STEPS := ["approach","retreat","stumble","back_strike","back_critical","back_miss"]
const RESPONSES := ["light","heavy","armor","fall","duck","lean","step","shield","parry","ready"]
var response_bank: GDScript
var response_pages: Array[Texture2D] = []
var response_id := 0
var step_bank: GDScript
var step_pages: Array[Texture2D] = []
var step_id := 0
var hero := 1
var outlet := Vector2.ZERO
var standard: Texture2D
var tail: Texture2D
var density := 0
var pages: Array[Texture2D] = []


static func eligible(actor: Dictionary) -> bool:
    return actor.id==1 and foot_sword(actor)


static func foot_sword(actor: Dictionary) -> bool:
    return actor.team==0 and actor.kind=="sword" and Puppet.mount_id(actor)<0


static func standard_actor(actor: Dictionary) -> bool:
    return actor.team==0 and LOADOUT.has(actor.id) and LOADOUT[actor.id]==actor.kind and Puppet.mount_id(actor)<0


# 试演档位仅适用于艾德里安。每次换人先释放旧页，再决定是否启用单手剑节奏。
func select_actor(actor: Dictionary, height: int) -> void:
    if response_id!=actor.id or not (eligible(actor) or standard_actor(actor)) or (actor.id==1 and height!=EDGE):
        response_pages.clear()
        response_id = 0
        response_bank = null
    if step_id!=actor.id or Puppet.mount_id(actor)>=0 or actor.team!=0:
        step_id = 0
        step_bank = null
        step_pages.clear()
    if eligible(actor):
        prepare(height)
        return
    var id: int = actor.id if standard_actor(actor) else 0
    if hero==id and density==EDGE: return
    pages.clear()
    standard = null
    tail = null
    data = null
    density = 0
    hero = id
    if id!=0:
        data = Atlas.load_edge(id,Edge.CLIPS.keys(),pages)
        if data!=null: density = EDGE


# 只有实际成为防守方时才加载。单页缺失或元数据不全则沿用基础动作。
func prepare_responses() -> bool:
    if density!=EDGE or hero==0: return false
    if response_id!=hero:
        response_pages.clear()
        response_id = hero
        response_bank = Atlas.load_bank("res://assets/rig19/responses%d/" % hero,RESPONSES,response_pages)
    return response_bank!=null


# 格挡中点取前手附近的武器线，双手长柄留出握距。
func defense_point(clip: String, size: float) -> Vector2:
    var span: Array = response_bank.CLIPS[clip]
    var row: Array = response_bank.TRACE[int(span[0])+int(span[1]/2)]
    var grip := Vector2(row[0],row[1])
    var tip := Vector2(row[2],row[3])
    var point := grip.lerp(tip,0.28 if hero in [3,4] else 0.12)
    return Vector2(clampf(point.x,26,77),clampf(point.y,-153,-99))*size*268.0/178.0


func prepare_steps() -> bool:
    if not modern() or hero not in [1,2,11,3,4,14]: return false
    if hero!=step_id:
        step_bank = Atlas.load_edge(hero,STEPS,step_pages,true)
        step_id = hero
    return step_bank!=null


func modern() -> bool:
    return density in [EDGE,SILHOUETTE]


func prepare(height: int) -> void:
    if hero==1 and density==height: return
    hero = 1
    data = DATA.get(height)
    pages.clear()
    density = height
    if height in DATA:
        if modern():
            if standard==null:
                standard = load("res://assets/prince/edge160.png")
                tail = load("res://assets/prince/edge160b.png")
            pages.assign([standard,tail])
            return
        standard = null
        tail = null
        pages.append(load("res://assets/prince/prince%d.png"%height))
        var second := "res://assets/prince/prince%db.png"%height
        if ResourceLoader.exists(second):
            pages.append(load(second))


# 命中和发射位置与烘焙帧共用同一投影，y 轴已在生成时翻转。
func tip_at(clip: String, phase: float, size: float) -> Vector2:
    var span: Array = data.CLIPS[clip]
    var row: Array = data.TRACE[int(span[0])+roundi(phase*(int(span[1])-1))]
    return Vector2(row[2],row[3])*(size*268.0/178.0)


func draw(canvas: Node2D, foot: Vector2, size: float, opacity: float, pose: String,
        phase: float, beat: Rhythm, t: float, victory: String, progress: float, reduced := false) -> void:
    var clip := pose
    if victory!="":
        clip = "flash" if victory=="critical" else victory
        phase = progress
    elif modern() and pose in ["attack","critical"]:
        clip = beat.cut
        var end := 0.78 if beat.linked else 1.0
        var settle := 1.0 if beat.chained else 0.87
        phase = remap(t,0,Rhythm.IMPACT,0,0.6) if t<Rhythm.IMPACT else remap(t,Rhythm.IMPACT,settle,0.6,end)
        # 烘焙箭在 60% 帧离弦，随后改由战场绘制飞行及扎入。
        if beat.kind=="bow":
            if t<Rhythm.BOW_LOOSE:
                phase = remap(t,0,Rhythm.BOW_LOOSE,0,0.6)
            elif t<Rhythm.IMPACT:
                phase = remap(t,Rhythm.BOW_LOOSE,Rhythm.IMPACT,0.625,0.68)
            else:
                phase = remap(t,Rhythm.IMPACT,settle,0.68,end)
    elif pose in ["attack","critical"]:
        clip = "critical" if beat.tier>0 else "strike"
        if beat.follow: clip = "second" if beat.tier>0 else "follow"
        var settle := 1.0 if beat.chained else 0.87
        phase = remap(t,0,Rhythm.IMPACT,0,0.6) if t<Rhythm.IMPACT else remap(t,Rhythm.IMPACT,settle,0.6,1)
    elif pose in ["defeat","fall"]:
        opacity *= 1.0-smoothstep(0.73,1.0,phase)
    var walking := clip in STEPS
    var defending := clip in RESPONSES
    var bank := response_bank if defending else (step_bank if walking else data)
    var textures := response_pages if defending else (step_pages if walking else pages)
    var span: Array = bank.CLIPS[clip]
    var index := int(span[0])+roundi(clampf(phase,0,1)*(int(span[1])-1))
    var cell: Array = bank.FRAMES[index]
    var factor := size*268.0/(160 if modern() else density)
    var origin := (foot+Vector2(cell[4],cell[5])*factor).round()
    var dims := Vector2(cell[2],cell[3])
    canvas.draw_set_transform(foot,0,Vector2(1,0.13))
    var air := 0.0
    if beat.leap and victory=="" and pose=="critical":
        air = smoothstep(0.19,0.39,phase)*(1.0-smoothstep(0.39,0.66,phase))
    canvas.draw_circle(Vector2.ZERO,62*size*(1.0-0.32*air),Color(0.04,0.03,0.09,opacity*(0.39-0.20*air)))
    canvas.draw_set_transform(Vector2.ZERO)
    var ink := Color.BLACK if density==SILHOUETTE else Color.WHITE
    ink.a = opacity
    if density==EDGE and victory=="" and pose in ["attack","critical"]:
        var emit_phase := phase
        if beat.kind=="bow":
            emit_phase = minf(phase,0.6)
        outlet = foot+tip_at(clip,emit_phase,size)
        if not reduced and beat.kind in ["sword","axe","lance","fist"]:
            trail(canvas,foot,size*268.0/178.0,beat,phase,index,span[0],opacity)
    canvas.draw_texture_rect_region(textures[cell[6]],Rect2(origin,(dims*factor).round()),
        Rect2(Vector2(cell[0],cell[1]),dims),ink)


# 使用同帧握柄与剑尖的投影，剑光跟随刃线。闪避也有挥剑轨迹，命中反馈由交锋层决定。
func trail(c: Node2D, foot: Vector2, scale_px: float, beat: Rhythm, p: float,
        frame: int, first: int, alpha: float) -> void:
    var row: Array = data.TRACE[frame]
    var guard := foot+Vector2(row[0],row[1])*scale_px
    var tip := foot+Vector2(row[2],row[3])*scale_px
    if beat.thrust() or beat.kind=="lance":
        if p>=0.24 and p<0.48:
            var u := (p-0.24)/0.24
            var light := guard.lerp(tip,u)
            var tint := Color("ffe197",sin(u*PI)*alpha)
            c.draw_line(guard,tip,tint,3)
            c.draw_circle(light,10,tint*Color(1,1,1,0.35))
            c.draw_line(light-Vector2(0,15),light+Vector2(0,15),tint,3)
            c.draw_circle(light,4,tint)
        elif p>=0.5 and p<0.73:
            var fade := alpha*(1.0-smoothstep(0.6,0.73,p))
            var axis := (tip-guard).normalized()
            c.draw_line(guard,tip+axis*7,Color("ffb333",0.42*fade),11)
            c.draw_line(guard,tip,Color("fffde1",fade),4)
        return
    if p<0.44 or p>0.81: return
    var prev := tip
    for step in range(1,6):
        var old: Array = data.TRACE[maxi(first,frame-step)]
        var point := foot+Vector2(old[2],old[3])*scale_px
        var fade := alpha*(1.0-smoothstep(0.62,0.81,p))*(6-step)/6.0
        var hue := Color("ffd37c") if beat.tier>0 else Color("9de9ff")
        c.draw_line(prev,point,Color(hue,fade*0.45),18-step*2)
        c.draw_line(prev,point,Color("fffaf0",fade),4)
        prev = point
