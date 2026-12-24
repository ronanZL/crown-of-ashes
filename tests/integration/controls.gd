extends SceneTree

const Scene = preload("res://scenes/start.tscn")
const Match = preload("res://campaign/match.gd")
const Hud = preload("res://ui/hud.gd")
var game: Match
var hud: Hud
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, msg: String) -> void:
    if not ok:
        failures += 1
        push_error("%s / %s / %s: %s" % [game.mode, hud.focused, game.hover_cell, msg])


func key(code: Key) -> void:
    for down in [true, false]:
        var e := InputEventKey.new()
        e.keycode = code
        e.pressed = down
        root.push_input(e, true)


func pad(code: JoyButton) -> void:
    for down in [true, false]:
        var e := InputEventJoypadButton.new()
        e.button_index = code
        e.pressed = down
        root.push_input(e, true)


func stick(value: float) -> void:
    var e := InputEventJoypadMotion.new()
    e.axis = JOY_AXIS_LEFT_X
    e.axis_value = value
    root.push_input(e, true)


func run() -> void:
    var main := Scene.instantiate()
    root.add_child(main)
    game = main.session
    hud = game.hud
    await process_frame
    pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_A)
    check(hud.settings and hud.focused == "cinematic", "open settings")
    pad(JOY_BUTTON_A)
    check(not game.cinematic, "toggle off")
    key(KEY_ENTER)
    check(game.cinematic, "toggle on")
    pad(JOY_BUTTON_B)
    key(KEY_DOWN)
    key(KEY_DOWN)
    key(KEY_ENTER)
    check(game.mode == "idle" and game.hover_cell == Vector2i(2,5), "start at prince")
    if failures:
        quit(1)
        return
    key(KEY_SPACE)
    pad(JOY_BUTTON_RIGHT_SHOULDER)
    check(game.hover_cell == Vector2i(3,3), "cycle units")
    pad(JOY_BUTTON_A)
    stick(0.19)
    check(game.mode == "selected" and game.hover_cell == Vector2i(3,3), "select and ignore drift")
    stick(0.9)
    stick(0.0)
    key(KEY_D)
    check(game.hover_cell == Vector2i(5,3) and game.path.size() == 3, "move cursor and show path")
    key(KEY_ENTER)
    while game.mode == "busy":
        await process_frame
    check(game.mode == "moved", "rider moved")
    pad(JOY_BUTTON_DPAD_RIGHT)
    pad(JOY_BUTTON_A)
    check(game.mode == "preview" and hud.focused == "attack", "forecast")
    pad(JOY_BUTTON_B)
    key(KEY_ESCAPE)
    while game.mode=="busy":
        await process_frame
    check(game.mode == "selected" and game.army[2].pos == Vector2i(3,3), "undo in two steps")
    if failures:
        quit(1)
        return
    game.instant = true
    key(KEY_RIGHT)
    key(KEY_RIGHT)
    pad(JOY_BUTTON_A)
    key(KEY_RIGHT)
    key(KEY_ENTER)
    game.instant = false
    game.rng.seed = 47
    var reference := RandomNumberGenerator.new()
    reference.seed = 47
    var expected := game.army.duplicate(true)
    var events: Array = game.combat.resolve(expected[2],expected[3],Match.Trial.ROWS,reference)
    for e: Dictionary in events:
        for u: Dictionary in expected:
            if u.id == e.target:
                u.hp -= e.damage
    expected[2].acted = true
    pad(JOY_BUTTON_A)
    check(game.mode == "busy" and game.duel.visible and game.duel.records == events, "animation starts")
    pad(JOY_BUTTON_X)
    check(game.duel.visible, "wait locked")
    while game.duel.visible and game.duel.elapsed < game.duel.beats[0].release:
        await process_frame
    pad(JOY_BUTTON_B)
    pad(JOY_BUTTON_A)
    pad(JOY_BUTTON_RIGHT_SHOULDER)
    await create_timer(0.22).timeout
    check(game.duel.visible and not game.duel.boost,"点按 A、B 或肩键不跳过")
    var hold := InputEventJoypadButton.new()
    hold.button_index = JOY_BUTTON_A
    hold.pressed = true
    root.push_input(hold,true)
    await create_timer(0.23).timeout
    check(game.duel.visible and game.duel.boost,"长按 A 加速")
    hold.pressed = false
    root.push_input(hold,true)
    check(game.duel.visible and not game.duel.boost,"松开恢复")
    pad(JOY_BUTTON_START)
    check(game.mode == "idle" and not game.duel.visible and game.hidden_ids.is_empty(), "skip")
    check(game.army == expected and game.rng.state == reference.state, "exactly one exchange")
    game.instant = true
    pad(JOY_BUTTON_Y)
    check(game.threat, "danger overlay")
    pad(JOY_BUTTON_START)
    check(hud.focused == "end_turn", "side panel")
    pad(JOY_BUTTON_A)
    check(game.confirmation == "end_turn" and hud.active == ["confirm"], "single confirmation with B to go back")
    pad(JOY_BUTTON_B)
    key(KEY_TAB)
    key(KEY_TAB)
    check(hud.focused == "" and game.confirmation == "", "back to board")
    key(KEY_SPACE)
    pad(JOY_BUTTON_A)
    pad(JOY_BUTTON_X)
    check(game.mode=="status" and game.status_screen.visible and not game.army[1].acted,"X opens details")
    pad(JOY_BUTTON_B)
    key(KEY_X)
    check(game.mode == "idle" and game.army[1].acted, "wait")
    key(KEY_E)
    key(KEY_RIGHT)
    key(KEY_ENTER)
    check(game.mode == "idle" and game.turn == 2, "end turn")
    for i in 12:
        if game.mode != "idle":
            break
        pad(JOY_BUTTON_START)
        pad(JOY_BUTTON_A)
        pad(JOY_BUTTON_DPAD_RIGHT)
        pad(JOY_BUTTON_A)
    check(game.mode == "defeat", "controller loss")
    pad(JOY_BUTTON_A)
    check(game.mode == "idle" and game.turn == 1, "retry")
    # Replay the same exchange using the short map animation.
    game.cinematic = false
    game.rng.seed = 47
    game.press(Vector2i(3,3))
    game.press(Vector2i(5,3))
    game.press(Vector2i(6,3))
    game.instant = false
    game.action("attack")
    check(not game.duel.visible and game.mode == "busy", "map only")
    while game.mode == "busy":
        await process_frame
    check(game.army == expected and game.rng.state == reference.state, "same result on map")
    # Enemy archer initiating from the right with the ally already spent.
    game.cinematic = true
    game.mode = "busy"
    game.team = 1
    game.army[5].pos = Vector2i(5,1)
    await game.fight(game.army[5], game.army[2])
    check(game.duel.records.front().source == 103 and game.hidden_ids.is_empty(), "ranged enemy")
    if not failures:
        print("CONTROLS_OK")
    quit(int(failures > 0))
