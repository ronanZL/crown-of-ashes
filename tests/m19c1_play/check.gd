extends SceneTree

const Arena = preload("res://arena/selector.gd")
const Duel = preload("res://battle/duel/duel.gd")
const MELEE := {4:"axe", 3:"lance", 1:"sword", 2:"sword", 11:"sword", 14:"fist"}
const POSES := ["cool","critical","boss","tired","somber"]

# 观察实际传给图集的胜姿，继续执行原绘制路径。
class Observer extends "res://battle/duel/prince.gd":
    var closing := ""
    var fraction := -1.0
    var minimal := false
    var action := ""

    func draw(canvas: Node2D, foot: Vector2, size: float, opacity: float, pose: String,
            phase: float, beat: Rhythm, t: float, victory: String, progress: float, reduced := false) -> void:
        closing = victory
        fraction = progress
        minimal = reduced
        action = pose
        super.draw(canvas,foot,size,opacity,pose,phase,beat,t,victory,progress,reduced)

var duel := Duel.new()
var observer := Observer.new()
var board := Node2D.new()
var arena := Arena.new()
var signals_seen: Array = []
var failures := 0
var runs := 0
var label := ""


func _initialize() -> void:
    call_deferred("run")


func expect(ok: bool, detail: String) -> void:
    if not ok:
        failures += 1
        push_error(label+" "+detail)


func run() -> void:
    duel.prince = observer
    root.add_child(board)
    root.add_child(duel)
    board.position = Vector2(37,19)
    board.set_process(true)
    duel.impact.connect(func(kind: String, critical: bool) -> void: signals_seen.append([kind,critical]))
    duel.finished.connect(func() -> void: signals_seen.append("finished"))
    arena.select("arena_mount")
    for id: int in MELEE:
        arena.actor = Arena.HEROES.find(id)+1
        arena.weapon = Arena.KINDS.find(MELEE[id])
        for reduced: bool in [false,true]:
            duel.reduced = reduced
            for scene: String in ["normal","critical","dodge","pair","counter","follow","defeat"]:
                var variants := 1
                if scene=="follow": variants = Arena.FOLLOW_TITLES.size()
                if scene=="defeat": variants = POSES.size()
                for i in variants:
                    arena.select("arena_"+scene)
                    await exercise(id,scene,i)
            arena.select("arena_pair")
            await exercise(id,"pair",0,true)
            if id==4:
                arena.select("arena_critical")
                await exercise(id,"axe_miss",0)
    if failures==0: print("M19C1_PLAY_OK ",runs)
    quit(int(failures>0))


