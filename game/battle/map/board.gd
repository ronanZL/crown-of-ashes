extends Node2D

const Movement = preload("res://core/contracts/movement.gd")

const Overlay = preload("res://battle/map/m13/overlay.gd")

signal camera_changed
signal footstep(unit: Dictionary, cell: Vector2i)
signal walking_at(cell: Vector2)
signal cell_pressed(cell: Vector2i)
signal cell_hovered(cell: Vector2i)

const TILE := 32
const EFFECT_TIME := 0.32
const READY_RATE := {"bow":0.95, "axe":1.05, "lance":1.2, "sword":1.4, "fist":1.7}
const OUT := Vector2i(-1, -1)
const INK := Color("#101b2b")
const GOLD := Color("#f2c678")
const BLUE := Color("#60dbff")
const RED := Color("#ff715e")
const LAND := {
    ".": Color("#506945"), "f": Color("#294938"), "r": Color("#2b597d"),
    "b": Color("#976943"), "=": Color("#968462"), "#": Color("#414555"),
}

# 地形、环境、范围独立缓存，人物与光标单独刷新。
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
var actors: RefCounted
var scenery: RefCounted
var _floor := Layer.new(_draw_floor)
var _ranges := Layer.new(_highlights)
var _beat := Timer.new()
var _range_key: Array = []
var _terrain_key: Array = []
var _selected := -1
var _selected_at := 0.0
var _elapsed := 0.0
var _focus := OUT
var _focus_at := 0.0
var _preview: Array = []
var _shown := 0
var _effect := ""
var _effect_cell := OUT
var _effect_age := 0.0
var _last_step := 0
var _tracks: Array[Dictionary] = []
var _view: Dictionary = {}
var _art: RefCounted
var _hover := OUT
var _font := SystemFont.new()
var _duration := 0.0
var _phase := 0.0
var _walker := -1
var _path: Array = []
var _strike: Dictionary = {}
var _scrolling := false
var _scroll_goal := Vector2.ZERO
var _offset := Vector2.ZERO
var _observing := false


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
    add_child(_field)
    add_child(_floor)
    add_child(_ranges)


func _enter_tree() -> void:
    get_window().mouse_exited.connect(_leave)


func _ready() -> void:
    _font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei"])
    _font.font_weight = 700
    set_process(_duration > 0.0 or _scrolling)
    add_child(_beat)
    _beat.timeout.connect(_tick)
    _beat.start(1.0/15.0)


func _tick() -> void:
    if _view.is_empty() or not is_visible_in_tree():
        return
    if not _effect.is_empty():
        _effect_age += _beat.wait_time
        if _effect_age >= EFFECT_TIME:
            _effect = ""
        queue_redraw()
    if _view.get("reduced",false):
        return
    _elapsed += _beat.wait_time
    if _shown < _preview.size():
        _shown += 1
    if _shown == _preview.size() and _elapsed - maxf(_selected_at,_focus_at) >= 0.1199:
        _beat.wait_time = 1.0/15.0
    if scenery:
        _floor.queue_redraw()
    if _duration <= 0.0:
        queue_redraw()


func _exit_tree() -> void:
    get_window().mouse_exited.disconnect(_leave)


func feedback(cell: Vector2i, kind: String) -> void:
    if kind not in ["accept","cancel","blocked"] or not _inside(cell,_view.get("rows",[])):
        return
    _effect = kind
    _effect_cell = cell
    _effect_age = 0.0
    queue_redraw()


func _preview_route(path: Array, reduced: bool) -> void:
    # 鼠标沿路线滑动时，已经显示的公共前缀不再重播。
    if path != _preview:
        var shared := 0
        while shared < mini(_shown,path.size()) and path[shared] == _preview[shared]:
            shared += 1
        _preview = path.duplicate()
        _shown = mini(path.size(),maxi(2,shared))
    if reduced:
        _shown = path.size()


