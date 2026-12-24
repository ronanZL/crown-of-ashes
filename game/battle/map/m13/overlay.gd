extends RefCounted

const Movement = preload("res://core/contracts/movement.gd")
const HEAT := [Color("#b23bd241"),Color("#d5279762"),Color("#cc105981")]
const HOT := [Color("#e39fff"),Color("#ff85ce"),Color("#ff527e")]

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
        if fill.a > 0.0:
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
    var cells: Array[Vector2i] = []
    var hatches := [PackedVector2Array(),PackedVector2Array(),PackedVector2Array()]
    var heat: Dictionary = view.get("heat",{})
    var danger: Array = heat.keys() if view.has("heat") else view.get("danger",[])
    for cell: Vector2i in danger:
        var level := mini(heat.get(cell,1),3)
        if level <= 0:
            continue
        cells.append(cell)
        var corner := Vector2(cell)*32
        canvas.draw_rect(Rect2(corner,Vector2(32,32)),HEAT[level-1])
        # 危险程度同时编码为一、二、三道斜纹，移动底色重叠时仍能辨认。
        var lines: PackedVector2Array = hatches[level-1]
        for i in level:
            var p := corner+Vector2(4+i*4,28)
            lines.append(p)
            lines.append(p+Vector2(3,-5))
    area(canvas,cells,Color.TRANSPARENT,Color("#f47acb"))
    area(canvas,view.get("pinned_moves",[]),Color("#a858e035"),VIOLET)
    var tint := action_color(view)
    var moves := area(canvas, view.moves, Color("#61caff40"), BLUE)
    var attacks := area(canvas, view.attacks, Color(tint,0.18), tint, moves)
    # 攻击和移动相邻时保留朝内的红边，不覆盖移动边界。
    var rim := PackedVector2Array()
    for cell: Vector2i in attacks:
        for i in 4:
            if attacks.has(cell+SIDES[i]):
                continue
            var offset := Vector2(cell)*32-Vector2(SIDES[i])*2
            rim.append(offset+CORNERS[i])
            rim.append(offset+CORNERS[(i+1)%4])
    if not rim.is_empty():
        canvas.draw_multiline(rim,tint,1.5)
    moves.merge(attacks)
    area(canvas, view.get("extra_reach",[]), Color(tint,0.12), Color(tint,0.76), moves)
    var healing: Array = view.get("healing_cells",[])
    area(canvas,healing,Color(GREEN,0.28),GREEN)
    for i in 3:
        var lines: PackedVector2Array = hatches[i]
        if not lines.is_empty():
            canvas.draw_multiline(lines,Color(INK,0.75),3)
            canvas.draw_multiline(lines,HOT[i],1.5)


static func route(canvas: Node2D, path: Array, shown: int = -1, view: Dictionary = {}) -> void:
    var count := path.size() if shown < 0 else mini(shown,path.size())
    var points := PackedVector2Array()
    for i in count:
        points.append(Vector2(path[i])*32 + Vector2(16,16))
    if count >= 2:
        canvas.draw_polyline(points, INK, 6)
        canvas.draw_polyline(points, GOLD, 3)
        for i in range(1,count):
            var direction := points[i-1].direction_to(points[i])
            if i == count-1:
                _arrow(canvas,points[i]+direction*7,direction)
            else:
                var next := points[i].direction_to(points[i+1])
                _arrow(canvas,points[i]+next*15,next,0.72 if next != direction else 0.55)
            if view.has("rows") and not view.selected.is_empty():
                var cell: Vector2i = path[i]
                var extra := Movement.cost(view.selected,view.rows[cell.y][cell.x])-1
                if extra > 0:
                    var side := 9 if i+1 < count and points[i+1].y < points[i].y else -9
                    _cost(canvas,points[i]+Vector2(9,side),extra)
    var waypoint: Vector2i = view.get("waypoint",OUT)
    if waypoint != OUT:
        var p := Vector2(waypoint)*32 + Vector2(16,16)
        canvas.draw_circle(p,6,INK)
        canvas.draw_circle(p,4,GREEN)
        canvas.draw_circle(p,2,INK)


static func _cost(canvas: Node2D, p: Vector2, extra: int) -> void:
    canvas.draw_rect(Rect2(p-Vector2(6,5),Vector2(12,10)),INK)
    canvas.draw_line(p+Vector2(-5,0),p+Vector2(-1,0),GOLD,1.5)
    canvas.draw_line(p+Vector2(-3,-2),p+Vector2(-3,2),GOLD,1.5)
    if extra == 1:
        canvas.draw_line(p+Vector2(2,-3),p+Vector2(2,3),GOLD,2)
    else:
        canvas.draw_polyline(PackedVector2Array([p+Vector2(0,-3),p+Vector2(4,-3),
            p+Vector2(4,0),p,p+Vector2(0,3),p+Vector2(4,3)]),GOLD,1.5)


