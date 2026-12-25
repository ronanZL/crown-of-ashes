extends SceneTree

const Puppet = preload("res://battle/duel/puppet.gd")
const KINDS := ["sword","sword","lance","axe","bow","fist","magic","staff","dragon","sword"]
const ROLES := ["王族","剑士","枪兵","战士","猎人","格斗士","暗术师","修士","龙裔","重甲兵"]
const MODES := Puppet.Turn.ENDINGS

class Probe extends Puppet:
    var hands: Array[Vector2] = []
    var pivot_at := Vector2.ZERO
    var pitch := 0.0

    func weapon(kind: String, hand: Vector2, rotation: float) -> void:
        pivot_at = hand
        pitch = rotation
        super.weapon(kind,hand,rotation)

    func piece(column: int, at: Vector2, rotation := 0.0, pivot := GRIP, length := 1.0, far := false) -> void:
        if column==7: hands.append(at)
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


func pose(i: int, pos: Vector2, action: String, t: float, mode := "", team := 0,
        mounted := false, reduced := false) -> Probe:
    var kind: String = KINDS[i]
    var sprite: String = Puppet.Atlas.FIRST[i] if i<5 else ""
    var unit := {"team":team,"id":i+1,"kind":kind,"sprite":sprite,"role":ROLES[i],
        "max_hp":40,"mounted":mounted}
    var before := hash(unit)
    var actor := Probe.new()
    actor.draw(stage,unit,pos,0.60,action,t if mode=="" else 0.0,1,-1,pos.y-110,reduced,
        8 if mode=="tired" else 30,0,0,pos.y,324,false,0,0,0,"","",mode,t)
    check(hash(unit)==before and actor.missile_origin.is_finite(),"state")
    if (action=="critical" and kind=="sword" and t==0.5) or (action in ["critical","attack"] and kind=="axe"):
        for hand in actor.hands.slice(0,2):
            check(absf((hand-actor.pivot_at).rotated(-actor.pitch).y)<0.01,"paired grip")
    else:
        check(actor.hands.any(func(v: Vector2) -> bool: return v.is_equal_approx(actor.pivot_at)),"grip "+kind)
    if kind=="lance" or (kind=="axe" and action not in ["attack","critical"]):
        var support := actor.pivot_at+Vector2(11 if kind=="axe" else 14,0).rotated(actor.pitch)
        check(actor.hands.has(support),"support "+kind)
    if kind=="bow" and action not in ["attack","critical"]:
        var string := actor.pivot_at+Vector2(-15-18*actor.quarter.pull,0).rotated(actor.pitch)
        check(actor.hands[-1].distance_to(string+actor.quarter.release)<0.01,"string")
    if action=="idle" and kind in ["sword","lance","bow","axe"]:
        var ends: Array = {
            "sword":[Vector2(62,0)],"lance":[Vector2(79,0),Vector2(-36,0)],
            "axe":[Vector2(58,22),Vector2(-24,0)],"bow":[Vector2(-15,39)]
        }[kind]
        for tip: Vector2 in ends:
            check((actor.pivot_at.round()+tip.rotated(actor.pitch)).y<=0,"floor "+str(i,mode,t))
    samples += 1
    return actor


func verify() -> void:
    var off := Vector2(-700,-700)
    for i in KINDS.size():
        for mode: String in MODES:
            for team in 2:
                for j in 13:
                    var a := pose(i,off,"idle",j/12.0,mode,team,j%2==1)
                    check(a.quarter.cel==0,"quarter")
                var b := pose(i,off,"idle",0,mode,team,false,true)
                var c := pose(i,off,"idle",1,mode,team)
                check(b.pivot_at==c.pivot_at and b.pitch==c.pitch,"reduced")
        for action: String in ["dash","return","attack","critical"]:
            for t: float in [0.0,0.5,1.0]:
                var actor := pose(i,off,action,t)
                check(actor.quarter.cel==(-1 if t==0.5 else 0),"turn "+action)
    check(pose(0,off,"idle",1,"cool").pitch==0,"horizontal")
    check(pose(1,off,"idle",1,"cool").pivot_at.x<0,"withdraw")
    check(pose(2,off,"idle",0.4,"cool").pitch<-1.5,"spin")
    check(pose(3,off,"idle",1,"cool").quarter.carry,"shoulder")
    check(pose(4,off,"idle",0.43,"cool").quarter.pull>0.4,"pluck")


func render() -> void:
    stage.draw_rect(Rect2(0,0,1280,720),Color("45435a"))
    for r in 3:
        for i in 5:
            var pos := Vector2((152 if page==2 else 96)+i*251,227+r*238)
            stage.draw_line(pos-Vector2(95,0),pos+Vector2(130,0),Color("9592aa"))
            match page:
                0: pose(i,pos,"idle" if r==0 else "dash",[0.0,0.058,0.34][r])
                1: pose(i,pos,"idle",[0.36,0.62,1.0][r],"cool")
                2: pose(i,pos,"idle",1.0,["critical","tired","somber"][r],1)
                3: pose(i+5,pos,"idle",1.0,"boss" if r==1 else "",1 if r==1 else 0,r==2)
    if samples==15: verify()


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
            check(root.get_texture().get_image().save_png("user://turn%d.png"%page)==OK,"capture")
    check(samples>=1685,"samples "+str(samples))
    if not failed: print("M18B_TURN_OK samples=",samples," user=",OS.get_user_data_dir())
    quit(int(failed))