func refresh(view: Dictionary) -> void:
    if view.get("rows") != _view.get("rows") or view.get("bounds") != _view.get("bounds"):
        _stop_camera()
    elif _scrolling and view.get("reduced",false):
        _stop_camera()
        _place(_scroll_goal)
    _view = view
    if not view.is_empty():
        var flags: Dictionary = view.get("flags",{})
        var key := [view.rows.duplicate(),view.get("chapter",-1),flags.get("cart_steps",0),
            flags.get("cart_hp",3),view.get("route",""),flags.get("route","")]
        if key != _terrain_key:
            _terrain_key = key
            _field.queue_redraw()
            _tracks.clear()
        var areas := [view.moves,view.attacks,view.get("heat",view.get("danger",[])),
            view.get("pinned_moves",[]),view.get("extra_reach",[]),
            view.get("healing_cells",[]),Overlay.action_color(view)]
        if areas != _range_key:
            _range_key = areas.duplicate(true)
            _ranges.queue_redraw()
        var id: int = view.selected.get("id",-1)
        var changed := id != _selected
        if changed:
            _selected = id
            _selected_at = _elapsed
        var moved: bool = view.hover_cell != _focus
        if moved:
            _focus = view.hover_cell
            _focus_at = _elapsed
        _preview_route(view.path,view.get("reduced",false))
        if not view.get("reduced",false) and (changed or moved or _shown < _preview.size()):
            if _beat.is_inside_tree() and _beat.wait_time > 0.04:
                _beat.start(0.04)
        if view.get("reduced",false) or view.get("mode","") == "selected":
            _tracks.clear()
    else:
        _effect = ""
        _focus = OUT
        _preview_route([],true)
        _tracks.clear()
        _terrain_key.clear()
        _field.queue_redraw()
        _selected = -1
        _range_key.clear()
        _ranges.queue_redraw()
    _floor.queue_redraw()
    queue_redraw()


func set_art(art: RefCounted) -> void:
    _art = art
    _terrain_key.clear()
    refresh(_view)


func _cell(event: InputEventMouse) -> Vector2i:
    if _view.has("bounds") and not _view.bounds.has_point(event.position):
        return OUT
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
    _last_step = 0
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
    set_process(seconds > 0.0 or _scrolling)
    queue_redraw()


# 偏移相对于裁剪容器。保留小数积分，只将最终绘制位置对齐到像素。
func _limit(offset: Vector2, size: Vector2, dims: Vector2) -> Vector2:
    var limit := size - dims * TILE * scale
    for axis in 2:
        offset[axis] = limit[axis]*0.5 if limit[axis] >= 0 else clampf(offset[axis],limit[axis],0.0)
    return offset


func _stop_camera() -> void:
    _observing = false
    _scrolling = false
    set_process(_duration > 0.0)


func _place(offset: Vector2, resized: bool = false) -> void:
    _offset = offset
    if position != offset.round() or resized:
        position = offset.round()
        camera_changed.emit()


func camera_pan(offset: Vector2, bounds: Rect2, dims: Vector2) -> void:
    _stop_camera()
    _place(_limit(offset,bounds.size,dims))


func camera_zoom(level: int, anchor: Vector2, bounds: Rect2, dims: Vector2) -> void:
    if dims.x <= 0 or dims.y <= 0 or not bounds.has_area():
        return
    _stop_camera()
    var local := to_local(anchor)
    var fit := minf(bounds.size.x/dims.x,bounds.size.y/dims.y)/TILE
    var factor := fit if level <= 0 else floorf(fit)+mini(level,2)
    var resized := scale.x != factor
    scale = Vector2.ONE * factor
    _place(_limit(anchor-bounds.position-local*scale,bounds.size,dims),resized)


func camera_observe(axis: Vector2, delta: float) -> void:
    if axis.is_zero_approx() or delta <= 0 or not _view.has("bounds") or _view.rows.is_empty():
        return
    if not _observing:
        _stop_camera()
        _observing = true
        _offset = position
    var dims := Vector2(_view.rows[0].length(),_view.rows.size())
    var travel := axis.limit_length() * 9.0 * TILE * scale * delta
    _place(_limit(_offset-travel,_view.bounds.size,dims))


