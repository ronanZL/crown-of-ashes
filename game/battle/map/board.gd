extends Node2D

const Movement = preload("res://core/contracts/movement.gd")

signal cell_pressed(cell: Vector2i)
signal cell_hovered(cell: Vector2i)

const TILE := 32
const OUT := Vector2i(-1, -1)
const INK := Color("#101b2b")
const GOLD := Color("#f2c678")
const BLUE := Color("#60dbff")
const RED := Color("#ff715e")
const LAND := {
    ".": Color("#506945"), "f": Color("#294938"), "r": Color("#2b597d"),
    "b": Color("#976943"), "=": Color("#968462"), "#": Color("#414555"),
}

# 地形和已行动人物各用独立画布，灰度材质不会影响血条、移动者与飘字。
class Layer extends Node2D:
    var paint: Callable

    func _init(callback: Callable) -> void:
        paint = callback
        show_behind_parent = true

    func _draw() -> void:
        paint.call(self)


var _grid := PackedVector2Array()
var _widths := PackedInt32Array()
var _field := Layer.new(_draw_field)
var _spent := Layer.new(_draw_spent)
var _view: Dictionary = {}
var _art: RefCounted
var _hover := OUT
var _font := SystemFont.new()
var _duration := 0.0
var _phase := 0.0
var _walker := -1
var _path: Array = []
var _strike: Dictionary = {}
var _idle_phase := 0.0


static func _inside(cell: Vector2i, rows: Array) -> bool:
    return cell.y >= 0 and cell.y < rows.size() and cell.x >= 0 and cell.x < rows[cell.y].length()


# 按累计费用分桶。进入同一格的代价固定，因此从最低费用桶首次发现时即为最短路。
static func _search(unit: Dictionary, units: Array, rows: Array, limit: int, dest: Vector2i) -> Array:
    var start: Vector2i = unit.pos
    if unit.hp <= 0 or not _inside(start, rows):
        return []
    var occupied: Dictionary = {}
    for other: Dictionary in units:
        if other.hp > 0 and other.id != unit.id:
            occupied[other.pos] = other.team

    var stops: Array = []
    var previous: Dictionary = {start: start}
    var buckets: Array = [[start]]
    var cost := 0
    while cost < buckets.size():
        for cell: Vector2i in buckets[cost]:
            if cell == dest:
                var route: Array = [cell]
                var cursor := cell
                while cursor != start:
                    cursor = previous[cursor]
                    route.append(cursor)
                route.reverse()
                return route
            if not occupied.has(cell):
                stops.append(cell)
            for direction: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
                var next := cell + direction
                if previous.has(next) or not _inside(next, rows):
                    continue
                if occupied.get(next, unit.team) != unit.team or (next == dest and occupied.has(next)):
                    continue
                var terrain: String = rows[next.y][next.x]
                var weight := Movement.cost(unit,terrain)
                if weight < 0:
                    continue
                var total := cost + weight
                if total > limit:
                    continue
                previous[next] = cell
                while buckets.size() <= total:
                    buckets.append([])
                buckets[total].append(next)
        cost += 1
    return stops if dest == OUT else []


static func reachable(unit: Dictionary, units: Array, rows: Array) -> Array:
    return _search(unit, units, rows, mini(unit.mov,unit.get("battle",{}).get("move_limit",unit.mov)), OUT)


static func path_to(unit: Dictionary, dest: Vector2i, units: Array, rows: Array) -> Array:
    if not _inside(dest, rows):
        return []
    return _search(unit, units, rows, 0x7fffffff, dest)


func _init() -> void:
    var gray := ShaderMaterial.new()
    gray.shader = Shader.new()
    gray.shader.code = """
shader_type canvas_item;
void fragment() {
    COLOR.rgb = vec3(dot(COLOR.rgb, vec3(0.299, 0.587, 0.114)));
}
"""
    _spent.material = gray
    add_child(_field)
    add_child(_spent)


func _enter_tree() -> void:
    get_window().mouse_exited.connect(_leave)


func _ready() -> void:
    _font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei"])
    _font.font_weight = 700
    set_process(_duration > 0.0)
    var beat := Timer.new()
    add_child(beat)
    beat.timeout.connect(func() -> void:
        if is_visible_in_tree() and not is_processing():
            _idle_phase = 0.5 - _idle_phase
            queue_redraw()
    )
    beat.start(0.55)


func _exit_tree() -> void:
    get_window().mouse_exited.disconnect(_leave)


func refresh(view: Dictionary) -> void:
    _view = view
    _field.queue_redraw()
    _spent.queue_redraw()
    queue_redraw()


func set_art(art: RefCounted) -> void:
    _art = art
    refresh(_view)


