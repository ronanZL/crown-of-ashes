extends SceneTree

const Director = preload("res://direction/director.gd")
const Start = preload("res://scenes/start.gd")
var game := Start.Match.new()
var panel := Director.new()
var errors := 0
var count := 0
var shots := "--shots" in OS.get_cmdline_user_args()


func _init() -> void:
    _run.call_deferred()


func check(ok: bool, label: String) -> void:
    count += 1
    if not ok:
        push_error(label)
        errors += 1


func frame(t: float, label: String) -> void:
    panel._elapsed = t
    panel._frame()
    if shots:
        await RenderingServer.frame_post_draw
        var pic := root.get_texture().get_image()
        check(pic.save_png("user://" + label + ".png") == OK, label)


func finish() -> void:
    panel.skip()
    await panel.hidden
    check(not panel.is_processing_input() and panel._stage == null, "释放镜头与输入")


func _run() -> void:
    root.add_child(game)
    game.setup(Start.Board, Start.Combat, Start.Hud, Start.Art.new())
    game.begin_chapter(0)
    game.mode = "busy"
    game.refresh()
    game.add_child(panel)
    check(not panel.visible and not panel.is_processing_input(), "默认隐藏")
    var before := [game.army, game.rows, game.hud.view, game.board.transform, game.rng.state].duplicate(true)
    panel.play(game, "prologue", {})
    check(panel._stage.routes.size() == 6, "追兵与三人各自走位")
    for unit: Dictionary in game.army:
        if unit.id in panel.Stage.CUES:
            var path: Array = panel._stage.routes.get(unit.id, [])
            check(path.size() > 1 and path.back() == unit.pos, "回到出生点 %d" % unit.id)
            for i in range(1, path.size()):
                check(path[i].distance_to(path[i-1]) == 1, "沿格移动")
    await frame(0.87, "advance")
    await frame(3.63, "rendezvous")
    await frame(6.31, "gate")
    await frame(7.5, "handoff")
    check(panel._stage.transform == game.board.transform, "运镜复原")
    await finish()
    for side: int in [0, 1]:
        panel.play(game, "phase", {"turn": 7, "team": side})
        check(panel._enemy == (side == 1) and "7" in panel._detail, "换相")
        await frame(0.5, "phase%d" % side)
        await finish()
    panel.play(game, "event", {"cell": Vector2i(1,5), "text": "西门出现帝国增援！"})
    await frame(1.0, "reinforcement")
    check(panel._stage.position != game.board.position, "镜头推进")
    await finish()
    var key := InputEventKey.new()
    key.keycode = KEY_SPACE
    var mouse := InputEventMouseButton.new()
    mouse.button_index = MOUSE_BUTTON_LEFT
    var joy := InputEventJoypadButton.new()
    joy.button_index = JOY_BUTTON_A
    var touch := InputEventScreenTouch.new()
    for event: InputEvent in [key, mouse, joy, touch]:
        panel.play(game, "prologue", {})
        event.set("pressed", true)
        root.push_input(event)
        check(panel._skip and root.is_input_handled(), event.get_class())
        event.set("pressed", false)
        root.push_input(event)
        await panel.hidden
    game.duel.reduced = true
    panel.play(game, "prologue", {})
    check(panel._kind == "chapter" and not panel._stage, "减动静态出击")
    await finish()
    panel.play(game, "event", {"cell": Director.Maps.EXIT, "text": "抵达南门"})
    var still := panel._stage.transform
    await frame(1.0, "landmark")
    check(panel._stage.transform == still, "减动固定机位")
    var focus := still * (Vector2(Director.Maps.EXIT) * 32 + Vector2(16,16))
    check(focus.y + still.get_scale().y * 16 + 8 < 550, "南门取景框避开字幕")
    await finish()
    game.fast = true
    await panel.play(game, "phase", {})
    check(not panel.visible, "快速略过")
    game.fast = false
    game.duel.reduced = false
    panel.play(game, "phase", {})
    panel._elapsed = panel._duration
    await panel.hidden
    check([game.army, game.rows, game.hud.view, game.board.transform, game.rng.state] == before, "演出只读")
    game.begin_chapter(1)
    game.mode = "busy"
    game.refresh()
    panel.play(game, "chapter", {})
    check(panel._text == "第一章　无旗之军", "真实章名")
    await frame(0.9, "chapter")
    await finish()
    game.queue_free()
    await process_frame
    print("M15_DIRECTOR_", "PASS" if not errors else "FAIL", " checks=", count, " errors=", errors)
    quit(int(errors > 0))