func camera_follow(cell: Vector2, reduced: bool = false) -> void:
    if not _view.has("bounds") or _view.rows.is_empty():
        return
    var dims := Vector2(_view.rows[0].length(),_view.rows.size())
    if not Rect2(Vector2.ZERO,dims).has_point(cell):
        return
    var size: Vector2 = _view.bounds.size
    var tile := scale * TILE
    var center := (cell+Vector2(0.5,0.5))*tile
    # 两格多的预滚区。跳格时先保证目标完整入画，再缓入安全区。
    var edge := (tile*2.25).min(size*0.32)
    var base := _scroll_goal if _scrolling else position
    _scroll_goal = _limit((base+center).clamp(edge,size-edge)-center,size,dims).round()
    if reduced or _view.get("reduced",false):
        _stop_camera()
        _place(_scroll_goal)
        return
    _observing = false
    if not _scrolling:
        _offset = position
    var margin := (tile*0.5).min(size*0.5)
    var safe := (_offset+center).clamp(margin,size-margin)-center
    _place(_limit(safe,size,dims))
    _scrolling = position != _scroll_goal
    set_process(_scrolling or _duration > 0.0)


func _process(delta: float) -> void:
    if _scrolling:
        _place(_offset.lerp(_scroll_goal,1.0-exp(-16.0*delta)))
        if position == _scroll_goal:
            _stop_camera()
    if _duration <= 0.0:
        return
    _phase += delta / _duration
    if _walker >= 0:
        var step := minf(1.0,_phase) * (_path.size()-1)
        var reached := floori(step)
        if walking_at.has_connections():
            var next := mini(reached+1,_path.size()-1)
            walking_at.emit(Vector2(_path[reached]).lerp(Vector2(_path[next]),step-reached))
        if reached > _last_step:
            _steps(reached)
    if _phase >= 1.0:
        _begin(0.0)
    else:
        queue_redraw()


func _steps(reached: int) -> void:
    for unit: Dictionary in _view.get("units",[]):
        if unit.id != _walker or unit.id in _view.get("hidden_ids",[]):
            continue
        while _last_step < reached:
            _last_step += 1
            var cell: Vector2i = _path[_last_step]
            if not _view.get("reduced",false) and not unit.get("flying",false) and _inside(cell,_view.rows):
                _tracks.append({"point":_center(cell)+Vector2(0,10),"time":_elapsed,
                    "tile":_view.rows[cell.y][cell.x],"dir":Vector2(cell-_path[_last_step-1])})
            footstep.emit(unit,cell)
        break


func _draw_tracks() -> void:
    while not _tracks.is_empty() and _elapsed - _tracks.front().time >= 0.48:
        _tracks.pop_front()
    for track: Dictionary in _tracks:
        var t: float = (_elapsed-track.time)/0.48
        var p: Vector2 = track.point
        if track.tile == "r":
            draw_set_transform(p,0,Vector2(1,0.45))
            draw_arc(Vector2.ZERO,4+12*t,0,TAU,20,Color(BLUE,1-t),2)
            draw_set_transform(Vector2.ZERO)
        elif track.tile in ["b","="]:
            var wood: bool = track.tile == "b"
            var tint := Color("#ffc678") if wood else Color("#edddc4")
            for side: int in [-1,1]:
                var chip := p + Vector2(side*(3+6*t),-sin(t*PI)*5)
                if wood:
                    draw_line(chip,chip+Vector2(side*3,-2),Color(tint,1-t),1.5)
                else:
                    draw_circle(chip,1.5+t*2,Color(tint,0.75*(1-t)))
            draw_line(p-track.dir*3,p+track.dir*2,Color(INK,0.65*(1-t)),3)
        else:
            var dir: Vector2 = track.dir
            var tint := Color("#add86d") if track.tile == "f" else Color("#ffdda0")
            for side: int in [-1,1]:
                var offset := dir.orthogonal()*side
                var sole := p + offset*3 + dir*side*2
                draw_line(sole,sole-dir*4,Color(INK,0.7*(1-t)),2)
                var mote := sole+offset*t*7-Vector2(0,sin(t*PI)*4)
                if track.tile == "f":
                    draw_line(mote,mote+offset.rotated(t*PI)*4,Color(tint,1-t),2)
                else:
                    draw_circle(mote,1.6-t,Color(tint,1-t))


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
    else:
        for y in rows.size():
            for x in rows[y].length():
                var box := Rect2(x * TILE, y * TILE, TILE, TILE)
                canvas.draw_rect(box, LAND[rows[y][x]])
    _draw_grid(canvas, rows)