func _cell(event: InputEventMouse) -> Vector2i:
    var local: Vector2 = make_input_local(event).position
    # 逆缩放可能将精确格线映射到 31.999998 等值。
    var cell := Vector2i((local / TILE).snappedf(0.00001).floor())
    return cell if _inside(cell, _view.get("rows", [])) else OUT


func _leave() -> void:
    _set_hover(OUT)


func _set_hover(cell: Vector2i) -> void:
    if cell != _hover or cell != _view.get("hover_cell", cell):
        _hover = cell
        cell_hovered.emit(cell)


# GUI 拦截移动时仍能清除地图上的悬停，点击则先交给模态窗口。
func _input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and is_visible_in_tree():
        _set_hover(_cell(event))


func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and is_visible_in_tree():
        var cell := _cell(event)
        if cell != OUT:
            get_viewport().set_input_as_handled()
            cell_pressed.emit(cell)


func play_move(id: int, path: Array, seconds: float) -> void:
    _strike = {}
    _walker = id
    _path = path.duplicate()
    _begin(seconds if path.size() > 1 else 0.0)


func play_strike(event: Dictionary, seconds: float) -> void:
    _strike = event.duplicate()
    _walker = -1
    _begin(seconds)


func _begin(seconds: float) -> void:
    _duration = seconds
    _phase = 0.0
    if seconds <= 0.0:
        _strike = {}
        _walker = -1
    set_process(seconds > 0.0)
    _spent.queue_redraw()
    queue_redraw()


func _process(delta: float) -> void:
    _phase += delta / _duration
    if _phase >= 1.0:
        _begin(0.0)
    else:
        queue_redraw()


func _center(cell: Vector2i) -> Vector2:
    return Vector2(cell) * TILE + Vector2(16, 16)


func _draw_field(canvas: Node2D) -> void:
    if _view.is_empty():
        return
    var rows: Array = _view.rows
    if _art:
        _art.draw_field(canvas, rows)
        if _art.has_method("draw_convoy"):
            _art.draw_convoy(canvas,_view)
        _draw_grid(canvas, rows)
    else:
        for y in rows.size():
            for x in rows[y].length():
                var box := Rect2(x * TILE, y * TILE, TILE, TILE)
                canvas.draw_rect(box, LAND[rows[y][x]])
                canvas.draw_rect(box, Color("#101b2b45"), false, -1)
    _highlights(canvas)


func _draw_grid(canvas: Node2D, rows: Array) -> void:
    var widths := PackedInt32Array()
    for row: String in rows:
        widths.append(row.length())
    if widths != _widths:
        _widths = widths
        _grid.clear()
        # 每格保留四条有向边，共边按原顺序混合两次。
        for y in widths.size():
            for x in widths[y]:
                var a := Vector2(x * TILE, y * TILE)
                var b := a + Vector2(TILE, 0)
                var c := a + Vector2(TILE, TILE)
                var d := a + Vector2(0, TILE)
                _grid.append_array(PackedVector2Array([a, b, b, c, c, d, d, a]))
    if not _grid.is_empty():
        canvas.draw_multiline(_grid, Color("#101b2b45"), -1)


func _is_spent(unit: Dictionary) -> bool:
    return (unit.acted and unit.id != _walker
        and unit.id != _strike.get("source", -1)
        and unit.id != _strike.get("target", -1))


func _draw_spent(canvas: Node2D) -> void:
    if not _art or _view.is_empty():
        return
    for unit: Dictionary in _view.units:
        if unit.hp > 0 and _is_spent(unit) and unit.id not in _view.get("hidden_ids", []):
            _art.draw_unit(canvas, unit, _center(unit.pos), "idle", 0.0)


func _draw() -> void:
    if _view.is_empty():
        return
    var source: Dictionary = {}
    var target: Dictionary = {}
    var walking: Dictionary = {}
    for unit: Dictionary in _view.units:
        if unit.id in _view.get("hidden_ids", []):
            continue
        if unit.id == _strike.get("target", -1):
            target = unit # 扣血后仍需显示致命一击。
        elif unit.hp > 0:
            if unit.id == _walker:
                walking = unit
            elif unit.id == _strike.get("source", -1):
                source = unit
            else:
                _unit(unit, _center(unit.pos), "idle", _idle_phase)
    if not walking.is_empty():
        var step := _phase * (_path.size() - 1)
        var i := mini(floori(step), _path.size() - 2)
        var point := _center(_path[i]).lerp(_center(_path[i + 1]), step - i)
        _unit(walking, point, "walk", fmod(step, 1.0))
    if not source.is_empty() and not target.is_empty():
        _duel(source, target)


