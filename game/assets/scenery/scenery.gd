extends RefCounted

const Relief = preload("res://assets/scenery/relief.gd")
const DETAILS: Texture2D = preload("res://assets/scenery/details.png")
const WEATHER: Texture2D = preload("res://assets/scenery/weather.png")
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
    var relief := Relief.new()
    var rows: Array
    var route: String
    var chapter: int
    var burning: bool
    var banners := PackedVector2Array()
    var leaves := PackedVector2Array()
    var light := Color("#ffdc91")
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
    # Offset each stratum so regular river widths do not select a single lane.
    for i in limit:
        var offset := fmod(i*0.618,1.0)
        sample.append(points[floori((i+offset) * points.size() / limit)])
    return sample


static func _layout(view: Dictionary) -> Layout:
    var rows: Array = view.rows
    var snow := _snow(view)
    var chapter: int = view.get("chapter", -1)
    var flags: Dictionary = view.get("flags", {})
    var route: String = view.get("route",flags.get("route9" if chapter == 9 else "route",""))
    if route.is_empty():
        route = "A"
    var burning: bool = chapter == 13 and flags.get("archive_fire",0) > 0 and not flags.get("archive_safe",false)
    var palace: bool = chapter == 0 and rows == Maps.PALACE
    for entry: Layout in _cache:
        if entry.chapter == chapter and entry.route == route and entry.burning == burning and entry.snow == snow and entry.rows == rows:
            return entry
    var data := Layout.new()
    data.route = route
    data.chapter = chapter
    data.burning = burning
    if snow or chapter in [5,7,8,12,16,102,105,106,116]:
        data.light = Color("#a4daff")
    elif chapter in [14,111]:
        data.light = Color("#c7ff94")
    data.rows = rows.duplicate()
    data.snow = snow
    data.palace = palace
    data.relief.build(rows,chapter,palace,route)
    if palace:
        data.fires = FIRES
    elif rows == Maps.VILLAGE:
        data.fires = VILLAGE_FIRES
    elif burning and rows.size() > 7 and rows[7].length() > 10:
        data.fires = [Vector2(336,252)]
    data.size = Vector2(rows[0].length(), rows.size()) * 32
    # Houses, boulders and ramparts all use '#'. Only fortifications fly colors.
    var fortified := chapter in [4,6,18,115] or (chapter == 9 and snow)
    for y in rows.size():
        var row: String = rows[y]
        for x in row.length():
            var cell := Vector2i(x,y)
            var seed_id := x * 17 + y * 31 + x * y * 3
            var point := Vector2(cell * 32)
            match row[x]:
                "r":
                    data.water.append(point)
                "f":
                    data.trees.append(point + Vector2(8 + seed_id % 16, 6 + seed_id % 15))
                    if y > 0 and (palace or rows[y-1][x] != "f"):
                        var crown := 2 if palace else (4 if snow or chapter in [2,4,12] else 3 + 2 * (seed_id % 2))
                        data.edges[cell] = Rect2(crown * 32,32,32,32)
                "#":
                    if fortified and (y == 0 or rows[y-1][x] != "#") and (x == 0 or row[x-1] != "#"):
                        data.banners.append(point)
                    if palace and y > 0 and rows[y-1][x] != "#":
                        var column := (y == 3 or (y == 7 and x in [6,8]) or (y == 11 and x in [5,9]))
                        data.edges[cell] = Rect2(0 if column else 32,32,32,32)
    data.water = _sample(data.water,40)
    data.banners = _sample(data.banners,5)
    data.trees = _sample(data.trees,20)
    if not snow and not palace and chapter not in [5,13,15,19]:
        data.leaves = _sample(data.trees,9)
    if data.edges.size() > 32:
        var keys := data.edges.keys()
        var visible: Dictionary[Vector2i, Rect2] = {}
        for i in 32:
            var key: Vector2i = keys[floori(i * keys.size() / 32.0)]
            visible[key] = data.edges[key]
        data.edges = visible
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
    layout.relief.floor_fx(canvas)
    if not layout.fires.is_empty():
        for i in layout.fires.size():
            var p: Vector2 = layout.fires[i]
            var phase := t * 10.0 + i * 3.7
            var power := 0.67 + 0.08 * sin(phase) + 0.06 * sin(phase * 0.63)
            var glow_width := minf(35, minf(p.x,layout.size.x-p.x))
            canvas.draw_texture_rect_region(DETAILS, Rect2(p.x-glow_width,p.y-41,glow_width*2,70),
                    HALO, Color(1,1,1,power))
            # 火盆脚下的反光随火苗一起明灭。
            var radius := minf(31.0,glow_width)
            var patch := Rect2(p.x-radius,p.y-6,radius*2,18)
            if patch.end.y <= layout.size.y:
                canvas.draw_texture_rect_region(DETAILS,patch,HALO,Color(1,0.82,0.55,power))
            var width := 20 if i >= 8 else 32
            if not layout.palace:
                width = 14 if i == 2 else 24
            width = mini(width, int(2 * minf(p.x,layout.size.x-p.x)))
            canvas.draw_texture_rect_region(DETAILS,
                    Rect2(p.x-width*0.5,p.y-width,width,width), Rect2(int(phase)%8*32,0,32,32))
    var wave := int(t*4.0)
    for p: Vector2 in layout.water:
        var frame := (wave + int(p.x/16 - p.y/32)) & 7
        canvas.draw_texture_rect_region(WEATHER, Rect2(p,Vector2(32,32)),
                Rect2(frame*32,32,32,32),Color(1,1,1,0.69))
        if (int(p.y/32)+int(p.x/32)*3)%5 == 1:
            layout.relief.ripple(canvas,p,frame)
    for i in layout.banners.size():
        var frame := (int(t*7.0) + i*3) & 7
        canvas.draw_texture_rect_region(WEATHER, Rect2(layout.banners[i],Vector2(32,32)),
                Rect2(frame*32,0,32,32),Color(1,1,1,0.86))
    if not layout.palace and layout.size.x >= 96 and layout.size.y >= 96:
        var shafts := mini(5,layout.trees.size())
        for i in shafts:
            var anchor := layout.trees[floori(float(i)*layout.trees.size()/shafts)]
            var drift := Vector2(sin(t*0.7+i)*5,0)
            var pos := (anchor+drift-Vector2(48,48)).clamp(Vector2.ZERO,layout.size-Vector2(96,96))
            canvas.draw_texture_rect_region(WEATHER, Rect2(pos.round(),Vector2(96,96)),
                    Rect2(128,64,64,64), Color(layout.light,0.31))


