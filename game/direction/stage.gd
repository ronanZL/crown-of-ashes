extends "res://battle/map/board.gd"

# 只在绘制时替换棋子所在点，终点永远由当前军队决定。
const CUES := {
    101: [0.20, 1.15, Vector2i(0, 5)],
    103: [0.45, 1.90, Vector2i(3, 9)],
    102: [0.65, 1.85, Vector2i(14, 5)],
    1: [2.30, 3.10, Vector2i(7, 0)],
    2: [2.85, 4.00, Vector2i(2, 2)],
    3: [3.25, 4.35, Vector2i(12, 2)],
}
var routes: Dictionary = {}
var time := 0.0


func prepare(game: Node, opening: bool) -> void:
    set_process_input(false)
    set_process_unhandled_input(false)
    actors = preload("res://assets/vanguard/actors.gd").new()
    scenery = preload("res://assets/scenery/scenery.gd").new()
    var art := preload("res://assets/pixel_art.gd").new()
    var source: Dictionary = game.hud.view
    art.chapter = source.get("chapter", -1)
    art.route = game.painter.route
    set_art(art)
    var units: Array = game.army.duplicate(true)
    var rows: Array = game.rows.duplicate()
    refresh({
        "rows": rows, "units": units, "chapter": art.chapter, "route": art.route,
        "flags": source.get("flags", {}).duplicate(true), "mode": "busy",
        "hidden_ids": source.get("hidden_ids", []).duplicate(),
        "hover_cell": OUT, "selected": {}, "target": {}, "moves": [], "attacks": [],
        "path": [], "markers": source.get("markers", {}).duplicate(),
        "reduced": game.duel.reduced, "show_bars": source.get("show_bars", false)
    })
    if opening:
        for unit: Dictionary in units:
            if CUES.has(unit.id):
                var actor := unit.duplicate()
                actor.pos = CUES[unit.id][2]
                var route := path_to(actor, unit.pos, units, rows)
                if route.size() > 1:
                    routes[unit.id] = route


func _rest(unit: Dictionary) -> void:
    if not routes.has(unit.id) or time >= CUES[unit.id][1]:
        super._rest(unit)
        return
    var cue: Array = CUES[unit.id]
    var route: Array = routes[unit.id]
    var step := maxf(0.0, inverse_lerp(cue[0], cue[1], time)) * (route.size() - 1)
    var i := mini(floori(step), route.size() - 2)
    var facing: Vector2i = route[i + 1] - route[i]
    var point := _center(route[i]) + Vector2(facing) * TILE * (step - i)
    _unit(unit, point, "walk" if step > 0 else "idle", fmod(step, 1.0), facing)