func _highlights(canvas: Node2D) -> void:
    for cell: Vector2i in _view.danger:
        var corner := Vector2(cell) * TILE
        canvas.draw_rect(Rect2(corner, Vector2(32, 32)), Color("#d43a694d"))
        canvas.draw_line(corner + Vector2(2, 8), corner + Vector2(8, 2), Color("#ff91ab"), 1.5)
    for cell: Vector2i in _view.moves:
        canvas.draw_rect(Rect2(Vector2(cell) * TILE + Vector2.ONE, Vector2(30, 30)), Color("#239bff80"))
    for cell: Vector2i in _view.attacks:
        if cell in _view.moves:
            continue
        var box := Rect2(Vector2(cell) * TILE + Vector2(2, 2), Vector2(28, 28))
        canvas.draw_rect(box, Color("#ff452c40"))
        canvas.draw_rect(box, RED, false, 1.5)
    var path: Array = _view.path
    if path.size() > 1:
        var points := PackedVector2Array()
        for cell: Vector2i in path:
            points.append(_center(cell))
        canvas.draw_polyline(points, INK, 5)
        canvas.draw_polyline(points, GOLD, 3)
        canvas.draw_circle(points[-1], 5, INK)
        canvas.draw_circle(points[-1], 3.5, GOLD)
    if _view.hover_cell != OUT:
        canvas.draw_rect(Rect2(Vector2(_view.hover_cell) * TILE + Vector2.ONE, Vector2(30, 30)), Color.WHITE, false, 1)
    if not _view.selected.is_empty():
        _brackets(canvas, _view.selected.pos, GOLD)
    if not _view.target.is_empty():
        _brackets(canvas, _view.target.pos, RED)


func _brackets(canvas: Node2D, cell: Vector2i, color: Color) -> void:
    for x in [-1, 1]:
        for y in [-1, 1]:
            var p := _center(cell) + Vector2(x, y) * 14
            var lines := PackedVector2Array([p - Vector2(x * 8, 0), p, p - Vector2(0, y * 8)])
            canvas.draw_polyline(lines, INK, 4)
            canvas.draw_polyline(lines, color, 2)


func _unit(unit: Dictionary, point: Vector2, pose: String, phase: float) -> void:
    var color := BLUE if unit.team == 0 else RED
    if _art:
        if not _is_spent(unit):
            _art.draw_unit(self, unit, point, pose, phase)
    else:
        draw_circle(point, 10, INK)
        draw_circle(point, 8, Color.SLATE_GRAY if unit.acted else color)
        draw_circle(point + Vector2(0, -3), 3, Color.WHITE)
    var bar := point.round() + Vector2(-12, 11)
    draw_rect(Rect2(bar, Vector2(24, 4)), INK)
    if unit.hp > 0:
        var width := maxi(1, roundi(22.0 * unit.hp / unit.max_hp))
        draw_rect(Rect2(bar + Vector2.ONE, Vector2(width, 2)), color)
    if unit.acted:
        var p := point + Vector2(11, -11)
        draw_circle(p, 5, INK)
        draw_polyline(PackedVector2Array([p + Vector2(-3, 0), p + Vector2(-1, 2), p + Vector2(3, -2)]), Color.LIGHT_GRAY, 2)


func _duel(source: Dictionary, target: Dictionary) -> void:
    var a := _center(source.pos)
    var b := _center(target.pos)
    var direction := a.direction_to(b)
    var impact := clampf((_phase - 0.24) / 0.76, 0, 1)
    var lunge := sin(PI * minf(_phase / 0.52, 1))
    _unit(source, a + direction * lunge * 6, "attack", _phase)
    var hit: bool = _strike.hit
    var crit: bool = hit and _strike.crit
    var recoil := direction * (5 if crit else 3) if hit else direction.orthogonal() * 6
    var point := b + recoil * sin(PI * sqrt(impact))
    _unit(target, point, "hurt" if hit and impact > 0 else "idle", impact)
    if impact <= 0:
        return
    if hit and impact < 0.45:
        for i in 8:
            var ray := Vector2.RIGHT.rotated(i * TAU / 8 + 0.3)
            var radius := 8 + impact * (30 if crit else 17)
            draw_line(point + ray * radius, point + ray * (radius + 6 - impact * 12), GOLD if crit else Color.WHITE, 2)
    var label := "闪避"
    if hit:
        label = ("暴击 " if crit else "") + "-" + str(_strike.damage)
    var size := 14 if crit else 12
    var width := _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
    var origin := Vector2(clampf(b.x - width / 2, 3, 477 - width), maxf(16, b.y - 11 - 15 * sqrt(impact)))
    var tint := GOLD if crit else (Color.WHITE if hit else BLUE)
    tint.a = minf(1, (1 - impact) * 5)
    draw_string_outline(_font, origin, label, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 3, Color(INK, tint.a))
    draw_string(_font, origin, label, HORIZONTAL_ALIGNMENT_LEFT, -1, size, tint)
