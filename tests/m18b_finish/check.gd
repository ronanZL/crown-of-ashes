extends SceneTree

const Scene = preload("res://scenes/start.tscn")
const Match = preload("res://campaign/match.gd")
var failures := 0
var ticks := 0
var steps: Array[int] = []


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, message: String) -> void:
    if not ok:
        failures += 1
        push_error(message)


func capture(tag: String) -> void:
    if DisplayServer.get_name()!="headless":
        await RenderingServer.frame_post_draw
        check(root.get_texture().get_image().save_png("user://b18-"+tag+".png")==OK,tag)


func accept() -> void:
    for down in [true,false]:
        var key := InputEventKey.new()
        key.keycode = KEY_ENTER
        key.pressed = down
        root.push_input(key,true)


func run() -> void:
    var scene := Scene.instantiate()
    root.add_child(scene)
    await process_frame
    var game: Match = scene.session
    var duel := game.duel
    var hud := game.hud
    var panel := game.celebration
    panel.xp_tick.connect(func() -> void: ticks += 1)
    panel.chime.connect(func(step: int) -> void: steps.append(step))
    var preferences := "user://finish-%d.cfg"%OS.get_process_id()
    game.sound.configure(game,preferences)
    var rng := game.rng.state
    var board := game.board.transform
    hud.choose("settings")
    hud.choose("show_victory")
    check(not duel.show_victory,"收招开关")
    var cfg := ConfigFile.new()
    check(cfg.load(preferences)==OK and not cfg.get_value("play","show_victory",true),"设置持久化")
    hud.choose("back")
    hud.choose("gallery")
    hud.choose("arena_defeat")
    hud.choose("arena_play")
    check(duel.victory=="" and duel.ending==duel.beats.back().end,"关闭收招")
    duel.skip()
    hud.choose("back")
    hud.choose("settings")
    hud.choose("show_victory")
    hud.choose("back")
    hud.choose("gallery")
    await capture("arena")
    for i in 7:
        if i>0: hud.choose("arena_defeat")
        var key: String = ["cool","critical","boss","tired","somber","cool","cool"][i]
        hud.choose("arena_play")
        duel.set_process(false)
        check(duel.visible and duel.victory==key and duel.ending>duel.beats.back().end,key)
        var events := hash(duel.records)
        duel.elapsed = duel.victory_start+duel.victory_duration*0.74
        duel.queue_redraw()
        await capture(key)
        check(events==hash(duel.records),"事件只读")
        duel._process(duel.ending+1.0)
        if i<5: continue
        check(panel.visible and game.mode=="reward","成长试演")
        if i==5:
            for frame in 9: await process_frame
            await capture("xp")
            for frame in 100:
                if not panel.visible: break
                await process_frame
            check(ticks>0 and not panel.visible,"经验自动收起")
        else:
            accept()
            for frame in 155: await process_frame
            check(panel.visible and steps==[0,1,2,3,4],"升级逐项与防误触")
            await capture("level")
            accept()
            for frame in 3: await process_frame
            check(not panel.visible and game.mode=="menu" and hud.gallery,"确认返回演武场")
    check(game.rng.state==rng and board==game.board.transform,"战役隔离")
    for actor in [1,9,2,3,4]:
        game.arena.actor = actor
        game.arena.weapon = [0,0,1,2,3,0,0,0,0,0][actor]
        game.arena.finish_index = 1
        hud.choose("arena_play")
        duel.set_process(false)
        duel.elapsed = duel.victory_start+duel.victory_duration*0.72
        duel.queue_redraw()
        await capture("hero"+str(duel.units[0].id))
        duel.skip()
    var pitch := 0.0
    for i in 8:
        game.sound.growth_chime(i)
        var player: AudioStreamPlayer = game.sound.players["fx%d"%game.sound.index]
        check(player.pitch_scale>pitch,"音效逐级升调")
        pitch = player.pitch_scale
    var old_index := game.sound.index
    game.sound.levels.effects = 0
    game.sound.growth_chime(4)
    check(game.sound.index==old_index,"静音")
    DirAccess.remove_absolute(ProjectSettings.globalize_path(preferences))
    if failures==0: print("M18B_FINISH_OK ",OS.get_user_data_dir())
    await game.sound.shutdown()
    quit(int(failures))