func exercise(id: int, scene: String, variant: int, interrupt := false) -> void:
    runs += 1
    label = "%d %s/%d reduced=%s skip=%s"%[id,scene,variant,duel.reduced,interrupt]
    var sample := arena.sample()
    if scene=="axe_miss":
        # 保留暴击请求，模拟落空。基线按 hit 过滤暴击特效。
        sample.events[0].hit = false
        sample.events[0].damage = 0
    var saved := sample.duplicate(true)
    var events: Array = saved.events
    var transform := board.transform
    signals_seen.clear()
    duel.play(board,sample.a,sample.b,sample.events,false,not interrupt)
    expect(duel.visible and duel.is_processing(),"未开始")
    duel.set_process(false)
    expect(observer.modern() and observer.hero==id and saved.a.kind==MELEE[id],"步战图集")
    var count := 1
    if scene in ["pair","counter","follow"]: count = 3 if scene=="follow" and variant==4 else 2
    if events.size()!=count or duel.beats.size()!=count or duel.records!=events:
        expect(false,"事件序列或节拍数")
        duel.skip()
        return
    var hp := {id:saved.a.hp,saved.b.id:saved.b.hp}
    var expected: Array = []
    var previous_end := 0.0
    for i in count:
        var e: Dictionary = events[i]
        var beat := duel.beats[i]
        var enemy := i==1 and (scene=="counter" or count==3)
        var source: Dictionary = saved.b if enemy else saved.a
        var target: Dictionary = saved.a if enemy else saved.b
        var follow := i==1 and not enemy
        expect(e.source==source.id and e.target==target.id and beat.kind==source.kind,"攻守顺序 %d"%i)
        expect(beat.follow==follow and beat.counter==(enemy or i==2),"追击与反击 %d"%i)
        expect(beat.start>=previous_end and beat.start<=beat.cue and beat.cue<beat.contact
            and beat.contact<=beat.release and beat.release<beat.end,"节拍顺序 %d"%i)
        previous_end = beat.end
        if not enemy:
            expect(beat.cut!="" and observer.data.CLIPS.has(beat.cut),"动作缺失")
        if scene=="critical" and id==4 and not duel.reduced:
            expect(beat.cut=="critical" and beat.tier>0,"跳劈")
        if scene=="follow" and i==count-1:
            expect(beat.chain_mode==["","","double","miss","riposte"][variant],"追击分支")
        var miss := scene in ["dodge","axe_miss"] or (scene=="follow" and variant==3 and i==0)
        expect(e.hit!=miss and (e.damage==0)==miss,"命中与伤害")
        var critical := scene=="critical" or (scene=="pair" and i==1) or (scene=="defeat" and variant==1)
        if scene=="follow":
            critical = variant==2 or (variant==1 and i==0) or (variant==4 and i==2)
        expect((e.hit and e.crit)==critical and (beat.tier>0)==critical,"暴击顺序")
        if critical: expected.append(["glint",false])
        advance((beat.cue+beat.contact)*0.5)
        expect(signals_seen==expected,"接触前信号 %d"%i)
        if not duel.reduced and scene=="axe_miss":
            expect(beat.leap and beat.overrun>0 and beat.exit_clip=="stumble","跳劈失衡")
        var axe := id==4 and scene in ["critical","axe_miss","dodge"]
        if axe:
            await observe_frame()
            expect(observer.action in ["attack","critical"],"斧起手")
        if interrupt and i==1:
            duel.set_process(true)
            duel.skip()
            break
        if not miss:
            expected.append([source.kind,critical])
            hp[target.id] = maxi(0,hp[target.id]-e.damage)
        advance((beat.contact+beat.release)*0.5 if beat.release>beat.contact else (beat.contact+beat.end)*0.5)
        expect(signals_seen==expected,"接触信号 %d"%i)
        if axe:
            await observe_frame()
            expect(observer.action in ["attack","critical"] and signals_seen==expected,"落斧")
        for unit: Dictionary in [saved.a,saved.b]:
            expect(duel.hp_before(i+1,duel.actors[unit.id])==hp[unit.id],"逐击生命 %d"%i)
        expect(sample==saved,"播放改写输入")
    if not interrupt:
        var pose: String = POSES[variant] if scene=="defeat" else ""
        expect((hp[saved.b.id]==0)==(pose!="") and duel.victory==pose,"击倒与胜姿")
        if pose!="":
            expect(duel.victory_start>=previous_end and duel.ending>duel.victory_start,"胜姿顺序")
        advance(duel.ending)
        await observe_frame()
        expect(observer.closing==pose,"末帧胜姿")
        if pose!="": expect(is_equal_approx(observer.fraction,1.0),"胜姿未完成")
        duel.set_process(true)
        advance(duel.ending+2.0*Duel.EXIT)
    expected.append("finished")
    expect(not duel.visible and not duel.is_processing(),"未退出")
    duel.skip()
    expect(signals_seen==expected and board.transform==transform and board.is_processing(),"退出信号或地图恢复")
    expect(sample==saved and duel.records==events,"退出改写输入")


func advance(at: float) -> void:
    duel._process(maxf(0,at-duel.elapsed)/duel.speed)
    if duel.reduced: expect(board.transform==duel.original,"减动镜头位移")


func observe_frame() -> void:
    observer.fraction = -1.0
    await process_frame
    await process_frame
    expect(observer.fraction>=0 and observer.minimal==duel.reduced,"绘制与减动标志")