func _draw_floor(canvas: Node2D) -> void:
    if scenery and not _view.is_empty():
        scenery.floor_fx(canvas,_view,_elapsed)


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
        canvas.draw_multiline(_grid, Color("#101b2b19"), -1)


func _face(delta: Vector2i, fallback: Vector2i) -> Vector2i:
    if delta == Vector2i.ZERO:
        return fallback
    if absi(delta.x) >= absi(delta.y):
        return Vector2i(signi(delta.x),0)
    return Vector2i(0,signi(delta.y))


func _rest(unit: Dictionary) -> void:
    var facing := Vector2i.RIGHT if unit.team == 0 else Vector2i.LEFT
    var pose := "idle"
    var reduced: bool = _view.get("reduced",false)
    var seed: int = unit.id * 379 % 997
    var phase := fposmod(_elapsed*(0.62+0.0002*seed)+seed/997.0,1.0)
    var cursor: Vector2i = _view.hover_cell
    if unit.id == _selected and not unit.acted:
        var age := _elapsed - _selected_at
        pose = "ready"
        var rate: float = READY_RATE.get(unit.get("kind",""),1.1)
        if unit.get("mounted",false):
            rate *= 1.2
        phase = fposmod(maxf(age-0.12,0.0)*rate,1.0)
        if age < 0.1199 and not reduced:
            pose = "start"
            phase = age/0.12
        var aim: Vector2i = _view.target.get("pos",cursor)
        if _view.target.is_empty() and _view.path.size() > 1:
            aim = _view.path[1]
        if aim != OUT and aim != unit.pos:
            facing = _face(aim-unit.pos,facing)
        else:
            var nearest := INF
            for other: Dictionary in _view.units:
                if other.hp <= 0 or other.team == unit.team or other.id in _view.get("hidden_ids",[]):
                    continue
                var distance: int = unit.pos.distance_squared_to(other.pos)
                if distance < nearest:
                    nearest = distance
                    facing = _face(other.pos-unit.pos,facing)
    elif unit.pos == cursor or unit.id == _view.target.get("id",-1):
        pose = "hover"
        if _selected >= 0:
            facing = _face(_view.selected.pos-unit.pos,facing)
    _unit(unit,_center(unit.pos),pose,0.0 if reduced else phase,facing)


func _draw() -> void:
    if _view.is_empty():
        return
    var reduced: bool = _view.get("reduced",false)
    var clock := 0.0 if reduced else _elapsed
    Overlay.route(self,_preview,_shown,_view)
    _draw_tracks()
    Overlay.cursor(self,_view,clock,1.0 if reduced else _elapsed-_focus_at)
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
                _rest(unit)
    var walker_cell := OUT
    if not walking.is_empty():
        var step := _phase * (_path.size() - 1)
        var i := mini(floori(step), _path.size() - 2)
        var point := _center(_path[i]).lerp(_center(_path[i + 1]), step - i)
        walker_cell = Vector2i((point/TILE).floor())
        var pose := "walk"
        var phase := fmod(step,1.0)
        if step < 0.32:
            pose = "start"
            phase = step/0.32
        elif step > _path.size()-1.32:
            pose = "stop"
            phase = 1.0-(_path.size()-1-step)/0.32
        _unit(walking,point,pose,phase,_face(_path[i+1]-_path[i],Vector2i.DOWN))
    if not source.is_empty() and not target.is_empty():
        _duel(source, target)
    elif not source.is_empty():
        _rest(source)
    elif not target.is_empty() and target.hp > 0:
        _rest(target)
    if scenery:
        var layer := _view.duplicate()
        layer.walker_cell = walker_cell
        scenery.foreground(self,layer,_elapsed)
    Overlay.badges(self,_view)
    Overlay.attack_target(self,_view,clock)
    if not _effect.is_empty():
        Overlay.response(self,_center(_effect_cell),_effect,0.0 if reduced else _effect_age/EFFECT_TIME)


