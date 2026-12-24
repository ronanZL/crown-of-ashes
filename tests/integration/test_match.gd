extends SceneTree

# A tiny fixed board isolates controller, AI, combat, RNG and cancellation
# from the visual layers. Only the indicated neighboring square is movable.
const Match = preload("res://campaign/match.gd")
const Combat = preload("res://core/combat/combat.gd")
const AI = preload("res://ai/tactics.gd")
var failed := false


class Field:
    extends Node2D
    signal cell_pressed(cell: Vector2i)
    signal cell_hovered(cell: Vector2i)
    signal camera_changed
    var events: Array = []

    func camera_pan(offset: Vector2, _bounds: Rect2, _dims: Vector2) -> void:
        position = offset
        camera_changed.emit()

    func set_art(_art: RefCounted) -> void:
        pass

    func refresh(_view: Dictionary) -> void:
        pass

    static func reachable(unit: Dictionary, _units: Array, _rows: Array) -> Array:
        if unit.id == 1 and unit.pos == Vector2i(2, 5):
            return [unit.pos, Vector2i(3, 5)]
        return [unit.pos]

    static func path_to(u: Dictionary, dest: Vector2i, _army: Array, _rows: Array) -> Array:
        return [u.pos, dest] if dest != u.pos else [u.pos]

    func play_move(_id: int, _path: Array, _seconds: float) -> void:
        pass

    func play_strike(event: Dictionary, _seconds: float) -> void:
        events.append(event)


class MockHud:
    extends Control
    signal action(key: String)
    var view: Dictionary

    func refresh(state: Dictionary) -> void:
        view = state


func check(ok: bool, context: String) -> void:
    if not ok:
        push_error(context)
        failed = true


func _initialize() -> void:
    run.call_deferred()


func run() -> void:
    var game := Match.new()
    root.add_child(game)
    game.instant = true
    game.setup(Field, Combat, MockHud, RefCounted.new())
    check(game.mode == "menu", "initial state")
    game.hud.emit_signal("action", "start")
    check(game.army.size() == 9 and game.mode == "idle", "start")
    var hero: Dictionary = game.army[0]
    var foe: Dictionary = game.army[3]
    foe.pos = Vector2i(4, 5)
    var random_state := game.rng.state
    var before := game.army.duplicate(true)
    game.board.emit_signal("cell_pressed", hero.pos)
    game.hover(Vector2i(3, 5))
    check(game.path.size() == 2, "path preview")
    game.press(Vector2i(3, 5))
    game.press(foe.pos)
    check(game.mode == "preview" and game.preview.attacker.damage == 10, "combat preview")
    for stage in ["moved", "selected", "idle"]:
        game.action("cancel")
        check(game.mode == stage, "cancel to " + stage)
    check(game.army == before and game.rng.state == random_state, "cancel is pure")
    game.action("threat")
    check(not game.danger.is_empty(), "enemy range")
    game.press(hero.pos)
    game.action("wait")
    game.press(hero.pos)
    check(game.mode == "idle" and hero.acted, "no second action")
    game.action("end_turn")
    check(game.team == 0 and game.turn == 2 and not hero.acted, "refresh")
    game.press(hero.pos)
    game.press(Vector2i(3, 5))
    game.action("end_turn")
    check(hero.pos == Vector2i(2, 5), "end cancels unconfirmed move")
    game.army = [hero, foe]
    hero.hit = 200
    foe.hp = 1
    game.press(hero.pos)
    game.press(Vector2i(3, 5))
    game.press(foe.pos)
    game.action("attack")
    check(game.mode == "victory" and foe.hp == 0, "win")
    game.action("retry")
    check(game.turn == 1 and game.army.size() == 9 and game.army[3].hp == 18, "retry")
    game.army[0].hp = 1
    game.army[3].pos = Vector2i(3, 5)
    game.army[3].hit = 200
    game.action("end_turn")
    check(game.mode == "defeat" and game.army[0].hp == 0, "enemy victory")
    game.action("menu")
    check(game.mode == "menu" and game.army.is_empty(), "return")
    check(is_equal_approx(AI.expected({"hit": 80, "count": 1, "damage": 10}), 9.22), "AI probability")
    if not failed:
        print("MATCH_OK")
    quit(int(failed))
