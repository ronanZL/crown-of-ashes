extends SceneTree

const Scene = preload("res://scenes/start.tscn")
const AI = preload("res://ai/tactics.gd")
const Trial = preload("res://core/contracts/trial.gd")
const Match = preload("res://campaign/match.gd")
var game: Match
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, msg: String) -> void:
    if not ok:
        push_error("T%d %s: %s" % [game.turn, game.mode, msg])
        failures += 1


func click(p: Vector2) -> void:
    var motion := InputEventMouseMotion.new()
    motion.position = p
    root.push_input(motion, true)
    for down in [true, false]:
        var button := InputEventMouseButton.new()
        button.button_index = MOUSE_BUTTON_LEFT
        button.pressed = down
        button.position = p
        root.push_input(button, true)


func tap(cell: Vector2i) -> void:
    click(game.board.to_global(Vector2(cell) * 32.0 + Vector2(16, 16)))


func button(key: String) -> void:
    if game.mode=="idle" and game.confirmation=="" and key not in game.hud.active and "panel" in game.hud.active and not game.hud.floating.tray:
        button("panel")
    var b: Button = game.hud.get_node_or_null(key)
    if b == null or not b.is_visible_in_tree():
        check(false, "missing button " + key)
        return
    click(b.get_global_rect().get_center())


func capture(label: String) -> void:
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
        var png := root.get_texture().get_image()
        check(png.save_png("user://trial-" + label + ".png") == OK, "capture")


func run() -> void:
    var main := Scene.instantiate()
    root.add_child(main)
    game = main.session
    game.instant = false
    await process_frame
    await capture("menu")
    button("settings")
    button("speed")
    button("back")
    button("start")
    check(game.fast and game.mode == "idle" and game.army.size() == 9, "start")
    if failures:
        quit(1)
        return
    game.rng.seed = 47
    await capture("battle")
    button("menu")
    tap(Vector2i(3, 3))
    check(game.mode == "idle" and game.confirmation == "menu", "modal blocks board")
    game.request("dismiss")
    button("threat")
    check(game.threat and game.danger.size() > 0, "threat")
    button("threat")
    tap(Vector2i(3, 3))
    check(game.mode == "selected" and game.selected.id == 3, "select rider")
    await capture("select")
    tap(Vector2i(5, 3))
    check(game.mode == "busy", "movement starts")
    tap(Vector2i(1, 7))
    check(game.selected.id == 3, "input locked during movement")
    while game.mode == "busy":
        await process_frame
    tap(Vector2i(6, 3))
    check(game.mode == "preview", "first attack ready")
    await capture("preview")
    game.request("cancel")
    game.request("cancel")
    check(game.mode=="busy","undo animates")
    while game.mode=="busy":
        await process_frame
    check(game.mode == "selected" and game.army[2].pos == Vector2i(3, 3), "undo move")
    game.instant = true
    tap(Vector2i(5, 3))
    tap(Vector2i(6, 3))
    game.instant = false
    var reference := RandomNumberGenerator.new()
    reference.seed = 47
    var expected := game.army.duplicate(true)
    var hits: Array = game.combat.resolve(expected[2], expected[3], Trial.ROWS, reference)
    for hit: Dictionary in hits:
        var victim: Dictionary = expected[2] if hit.target == 3 else expected[3]
        victim.hp -= hit.damage
    expected[2].acted = true
    button("attack")
    check(game.mode == "busy", "animated attack")
    tap(Vector2i(2, 5))
    check(game.selected.id == 3, "input locked during combat")
    check(game.duel.visible and game.hidden_ids == [3,101], "handoff to close-up")
    var captured := false
    while game.mode == "busy":
        if not captured and game.duel.elapsed >= game.duel.beats[0].contact:
            captured = true
            await capture("duel")
        await process_frame
    check(not game.duel.visible and game.hidden_ids.is_empty(), "return to map")
    check(game.army == expected and game.rng.state == reference.state, "full playback matches rules")
    game.instant = true
    check(game.army[2].acted and game.army[3].hp < 18, "attack applied")
    tap(Vector2i(1, 7))
    button("wait")
    button("end_turn")
    button("confirm")
    check(game.turn == 2 and game.mode == "idle", "enemy phase")
    if failures:
        quit(1)
        return
    # Allow the enemy to advance through both crossings and defeat the prince.
    for i in 12:
        if game.mode != "idle":
            break
        button("end_turn")
        button("confirm")
    print("passive: ", game.mode, " turn ", game.turn)
    check(game.mode == "defeat", "loss through normal enemy actions")
    if failures:
        quit(1)
        return
    await capture("defeat")
    button("retry")
    check(game.turn == 1 and game.army == Trial.roster(), "clean restart")
    game.rng.seed = 101
    # Drive only the mounted vanguard, protecting the prince. Use normal clicks.
    for i in 20:
        if game.mode != "idle" or failures:
            break
        for index in [1, 2, 0]:
            var u: Dictionary = game.army[index]
            if u.hp == 0 or game.mode != "idle":
                continue
            tap(u.pos)
            check(game.mode == "selected", "select unit")
            var decision := AI.choose(u, game.army, Trial.ROWS, game.board_script, game.combat)
            if index == 0 and decision.victim.is_empty():
                button("wait")
                continue
            if decision.dest != u.pos:
                tap(decision.dest)
            if decision.victim.is_empty():
                button("wait")
            else:
                tap(decision.victim.pos)
                check(game.mode == "preview", "preview")
                button("attack")
        var occupied := {}
        for member: Dictionary in game.army:
            if member.hp > 0:
                check(not occupied.has(member.pos), "duplicate occupation")
                occupied[member.pos] = true
    print("active: ", game.mode, " turn ", game.turn)
    check(game.mode == "victory", "real battle won")
    await capture("victory")
    button("menu")
    check(game.mode == "menu", "return to menu")
    if not failures:
        print("TRIAL_OK")
    quit(int(failures > 0))