func _highlights(canvas: Node2D) -> void:
    if not _view.is_empty():
        Overlay.ranges(canvas,_view)


func _unit(unit: Dictionary, point: Vector2, pose: String, phase: float, facing: Vector2i) -> void:
    var color := BLUE if unit.team == 0 else RED
    if not actors:
        draw_set_transform(point.round()+Vector2(0,10),0,Vector2(1,0.32))
        draw_circle(Vector2.ZERO,11 if unit.get("mounted",false) else 8,Color("#09142285"))
        draw_set_transform(Vector2.ZERO)
    if actors:
        var stance := point
        if pose == "ready":
            var reach := 1.5 if unit.get("kind","") in ["lance","fist"] else 0.8
            stance += Vector2(facing)*reach*(0.5-0.5*cos(TAU*phase))
        actors.draw(self,_art,unit,stance,pose,phase,facing,_view)
    elif _art:
        _art.draw_unit(self,unit,point,pose,phase)
    else:
        draw_circle(point,10,INK)
        draw_circle(point,8,color)
        draw_circle(point+Vector2(facing)*3,3,Color.WHITE)
    if pose in ["ready","start"] and unit.id == _selected and _view.get("mode","") != "busy":
        var pulse := 0.0 if _view.get("reduced",false) else sin(_elapsed*6)
        Overlay.halo_front(self,_center(unit.pos),pulse)
    if unit.hp < unit.max_hp or _view.get("show_bars",false):
        var bar := point.round()+Vector2(-10,13)
        draw_rect(Rect2(bar,Vector2(20,3)),INK)
        if unit.hp > 0:
            var width := maxi(1,roundi(18.0*unit.hp/unit.max_hp))
            draw_rect(Rect2(bar+Vector2.ONE,Vector2(width,1)),color)
    if unit.acted:
        var p := point + Vector2(11, -11)
        draw_circle(p, 5, INK)
        draw_polyline(PackedVector2Array([p + Vector2(-3, 0), p + Vector2(-1, 2), p + Vector2(3, -2)]), color, 2)
    if unit.team != 0 and unit.hp > 0 and unit.id in _view.get("pins",[]):
        Overlay.lock_badge(self,point+Vector2(-10,-10))


func _duel(source: Dictionary, target: Dictionary) -> void:
    var a := _center(source.pos)
    var b := _center(target.pos)
    var direction := a.direction_to(b)
    var impact := clampf((_phase - 0.24) / 0.76, 0, 1)
    var reduced: bool = _view.get("reduced",false)
    var lunge := 0.0 if reduced else sin(PI * minf(_phase / 0.52, 1))
    _unit(source, a + direction * lunge * 6, "attack", _phase, _face(target.pos-source.pos,Vector2i.RIGHT))
    var hit: bool = _strike.hit
    var crit: bool = hit and _strike.crit
    var recoil := direction * (5 if crit else 3) if hit else direction.orthogonal() * 6
    var point := b if reduced else b + recoil * sin(PI * sqrt(impact))
    _unit(target, point, "hurt" if hit and impact > 0 else "idle", impact, _face(source.pos-target.pos,Vector2i.LEFT))
    if impact <= 0:
        return
    if hit and impact < 0.45 and not reduced:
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
