extends RefCounted

const Puppet = preload("res://battle/duel/puppet.gd")
const Rhythm = preload("res://battle/duel/rhythm.gd")
const DATA := {128:preload("res://assets/prince/frames128.gd"),
    160:preload("res://assets/prince/frames160.gd"),192:preload("res://assets/prince/frames192.gd")}
# 常用档随场景初始化。切换试演分辨率时释放它，避免常驻两档纹理。
var standard: Texture2D
var density := 0
var pages: Array[Texture2D] = []


static func eligible(actor: Dictionary) -> bool:
    return actor.id==1 and actor.team==0 and actor.kind=="sword" and Puppet.mount_id(actor)<0


func prepare(height: int) -> void:
    if density==height: return
    pages.clear()
    density = height
    if height in DATA:
        if height==160:
            if standard==null:
                standard = load("res://assets/prince/prince160.png")
            pages.append(standard)
        else:
            standard = null
            pages.append(load("res://assets/prince/prince%d.png"%height))
        var second := "res://assets/prince/prince%db.png"%height
        if ResourceLoader.exists(second):
            pages.append(load(second))


func draw(canvas: Node2D, foot: Vector2, size: float, opacity: float, pose: String,
        phase: float, beat: Rhythm, t: float, victory: String, progress: float) -> void:
    var clip := pose
    if victory!="":
        clip = "flash" if victory=="critical" else victory
        phase = progress
    elif pose in ["attack","critical"]:
        clip = "critical" if beat.tier>0 else "strike"
        if beat.follow: clip = "second" if beat.tier>0 else "follow"
        var settle := 1.0 if beat.chained else 0.87
        phase = remap(t,0,Rhythm.IMPACT,0,0.6) if t<Rhythm.IMPACT else remap(t,Rhythm.IMPACT,settle,0.6,1)
    elif pose=="defeat":
        opacity *= 1.0-smoothstep(0.73,1.0,phase)
    var span: Array = DATA[density].CLIPS[clip]
    var index := int(span[0])+roundi(clampf(phase,0,1)*(int(span[1])-1))
    var cell: Array = DATA[density].FRAMES[index]
    var factor := size*268.0/density
    var origin := (foot+Vector2(cell[4],cell[5])*factor).round()
    var dims := Vector2(cell[2],cell[3])
    canvas.draw_set_transform(foot,0,Vector2(1,0.13))
    canvas.draw_circle(Vector2.ZERO,62*size,Color(0.04,0.03,0.09,opacity*0.39))
    canvas.draw_set_transform(Vector2.ZERO)
    canvas.draw_texture_rect_region(pages[cell[6]],Rect2(origin,(dims*factor).round()),
        Rect2(Vector2(cell[0],cell[1]),dims),Color(1,1,1,opacity))
