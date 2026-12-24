extends RefCounted

const INK := Color("#101b2b")
const GOLD := Color("#ffda78")
const BLUE := Color("#70deff")
const RED := Color("#ff7561")
const GREEN := Color("#70f7af")
const VIOLET := Color("#d3a1ff")
const OUT := Vector2i(-1,-1)
const SIDES := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const CORNERS := [Vector2.ZERO, Vector2(32,0), Vector2(32,32), Vector2(0,32)]


static func action_color(view: Dictionary) -> Color:
    if view.get("healing",false):
        return GREEN
    return VIOLET if view.get("special",false) else RED


# 只提交朝外的边。共享顶点在非整数缩放时仍相接。
static func area(canvas: Node2D, cells: Array, fill: Color, edge: Color, exclude: Dictionary = {}) -> Dictionary:
    var region := {}
    for cell: Vector2i in cells:
        if not exclude.has(cell):
            region[cell] = true
    var lines := PackedVector2Array()
    for cell: Vector2i in region:
        var corner := Vector2(cell) * 32
        canvas.draw_rect(Rect2(corner,Vector2(32,32)),fill)
        for i in 4:
            if not region.has(cell + SIDES[i]) and not exclude.has(cell + SIDES[i]):
                lines.append(corner + CORNERS[i])
                lines.append(corner + CORNERS[(i+1)%4])
    if not lines.is_empty():
        canvas.draw_multiline(lines, Color(INK,0.44), 2.5)
        canvas.draw_multiline(lines, edge, 1.25)
    return region


static func ranges(canvas: Node2D, view: Dictionary) -> void:
    area(canvas, view.danger, Color("#e7305924"), Color("#ff829ac9"))
    var tint := action_color(view)
    var moves := area(canvas, view.moves, Color("#309eff40"), BLUE)
    var attacks := area(canvas, view.attacks, Color(tint,0.24), tint, moves)
    moves.merge(attacks)
    area(canvas, view.get("extra_reach",[]), Color(tint,0.12), Color(tint,0.76), moves)
    area(canvas, view.get("healing_cells",[]), Color(GREEN,0.19), GREEN)


static func route(canvas: Node2D, path: Array) -> void:
    if path.size() < 2:
        return
    var points := PackedVector2Array()
    for cell: Vector2i in path:
        points.append(Vector2(cell)*32 + Vector2(16,16))
    var direction := points[-2].direction_to(points[-1])
    var tip := points[-1] + direction*7
    points[-1] -= direction*2
    canvas.draw_polyline(points, INK, 5)
    canvas.draw_polyline(points, GOLD, 3)
    for margin: int in [2,0]:
        var base := tip - direction*(11+margin)
        var wing := direction.orthogonal()*(6+margin)
        canvas.draw_colored_polygon(PackedVector2Array([tip+direction*margin,base+wing,base-wing]), INK if margin else GOLD)


static func brackets(canvas: Node2D, cell: Vector2i, tint: Color, radius: float) -> void:
    var center := Vector2(cell)*32 + Vector2(16,16)
    for x: int in [-1,1]:
        for y: int in [-1,1]:
            var p := center + Vector2(x,y)*radius
            var lines := PackedVector2Array([p-Vector2(x*7,0),p,p-Vector2(0,y*7)])
            canvas.draw_polyline(lines, INK, 4)
            canvas.draw_polyline(lines, tint, 2)


static func cursor(canvas: Node2D, view: Dictionary, elapsed: float) -> void:
    var pulse := sin(elapsed*6)
    for point: Vector2i in view.get("projected_targets",[]):
        brackets(canvas,point,action_color(view),13+pulse)
    var cell: Vector2i = view.hover_cell
    var selected: Vector2i = view.selected.get("pos",OUT)
    var target: Vector2i = view.target.get("pos",OUT)
    var alert: bool = cell in view.danger or view.get("markers",{}).get(cell,"") == "民居"
    if selected != OUT and selected != cell and view.get("mode","") != "busy":
        brackets(canvas,selected,GOLD,13)
    if target != OUT:
        brackets(canvas,target,action_color(view),14+pulse)
    if cell == OUT:
        return
    var tint := BLUE
    if cell == selected or view.get("markers",{}).has(cell):
        tint = GOLD
    elif cell in view.attacks and cell not in view.moves:
        tint = action_color(view)
    elif view.get("hover",{}).get("team",0) == 1 or alert:
        tint = RED
    if cell != target:
        brackets(canvas,cell,tint,14+pulse)
    if alert:
        var p := Vector2(cell)*32 + Vector2(8,8+pulse)
        canvas.draw_circle(p,5,INK)
        canvas.draw_rect(Rect2(p-Vector2(1,3),Vector2(2,4)),RED)
        canvas.draw_rect(Rect2(p+Vector2(-1,2),Vector2(2,1)),GOLD)
