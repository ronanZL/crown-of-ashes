extends SceneTree

const R = preload("res://battle/duel/reactions.gd")
const Trial = preload("res://core/contracts/trial.gd")
const Rhythm = R.Rhythm
const I := Rhythm.IMPACT
const CASES := [
    ["sword","light"],["lance","light"],["axe","heavy"],["bow","light"],
    ["fist","light"],["magic","light"],["staff","light"],["dragon","heavy"],
    ["axe","parry"],["magic","shield"],["sword","armor"],["bow","heavy"],
    ["bow","duck"],["lance","lean"],["magic","step"],["sword","shield"],
    ["axe","fall"],["dragon","retreat"],["fist","parry"],["staff","step"]
]

var failed := false
var board := Node2D.new()
var puppet := R.Puppet.new()
var page := 0
var time := I
var reduced := false


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, label: String) -> void:
    if not ok:
        failed = true
        push_error(label)


func fixture(index: int) -> Array:
    var weapon: String = CASES[index][0]
    var kind: String = CASES[index][1]
    var victim: Dictionary = Trial.roster()[0].duplicate(true)
    victim.merge({"kind":"sword","role":"","mount":"","mounted":kind=="retreat",
        "team":index%2,"max_hp":30,"armored":kind=="armor"},true)
    var hit := kind not in ["duck","lean","step"]
    var down := kind in ["fall","retreat"]
    var event := {"hit":hit,"crit":index==11,"crit_tier":3,"damage":30 if down else 4}
    if not hit or kind in ["shield","parry"]:
        event.damage = 0
    if index==15:
        event.damage = 3
        event.guard_id = 7
    return [event,victim,Rhythm.new(weapon,event,0),down]


func verify(index: int) -> void:
    var data := fixture(index)
    var event: Dictionary = data[0]
    var victim: Dictionary = data[1]
    var beat: Rhythm = data[2]
    var before := hash([event,victim,beat.recoil,beat.kind])
    var label: String = CASES[index][1]
    for frame in 101:
        var t := frame*0.01
        var state := R.sample(event,victim,beat,t,data[3],false)
        var small := R.sample(event,victim,beat,t,data[3],true)
        check(state.phase>=0 and state.phase<=1 and state.offset.is_finite(),label)
        check(small.offset.length()<=state.offset.length() and small.offset.y==0,label+" reduced")
        check(state==R.sample(event,victim,beat,t,data[3],false),label+" repeat")
        if frame==47:
            check(state.reaction==label,label+" classification")
            var pose := "hurt"
            if not event.hit: pose = "dodge"
            elif data[3]: pose = "defeat"
            elif label in ["parry","shield"]: pose = "block"
            check(state.pose==pose,label+" pose")
            if pose in ["dodge","block"]: check(is_equal_approx(state.phase,0.5),label+" peak")
        if t<I and event.hit and label not in ["shield","parry"]:
            check(state.pose=="idle" and state.offset==Vector2.ZERO,label+" early")
        if frame==100:
            if data[3]:
                check(state.phase==1 and state.pose=="defeat" and state.offset.x>0,label)
            else:
                check(state.pose=="idle" and state.offset==Vector2.ZERO,label+" reset")
    check(before==hash([event,victim,beat.recoil,beat.kind]),label+" mutation")


func verify_priority() -> void:
    var victim := {"kind":"lance","role":"将军","max_hp":30}
    var event := {"hit":true,"damage":9,"crit":false}
    var beat := Rhythm.new("sword",event,0)
    check(R.sample(event,victim,beat,I,false,false).reaction=="armor","role armor")
    event.damage = 10
    check(R.sample(event,victim,beat,I,false,false).reaction=="heavy","one third")
    for key: String in ["save_id","covered","guard_id"]:
        event[key] = 3
        check(R.sample(event,victim,beat,I,false,false).reaction=="shield",key)
        check(R.sample(event,victim,beat,I,true,false).reaction=="fall",key+" down")
        event.erase(key)
    event.hit = false
    victim.mounted = true
    check(R.sample(event,victim,beat,I,false,false).reaction=="step","mounted miss")


func gallery() -> void:
    for slot in 8:
        var index := page*8+slot
        if index>=CASES.size(): break
        var data := fixture(index)
        var event: Dictionary = data[0]
        var victim: Dictionary = data[1]
        var beat: Rhythm = data[2]
        var d := 1.0 if victim.team==1 else -1.0
        var foot := Vector2(160+320*(slot%4),299+345*floorf(slot/4.0))
        if page==2 and slot<2: foot.x -= d*50
        var point := foot-Vector2(22*d,0.83*(161 if victim.mounted else 140))
        var state := R.sample(event,victim,beat,time,data[3],reduced)
        var offset: Vector2 = state.offset*Vector2(d,1)
        var before := hash([event,victim])
        puppet.draw(board,victim,foot+offset,0.83,state.pose,state.phase,1,-1,point.y,
            reduced,30,0,1 if state.reaction=="heavy" else 0,foot.y)
        R.draw(board,event,victim,beat,time,point,d,data[3],reduced)
        check(before==hash([event,victim]),"draw mutation")


func run() -> void:
    root.add_child(board)
    board.draw.connect(gallery)
    verify_priority()
    for index in CASES.size():
        verify(index)
    for p in 3:
        page = p
        for t: float in [I,0.56,0.78,0.48]:
            time = t
            reduced = t==0.48
            board.queue_redraw()
            await process_frame
            if DisplayServer.get_name()=="headless": continue
            await RenderingServer.frame_post_draw
            var path := "user://impact-%d-%d.png"%[p,roundi(t*100)]
            check(root.get_texture().get_image().save_png(path)==OK,path)
    if not failed: print("M17_REACTIONS_OK ",OS.get_user_data_dir())
    quit(1 if failed else 0)
