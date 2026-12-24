extends RefCounted

const DETAILS: Texture2D = preload("res://assets/scenery/details.png")
const Maps = preload("res://core/contracts/campaign_maps.gd")
const FIRES := [
    Vector2(16,48), Vector2(464,48), Vector2(43,145), Vector2(448,145),
    Vector2(20,239), Vector2(466,239), Vector2(115,367), Vector2(365,367),
    Vector2(176,111), Vector2(304,111), Vector2(208,238), Vector2(272,238),
]
const HALO := Rect2(224,32,32,32)
const SMOKE := Rect2(192,32,32,32)
const VILLAGE_FIRES := [Vector2(79,398), Vector2(527,110), Vector2(206,90)]
const OFF := Vector2i(-9,-9)


class Layout:
    var rows: Array
    var palace: bool
    var fires: Array = []
    var snow: bool
    var size: Vector2
    var water := PackedVector2Array()
    var trees := PackedVector2Array()
    var edges: Dictionary[Vector2i, Rect2] = {}


# Hold a copy of the rows so a bridge collapse in place invalidates the layout.
static var _cache: Array[Layout] = []


static func _snow(view: Dictionary) -> bool:
    var flags: Dictionary = view.get("flags", {})
    match view.get("chapter", -1):
        3, 107, 113:
            return true
        9:
            return view.get("route", flags.get("route9", "")) != "B"
        17, 18:
            return view.get("route", flags.get("route", "")) in ["", "A"]
    return false


static func _leaf_color(chapter: int) -> Color:
    match chapter:
        1, 2, 4, 6, 10, 104, 108:
            return Color("#8bb94b")
        14, 111:
            return Color("#a2ff65")
        7, 8, 12, 16, 102, 105, 106, 116:
            return Color("#78b6a6")
        5, 9, 103, 114:
            return Color("#62c598")
    return Color("#8db273")


# Spread the limited shimmer budget across the full height of ports and forests.
static func _sample(points: PackedVector2Array, limit: int) -> PackedVector2Array:
    if points.size() <= limit:
        return points
    var sample := PackedVector2Array()
    for i in limit:
        sample.append(points[floori(float(i) * points.size() / limit)])
    return sample


static func _layout(view: Dictionary) -> Layout:
    var rows: Array = view.rows
    var snow := _snow(view)
    var palace: bool = view.get("chapter", -1) == 0 and rows == Maps.PALACE
    for entry: Layout in _cache:
        if entry.palace == palace and entry.snow == snow and entry.rows == rows:
            return entry
    var data := Layout.new()
    data.rows = rows.duplicate()
    data.snow = snow
    data.palace = palace
    if palace:
        data.fires = FIRES
    elif rows == Maps.VILLAGE:
        data.fires = VILLAGE_FIRES
    data.size = Vector2(rows[0].length(), rows.size()) * 32
    for y in rows.size():
        var row: String = rows[y]
        for x in row.length():
            var cell := Vector2i(x,y)
            var seed_id := x * 17 + y * 31 + x * y * 3
            var point := Vector2(cell * 32)
            match row[x]:
                "r":
                    if seed_id % 3 != 1:
                        data.water.append(point + Vector2(6 + seed_id % 15, 6 + seed_id % 20))
                "f":
                    data.trees.append(point + Vector2(8 + seed_id % 16, 6 + seed_id % 15))
                    if y > 0 and (palace or (rows[y-1][x] != "f" and seed_id % 3 == 0)):
                        var crown := 2 if palace else (4 if snow else 3 + 2 * (seed_id % 2))
                        data.edges[cell] = Rect2(crown * 32,32,32,32)
                "#":
                    if palace and y > 0 and rows[y-1][x] != "#":
                        var column := (y == 3 or (y == 7 and x in [6,8]) or (y == 11 and x in [5,9]))
                        data.edges[cell] = Rect2(0 if column else 32,32,32,32)
    data.water = _sample(data.water,48)
    data.trees = _sample(data.trees,32)
    if _cache.size() == 4:
        _cache.pop_front()
    _cache.append(data)
    return data