static func _arrow(canvas: Node2D, tip: Vector2, direction: Vector2, scale: float = 1.0) -> void:
    if direction == Vector2.ZERO:
        return
    for margin: int in [2,0]:
        var base := tip - direction*(11*scale+margin)
        var wing := direction.orthogonal()*(6*scale+margin)
        canvas.draw_colored_polygon(PackedVector2Array([tip+direction*margin,base+wing,base-wing]), INK if margin else GOLD)


static func brackets(canvas: Node2D, cell: Vector2i, tint: Color, radius: float) -> void:
    var center := Vector2(cell)*32 + Vector2(16,16)
    for x: int in [-1,1]:
        for y: int in [-1,1]:
            var p := center + Vector2(x,y)*roundf(radius)
            var lines := PackedVector2Array([p-Vector2(x*7,0),p,p-Vector2(0,y*7)])
            canvas.draw_polyline(lines, INK, 4)
            canvas.draw_polyline(lines, tint, 2)
            canvas.draw_rect(Rect2(p-Vector2.ONE,Vector2(2,2)),Color("#fff6da"))


static func threat(view: Dictionary, cell: Vector2i) -> int:
    if view.has("heat"):
        return clampi(view.heat.get(cell,0),0,3)
    return int(cell in view.get("danger",[]))


# 前半圈置于角色脚部之上、血条之下，避免坐骑遮住整圈。
static func halo_front(canvas: Node2D, point: Vector2, pulse: float) -> void:
    canvas.draw_set_transform(point+Vector2(0,7),0,Vector2(1,0.32))
    canvas.draw_arc(Vector2.ZERO,13+pulse,0,PI,20,INK,4)
    canvas.draw_arc(Vector2.ZERO,13+pulse,0,PI,20,GOLD,2)
    canvas.draw_set_transform(Vector2.ZERO)


static func cursor(canvas: Node2D, view: Dictionary, elapsed: float, age: float = 1.0) -> void:
    var pulse := sin(elapsed*6)
    for point: Vector2i in view.get("projected_targets",[]):
        brackets(canvas,point,action_color(view),13+pulse)
    var cell: Vector2i = view.hover_cell
    var selected: Vector2i = view.selected.get("pos",OUT)
    var target: Vector2i = view.target.get("pos",OUT)
    var level := threat(view,cell)
    var alert: bool = level > 0 or view.get("markers",{}).get(cell,"") == "民居"
    var radius := 13.5+pulse+3.5*(1.0-smoothstep(0.0,0.14,age))
    if selected != OUT and view.get("mode","") != "busy":
        canvas.draw_set_transform(Vector2(selected)*32+Vector2(16,23),0,Vector2(1,0.32))
        canvas.draw_circle(Vector2.ZERO,13,Color(GOLD,0.23))
        canvas.draw_arc(Vector2.ZERO,13+pulse,PI,TAU,20,GOLD,2)
        canvas.draw_set_transform(Vector2.ZERO)
        if selected != cell:
            brackets(canvas,selected,GOLD,13)
    if target != OUT:
        brackets(canvas,target,action_color(view),radius if target == cell else 14+pulse)
    if cell == OUT:
        return
    var tint := BLUE
    if cell == selected or view.get("markers",{}).has(cell):
        tint = GOLD
    elif cell in view.get("healing_cells",[]):
        tint = GREEN
    elif cell in view.attacks and cell not in view.moves:
        tint = action_color(view)
    elif view.get("hover",{}).get("team",0) == 1 or alert:
        tint = RED
    if level > 0:
        tint = HOT[level-1]
    if cell != target:
        brackets(canvas,cell,tint,radius)
    if alert and cell != _lethal_landing(view) and cell not in view.get("lethal_cells",[]):
        var p := Vector2(cell)*32 + Vector2(8,8+pulse)
        canvas.draw_circle(p,5,INK)
        canvas.draw_rect(Rect2(p-Vector2(1,3),Vector2(2,4)),RED)
        canvas.draw_rect(Rect2(p+Vector2(-1,2),Vector2(2,1)),GOLD)


