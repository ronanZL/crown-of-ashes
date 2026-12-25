extends SceneTree

const Arena = preload("res://arena/selector.gd")
const Duel = preload("res://battle/duel/duel.gd")
const VICTORIES := ["cool","critical","boss","tired","somber"]
const FOLLOW := ["follow","draw","finish","miss","riposte"]
var arena := Arena.new()
var duel := Duel.new()
var board := Node2D.new()
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func check(condition: bool, label: String) -> void:
    if not condition:
        failures += 1
        push_error(label)


func sample(id: int) -> Dictionary:
    arena.cast_id = id
    arena.mount = 1
    return arena.sample()


func play(pair: Dictionary, demo := true, extras: Array = []) -> void:
    duel.skip()
    duel.play(board,pair.b,pair.a,pair.events,false,demo,extras)
    duel.set_process(false)


func show_frame(time: float) -> void:
    duel.elapsed = time
    duel.queue_redraw()
    await process_frame
    await process_frame


func run() -> void:
    root.add_child(board)
    root.add_child(duel)
    var mode := "real" if OS.get_cmdline_user_args().is_empty() else OS.get_cmdline_user_args()[0]
    duel.sample_height = 160
    check(duel.prince.pages.is_empty(),"初始化按需加载")
    play(sample(1))
    check(duel.prince.density==160 and duel.beats[0].cut=="","王子旧版")
    var old: WeakRef = weakref(duel.prince.pages[0])
    for id: int in [2,11]:
        arena.scene = 0
        var pair := sample(id)
        var original := hash(pair)
        play(pair)
        check(old.get_ref()==null,"切换释放旧页")
        if mode=="missing":
            check(duel.players.is_empty() and duel.prince.pages.is_empty() and duel.beats[0].cut=="","缺页或缺脚本回退")
            await show_frame(duel.beats[0].contact)
            continue
        if not duel.players.has(id):
            check(false,"缺少角色图集 %d"%id)
            continue
        var path := "res://assets/rig19/hero%d/"%id
        check(duel.prince.data.resource_path.begins_with(path),"角色帧表")
        check(duel.prince.pages[0].resource_path.begins_with(path),"角色图集")
        if mode=="fixtures":
            check(duel.prince.pages.size()==(2 if id==2 else 1),"单页与双页")
        check(duel.beats[0].linked and duel.beats[1].cut=="second","连击")
        for beat in duel.beats:
            await show_frame(beat.contact)
        check(hash(pair)==original,"只读")
        arena.scene = 6
        for i in FOLLOW.size():
            arena.follow_index = i
            play(sample(id),false)
            check(duel.beats.back().cut==FOLLOW[i],"战役追击 %d"%i)
            await show_frame(duel.beats.back().contact)
        check(duel.beats[1].cut=="","敌方反击")
        await show_frame(duel.beats[1].release)
        arena.scene = 7
        for i in VICTORIES.size():
            arena.finish_index = i
            play(sample(id))
            check(duel.victory==VICTORIES[i] and duel.victory_duration>=1.16,"胜姿")
            await show_frame(duel.victory_start+0.5)
        old = weakref(duel.prince.pages[0])
    arena.scene = 1
    if mode!="missing":
        var pair := sample(2)
        var extra: Dictionary = sample(11).a
        var assist := arena.strike(extra,pair.b,1,true)
        assist.assist = true
        pair.events.append(assist)
        play(pair,true,[extra])
        check(duel.players.size()==2 and duel.beats[1].cut=="critical","协攻独立播放器")
        await show_frame(duel.beats[1].contact)
    for edit: Dictionary in [{"mounted":true},{"kind":"axe"},{"id":3}]:
        var pair := sample(2)
        pair.a.merge(edit,true)
        pair.events[0].source = pair.a.id
        play(pair)
        check(duel.players.is_empty() and duel.beats[0].cut=="","分件回退")
    var enemy := sample(1)
    enemy.b.id = 11
    enemy.b.kind = "sword"
    enemy.b.role = ""
    enemy.b.mounted = false
    enemy.b.mount = ""
    enemy.events = [arena.strike(enemy.b,enemy.a,1)]
    play(enemy,false)
    check(duel.prince.modern() and not duel.players.has(11) and duel.beats[0].cut=="","敌方回退")
    duel.skip()
    if failures==0: print("M19_RUNTIME_OK ",mode)
    quit(int(failures>0))