static func _protection(view: Dictionary) -> Dictionary:
    var protect := {}
    for unit: Dictionary in view.get("units", []):
        if unit.get("hp", 1) > 0 and unit.get("id",-1) not in view.get("hidden_ids", []):
            protect[unit.pos] = 0.27
    for cell: Vector2i in view.get("path", []):
        protect[cell] = 0.14
    var walker: Vector2i = view.get("walker_cell", OFF)
    if walker.x >= 0 and walker.y >= 0:
        # 行人跨格时身体会同时占两格，提前让出相邻树冠。
        for dir: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
            protect[walker+dir] = minf(0.40,protect.get(walker+dir,1.0))
        protect[walker] = 0.14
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
    var protect := _protection(view)
    layout.relief.foreground(canvas,protect)
    if not layout.edges.is_empty():
        var leaf_color := _leaf_color(view.get("chapter",-1))
        for cell: Vector2i in layout.edges:
            var src := layout.edges[cell]
            var tree := src.position.x >= 64
            var dst := Vector2(cell*32) - Vector2(0, 12 if tree else 16)
            if tree:
                dst.y += roundf(sin(t*2.1 + cell.x*3 + cell.y))
            var above: float = protect.get(cell+Vector2i.UP,1.0)
            var alpha: float = protect.get(cell,1.0)
            if tree:
                above = minf(above,alpha)
            var tint := leaf_color if tree and not layout.palace and not layout.snow else Color.WHITE
            var cut := cell.y*32-dst.y
            if alpha != above:
                canvas.draw_texture_rect_region(DETAILS, Rect2(dst,Vector2(32,cut)),
                        Rect2(src.position,Vector2(32,cut)), Color(tint,above))
                src.position.y += cut
                src.size.y -= cut
                dst.y += cut
            canvas.draw_texture_rect_region(DETAILS, Rect2(dst,src.size), src, Color(tint,alpha))
    if reduced:
        return
    if not layout.fires.is_empty():
        for i in layout.fires.size():
            var p: Vector2 = layout.fires[i]
            var f := fmod(t * 0.56 + i * 0.398, 1.0)
            var smoke := Vector2(sin(t*3+i)*4 + f*9, -14-f*27)
            var center := (p+smoke).clamp(Vector2(16,16),layout.size-Vector2(16,16)).round()
            var fade := minf(_fade(protect,p),_fade(protect,center))
            canvas.draw_texture_rect_region(DETAILS, Rect2(center-Vector2(16,16),Vector2(32,32)),
                    SMOKE, Color(1,1,1,sin(f*PI)*0.48*fade))
            var u := fmod(t*0.9+i*0.73,1.0)
            var spark := p + Vector2(sin(u*7+i)*5+u*7,-8-u*39)
            canvas.draw_rect(Rect2(spark.round(),Vector2(1,2)),Color(1,0.74,0.27,(1-u*u)*fade))
    _wind(canvas, layout, t, protect)


static func _fade(protect: Dictionary, point: Vector2) -> float:
    return protect.get(Vector2i(point/32.0),1.0)


static func _wind(canvas: CanvasItem, layout: Layout, t: float, protect: Dictionary) -> void:
    if layout.size.x <= 0:
        return
    for i in layout.leaves.size():
        var phase := fmod(t*0.32 + i*0.618,1.0)
        var leaf := (layout.leaves[i]+Vector2(phase*22+sin(phase*9+i)*6,phase*41)).round()
        if leaf.x+8 > layout.size.x or leaf.y+8 > layout.size.y:
            continue
        var alpha := sin(phase*PI)*0.85*_fade(protect,leaf+Vector2(4,4))
        canvas.draw_texture_rect_region(WEATHER, Rect2(leaf,Vector2(8,8)),
                Rect2(((int(t*5)+i)&7)*8,64,8,8),Color(1,1,1,alpha))
    var count := 48 if layout.snow else (5 if layout.leaves.size() > 0 else 10)
    for i in count:
        var near := i % 3 == 0
        var velocity := Vector2(-31,26) if layout.snow else Vector2(6,-8)
        if near:
            velocity *= 1.7
        var p := Vector2(i*137, i*i*71) + velocity*t
        p.x += sin(i + t*1.5)*6
        p.y += sin(i*3 + t)*4
        p = p.posmodv(layout.size).floor()
        if p.x < 5 or p.y < 1 or p.x+3 > layout.size.x or p.y+7 > layout.size.y:
            continue
        var color := Color("#edf9ff") if layout.snow else layout.light
        color.a = (0.68 if layout.snow else 0.39) * (0.75+0.25*sin(t*2+i))*_fade(protect,p)
        if layout.snow and near:
            canvas.draw_texture_rect_region(WEATHER,Rect2(p-Vector2(5,1),Vector2(8,8)),
                    Rect2(64,64,8,8),color)
        else:
            canvas.draw_rect(Rect2(p, Vector2.ONE * (2 if near else 1)), color)