static func floor_fx(canvas: CanvasItem, view: Dictionary, elapsed: float) -> void:
    if view.get("rows", []).is_empty():
        return
    var layout := _layout(view)
    var reduced: bool = view.get("reduced", false)
    var t := 0.0 if reduced else elapsed
    if not layout.fires.is_empty():
        for i in layout.fires.size():
            var p: Vector2 = layout.fires[i]
            var phase := t * 10.0 + i * 3.7
            var power := 0.64 + 0.15 * sin(phase) + 0.11 * sin(phase * 0.63)
            var glow_width := minf(35, minf(p.x,layout.size.x-p.x))
            canvas.draw_texture_rect_region(DETAILS, Rect2(p.x-glow_width,p.y-41,glow_width*2,70),
                    HALO, Color(1,1,1,power))
            var width := 20 if i >= 8 else 32
            if not layout.palace:
                width = 14 if i == 2 else 24
            width = mini(width, int(2 * minf(p.x,layout.size.x-p.x)))
            canvas.draw_texture_rect_region(DETAILS,
                    Rect2(p.x-width*0.5,p.y-width,width,width), Rect2(int(phase)%8*32,0,32,32))
    for i in layout.water.size():
        var p := layout.water[i]
        var wave := sin(t*2.6 + i*4.13)
        p.x += roundf(wave*3)
        canvas.draw_rect(Rect2(p,Vector2(7+roundf(wave*3),1)), Color(0.8,1,1,0.39+wave*0.31))
        canvas.draw_rect(Rect2(p+Vector2(5,2),Vector2(3,1)), Color(0.9,1,1,0.32-wave*0.24))
    for i in layout.trees.size():
        var p := layout.trees[i]
        var wind := sin(t*2.7 + i*5.53)
        p.x += roundf(wind*2)
        canvas.draw_rect(Rect2(p,Vector2(4,1)),Color(0.84,1,0.81,0.33+wind*0.22))


static func _protection(view: Dictionary) -> Dictionary:
    var protect := {}
    for unit: Dictionary in view.get("units", []):
        if unit.get("hp", 1) > 0 and unit.get("id",-1) not in view.get("hidden_ids", []):
            protect[unit.pos] = 0.27
    for cell: Vector2i in view.get("path", []):
        protect[cell] = 0.14
    protect[view.get("walker_cell", OFF)] = 0.14
    for key in ["selected", "target"]:
        var actor: Dictionary = view.get(key, {})
        if actor.has("pos"):
            protect[actor.pos] = 0.08
    protect[view.get("hover_cell", OFF)] = 0.08
    return protect


static func foreground(canvas: CanvasItem, view: Dictionary, elapsed: float) -> void:
    if view.get("rows", []).is_empty():
        return
    var layout := _layout(view)
    var reduced: bool = view.get("reduced", false)
    var t := 0.0 if reduced else elapsed
    if not layout.edges.is_empty():
        var protect := _protection(view)
        var leaf_color := _leaf_color(view.get("chapter",-1))
        for cell: Vector2i in layout.edges:
            var src := layout.edges[cell]
            var tree := src.position.x >= 64
            var dst := Vector2(cell*32) - Vector2(0, 12 if tree else 16)
            if tree:
                dst.y += roundf(sin(t*2.1 + cell.x*3 + cell.y))
            var alpha := minf(protect.get(cell,1.0), protect.get(cell+Vector2i.UP,1.0))
            var tint := leaf_color if tree and not layout.palace and not layout.snow else Color.WHITE
            canvas.draw_texture_rect_region(DETAILS, Rect2(dst,Vector2(32,32)), src, Color(tint,alpha))
    if reduced:
        return
    if not layout.fires.is_empty():
        for i in layout.fires.size():
            var p: Vector2 = layout.fires[i]
            var f := fmod(t * 0.56 + i * 0.398, 1.0)
            var smoke := Vector2(sin(t*3+i)*4 + f*9, -14-f*27)
            smoke.x = clampf(smoke.x,16-p.x,layout.size.x-16-p.x)
            canvas.draw_texture_rect_region(DETAILS, Rect2((p+smoke-Vector2(16,16)).round(),Vector2(32,32)),
                    SMOKE, Color(1,1,1,sin(f*PI)*0.56))
            for k in 2:
                var u := fmod(t*(0.9+k*0.3)+i*0.73+k*0.45,1.0)
                var spark := p + Vector2(sin(u*7+i)*5+u*7,-8-u*39)
                canvas.draw_rect(Rect2(spark.round(),Vector2(1,2)),Color(1,0.74,0.27,1-u*u))
    _wind(canvas, layout, t)


static func _wind(canvas: CanvasItem, layout: Layout, t: float) -> void:
    if layout.size.x <= 0:
        return
    var count := 76 if layout.snow else 16
    for i in count:
        var near := i % 3 == 0
        var velocity := Vector2(-31,26) if layout.snow else Vector2(6,-8)
        if near:
            velocity *= 1.7
        var p := Vector2(i*137, i*i*71) + velocity*t
        p.x += sin(i + t*1.5)*6
        p.y += sin(i*3 + t)*4
        p = p.posmodv(layout.size).floor()
        var color := Color("#edf9ff") if layout.snow else Color("#ffe390")
        color.a = (0.68 if layout.snow else 0.39) * (0.65+0.35*sin(t*2+i))
        if layout.snow and near:
            canvas.draw_line(p, p+Vector2(-4,2), Color(color, color.a*0.58), 1)
        canvas.draw_rect(Rect2(p, Vector2.ONE * (2 if near else 1)), color)
