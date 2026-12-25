extends SceneTree

const Puppet = preload("res://battle/duel/puppet.gd")
const KINDS := ["","sword","sword","lance","axe","bow"]
const ROLES := ["","王族","剑士","枪兵","战士","猎人"]
const ROWS := [
    [1,true,false,""],[2,false,true,""],[1,true,true,"double"],
    [4,true,false,""],[4,false,true,"miss"],[4,true,true,"double"],
    [3,true,false,""],[5,false,false,""],[5,true,true,"double"],
    [2,true,false,"riposte"],[3,false,true,"miss"],[5,false,true,"miss"]
]

class Probe extends Puppet:
    var grip := Vector2.ZERO
    var pitch := 0.0
    var waist := Vector2.ZERO
    var feet: Array[Vector2] = []

    func weapon(kind: String, hand: Vector2, rotation: float) -> void:
        grip = hand
        pitch = rotation
        super.weapon(kind,hand,rotation)

    func piece(column: int, at: Vector2, rotation := 0.0, pivot := GRIP, length := 1.0, far := false) -> void:
        if column==1: waist = at
        if column==6: feet.append(at)
        super.piece(column,at,rotation,pivot,length,far)

var stage := Node2D.new()
var failed := false
var samples := 0
var page := 0


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, label: String) -> void:
    if not ok:
        failed = true
        push_error(label)


func pose(row: Array, t: float, pos := Vector2(-600,-600), team := 0, variant := "", link := 0.0) -> Probe:
    var id: int = row[0]
    var kind: String = KINDS[id]
    var ride := variant=="ride"
    var role: String = "重甲兵" if variant=="armor" else ROLES[id]
    var unit := {"id":id,"team":team,"kind":kind,"sprite":"hero_%02d"%id,"role":role,"mounted":ride}
    var before := hash(unit)
    var actor := Probe.new()
    var scale := 0.41 if pos.x>0 else 0.83
    var gap: float = Puppet.Rhythm.PROFILES[kind][5]*(0.78 if ride else 1.0)*scale/0.83
    var target := pos.y-140*scale
    actor.draw(stage,unit,pos,scale,"critical" if row[1] else "attack",t/Puppet.RECOVER,
        1,-1,target,variant=="reduced",30,0,0,pos.y,0,row[2],gap,0,link,"",row[3])
    check(hash(unit)==before,"unit mutation")
    if t==Puppet.I and kind!="bow":
        var reach: float = {"sword":62,"axe":48,"lance":79}[kind]
        var blade := actor.pitch+(0.25 if kind=="axe" else 0.0)
        var tip := actor.base*(actor.grip.round()+Vector2(reach,0).rotated(blade))
        var goal := Vector2(pos.x+(gap-6)*(1 if team==0 else -1),target)
        check(tip.distance_to(goal)<2.0,str(row,variant," contact ",tip-goal))
    if kind=="axe":
        var edge := actor.grip.round()+Vector2(58,22).rotated(actor.pitch)
        check((actor.base*edge).y<=pos.y,str(row," floor ",t))
    samples += 1
    return actor


func verify() -> void:
    for row: Array in ROWS:
        for team in 2:
            for variant: String in ["","ride","armor","reduced"]:
                pose(row,Puppet.I,Vector2(-600,-600),team,variant)
        if row[2]:
            var a := pose([row[0],false,false,""],Puppet.RECOVER,Vector2(-600,-600),0,"",1)
            var b := pose(row,0,Vector2(-600,-600),0,"",1)
            check(a.grip.is_equal_approx(b.grip) and a.waist.is_equal_approx(b.waist)
                and is_equal_approx(a.pitch,b.pitch),"bridge "+str(row))
        if row[0]==5:
            check(pose(row,0.295).missile_origin.is_equal_approx(
                pose(row,Puppet.Rhythm.BOW_LOOSE).missile_origin),"bow aim")
    for variant: String in ["","ride","armor","reduced"]:
        for i in range(28,48):
            var actor := pose(ROWS[3],i/100.0,Vector2(-600,-600),0,variant)
            var height := -600-actor.base.origin.y
            check(actor.base.origin.x==-600 and (height>0)==(variant=="" and i>30 and i<46),"jump "+str(i,variant))
            if variant!="ride" and height==0: check(actor.feet[1].y==-8,"plant")
    for i in range(71):
        for row in [ROWS[3],ROWS[4],ROWS[5]]:
            pose(row,i/100.0)
    for id in [1,2]:
        var held := pose([id,true,false,""],0.27)
        var paused := pose([id,true,false,""],0.33)
        check(held.grip.distance_to(paused.grip)<0.1 and held.pitch<-1.2,"guard")
    for id in range(1,6):
        for mode: String in ["miss","double","riposte"]:
            var follow := mode!="riposte"
            var normal := pose([id,true,follow,""],0.21)
            var special := pose([id,true,follow,mode],0.21)
            check(normal.waist.distance_to(special.waist)>3,"variant "+str(id,mode))
    check(pose(ROWS[1],0.56).pitch>0.35 and pose(ROWS[2],0.56).pitch>0.45,"sword arcs")
    check(pose(ROWS[3],0.38).base.origin.y<-695,"apex")
    for row in [[3,false,false,""],ROWS[6],ROWS[10],[3,true,true,"double"],ROWS[0]]:
        for i in range(41,59):
            var actor := pose(row,i/100.0)
            check(absf(actor.pitch)<0.01 and absf(actor.grip.y+140.0/3)<0.1,"axial "+str(row,i))
    for row in [ROWS[2],ROWS[3],ROWS[4],ROWS[5]]:
        check(pose(row,0.38).pitch < pose(row,0.47).pitch and pose(row,0.47).pitch < pose(row,0.56).pitch,"down "+str(row))


func render() -> void:
    stage.draw_rect(Rect2(0,0,1280,720),Color("45435a"))
    for r in 3:
        var row: Array = ROWS[page*3+r]
        for c in 6:
            var pos := Vector2(77+c*211,219+r*235)
            var t: float = [0.13,0.295,0.38,0.42,0.47,0.56][c]
            if row[0]==5: t = [0.08,0.19,0.295,0.365,0.405,0.56][c]
            stage.draw_line(pos-Vector2(76,0),pos+Vector2(124,0),Color("9592aa"))
            pose(row,t,pos,0,"",1-smoothstep(0,0.26,t) if row[2] else 0.0)
    if samples==18: verify()


func run() -> void:
    root.add_child(stage)
    stage.draw.connect(render)
    for n in 4:
        page = n
        stage.queue_redraw()
        await process_frame
        await process_frame
        if DisplayServer.get_name()!="headless":
            await RenderingServer.frame_post_draw
            check(root.get_texture().get_image().save_png("user://stance%d.png"%page)==OK,"capture")
    check(samples>=510,"samples "+str(samples))
    if not failed: print("M18_STANCE_OK samples=",samples," user=",OS.get_user_data_dir())
    quit(int(failed))