# 最后绘制，避免坐骑、血条和前景遮挡当前攻击对象。
static func attack_target(canvas: Node2D, view: Dictionary, elapsed: float) -> void:
    var cell: Vector2i = view.target.get("pos",OUT)
    if view.get("mode","") in ["selected","moved"] and view.get("hover",{}).get("team",-1)==1 and view.hover_cell in view.attacks:
        cell = view.hover_cell
    elif view.get("mode","")!="preview":
        return
    if cell==OUT:
        return
    var center := Vector2(cell)*32+Vector2(16,16)
    var ivory := Color("fffbd6")
    for corner: Vector2 in CORNERS:
        var p := center+corner-Vector2(16,16)
        var toward := (center-p).sign()
        var points := PackedVector2Array([p+Vector2(toward.x*10,0),p,p+Vector2(0,toward.y*10)])
        canvas.draw_polyline(points,INK,5.0)
        canvas.draw_polyline(points,Color("ff513b"),3.0)
        canvas.draw_polyline(points,ivory,1.4)
    var tip := center-Vector2(0,18+sin(elapsed*6)*1.5)
    if view.get("board_pos",Vector2.ZERO).y+cell.y*view.get("tile_size",32)<30:
        tip = center+Vector2(0,18)
    var dir := signf(tip.y-center.y)
    for i in 3:
        var w := 9.0-i*2
        var v := tip+Vector2(0,dir*i*1.5)
        canvas.draw_colored_polygon(PackedVector2Array([v,v+Vector2(-w,dir*w),v+Vector2(w,dir*w)]),[INK,ivory,Color("ff3828")][i])


static func lock_badge(canvas: Node2D, p: Vector2) -> void:
    canvas.draw_circle(p,6,INK)
    canvas.draw_arc(p+Vector2(0,-1),2.5,PI,TAU,10,VIOLET,1.5)
    canvas.draw_rect(Rect2(p+Vector2(-3.5,-1),Vector2(7,5)),VIOLET)
    canvas.draw_circle(p+Vector2(0,1),1,INK)


# 风险来自情报层；威胁人数本身不代表致命。放在左下角，避开锁标和已行动标记。
static func _lethal_landing(view: Dictionary) -> Vector2i:
    if not view.get("risk",{}).get("lethal",false):
        return OUT
    return view.path.back() if not view.path.is_empty() else view.selected.get("pos",OUT)


static func badges(canvas: Node2D, view: Dictionary) -> void:
    for cell: Vector2i in view.get("healing_cells",[]):
        var p := Vector2(cell)*32+Vector2(5,5)
        canvas.draw_rect(Rect2(p-Vector2(4,4),Vector2(8,8)),INK)
        canvas.draw_rect(Rect2(p-Vector2(3,1),Vector2(6,2)),GREEN)
        canvas.draw_rect(Rect2(p-Vector2(1,3),Vector2(2,6)),GREEN)
    var cells: Array = view.get("lethal_cells",[])
    var landing := _lethal_landing(view)
    if landing != OUT and landing not in cells:
        cells = cells.duplicate()
        cells.append(landing)
    for cell: Vector2i in cells:
        var p := Vector2(cell)*32+Vector2(6,23)
        canvas.draw_rect(Rect2(p-Vector2(6,6),Vector2(12,12)),INK)
        canvas.draw_rect(Rect2(p-Vector2(5,5),Vector2(10,10)),Color("#ca1248"))
        canvas.draw_rect(Rect2(p-Vector2(3,3),Vector2(6,5)),Color.WHITE)
        canvas.draw_rect(Rect2(p+Vector2(-2,2),Vector2(4,1)),Color.WHITE)
        for x: int in [-2,1]:
            canvas.draw_rect(Rect2(p+Vector2(x,-1),Vector2(1,2)),INK)


static func response(canvas: Node2D, p: Vector2, kind: String, t: float) -> void:
    var tint := GREEN if kind == "accept" else (BLUE if kind == "cancel" else RED)
    var alpha := 1.0-smoothstep(0.5,1.0,t)
    p += Vector2(9,7)
    var radius := 6.0 + 1.5*sin(t*PI)
    if kind == "blocked":
        p.x -= absf(sin(t*TAU*2))*2
    canvas.draw_circle(p,7,Color(INK,0.9*alpha))
    canvas.draw_arc(p,radius,0,TAU,24,Color(tint,alpha),2)
    tint.a = alpha
    match kind:
        "accept":
            canvas.draw_polyline(PackedVector2Array([p+Vector2(-4,0),p+Vector2(-1,3),p+Vector2(4,-3)]),tint,2)
        "cancel":
            canvas.draw_line(p-Vector2(4,0),p+Vector2(4,0),tint,2)
        "blocked":
            for side: int in [-1,1]:
                var d := Vector2(3,3*side)
                canvas.draw_line(p-d,p+d,tint,2)
