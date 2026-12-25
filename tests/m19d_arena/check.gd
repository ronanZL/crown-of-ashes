extends SceneTree

const Scene = preload("res://scenes/start.tscn")
const Match = preload("res://campaign/match.gd")
const Arena = preload("res://arena/selector.gd")
const Reactions = preload("res://battle/duel/reactions.gd")
const Puppet = preload("res://battle/duel/puppet.gd")
const EXPECT := ["light","heavy","armor","shield","parry","duck","lean","step","fall"]
var game: Match
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, label: String) -> void:
    if not ok:
        failures += 1
        push_error(label)


func click(key: String) -> void:
    for down in [true,false]:
        var event := InputEventMouseButton.new()
        event.button_index = MOUSE_BUTTON_LEFT
        event.position = game.hud.buttons[key].get_rect().get_center()
        event.pressed = down
        root.push_input(event,true)


func samples() -> void:
    var arena := Arena.new()
    for w in Arena.KINDS.size():
        arena.weapon = w
        arena.mount = 3
        arena.select("arena_normal")
        arena.select("arena_counter")
        var old := arena.sample()
        check(old.events==[arena.strike(old.a,old.b,5),arena.strike(old.b,old.a,4)],"原反击")
        check(old.b.id==106 and old.b.kind==("bow" if w in [3,5,6,7] else "lance"),"原守将")
        for kind: String in EXPECT:
            arena.select("arena_counter")
            var s := arena.sample()
            var event: Dictionary = s.events.front()
            check(s.a.kind==old.a.kind,"保留武器")
            if kind in ["light","heavy"]: check(s.events[1].source==s.a.id,"我方反击")
            check(s.a.id==old.a.id and Puppet.mount_id(s.a)<0,"步战 "+kind)
            check(event.source==s.b.id and event.target==s.a.id and s.b.team==1,"敌攻 "+kind)
            var beat := Reactions.Rhythm.new(s.b.kind,event,0)
            var down: bool = event.hit and event.damage>=s.a.hp
            var state := Reactions.sample(event,s.a,beat,0.52,down,false)
            check(state.reaction==kind,"%s %s 得到 %s" % [s.a.name,kind,state.reaction])
        arena.select("arena_counter")
        check(arena.sample()==old,"循环恢复")
        arena.select("arena_counter")
        arena.select("arena_follow")
        check(arena.sample().events==[old.events[0],arena.strike(old.a,old.b,6)],"追击")
        arena.select("arena_counter")
        check(arena.sample()==old,"重选恢复")


func run() -> void:
    samples()
    var main := Scene.instantiate()
    root.add_child(main)
    await process_frame
    game = main.session
    click("gallery")
    await create_timer(0.25).timeout
    click("arena_counter")
    var duel := game.duel
    for i in EXPECT.size():
        click("arena_counter")
        var title: String = Arena.COUNTERS[i+1]
        check(title in game.hud.buttons.arena_counter.text,title)
        if i==0 and DisplayServer.get_name()!="headless":
            await process_frame
            await RenderingServer.frame_post_draw
            check(root.get_texture().get_image().save_png("user://m19d-menu.png")==OK,"面板截图")
        click("arena_play")
        var beat := duel.beats.front() as Reactions.Rhythm
        var event: Dictionary = duel.records.front()
        var hero: Dictionary = duel.units[0]
        var down: bool = event.hit and event.damage>=hero.hp
        check(duel.visible and event.target==hero.id and hero.id==1,title+" 播放")
        check(Reactions.sample(event,hero,beat,0.52,down,false).reaction==EXPECT[i],title+" 实际反应")
        if beat.kind=="lance":
            check(Puppet.mount_id(duel.units[1])>=0 and beat.planted.y>beat.planted.x,title+" 骑手在右")
            check(beat.planted.y<=beat.feet.y and beat.planted.x==beat.feet.x,title+" 向左出枪")
            if EXPECT[i]=="lean":
                check(beat.planted.y<beat.feet.y,"侧仰闪避前骑手向左接近")
        if DisplayServer.get_name()!="headless":
            duel.elapsed = beat.contact
            duel.queue_redraw()
            await RenderingServer.frame_post_draw
            check(root.get_texture().get_image().save_png("user://m19d-%s.png" % EXPECT[i])==OK,"截图")
        duel.skip()
    print("M19D_ARENA failures=",failures)
    quit(int(failures>0))
