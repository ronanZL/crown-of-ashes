extends RefCounted

const Trial = preload("res://core/contracts/trial.gd")
const Extra = preload("res://assets/extra/atlas.gd")
const World = preload("res://assets/atlas_world/atlas.gd")
const Frontier = preload("res://assets/frontier/atlas.gd")
const Atlas = preload("res://assets/campaign/atlas.gd")
const FIELD: Texture2D = preload("res://assets/ford.png")
const ARMY: Texture2D = preload("res://assets/army.png")
const ROWS := {
    "prince": 0, "roland": 1, "elena": 2, "axe": 3,
    "lance": 4, "bow": 5, "sword": 6, "captain": 7, "fist": 8,
}
const SAMPLES := {".": Vector2(96, 0), "f": Vector2(0, 0), "r": Vector2(224, 0),
    "b": Vector2(224, 96), "=": Vector2(32, 96), "#": Vector2(32, 192)}


var chapter := -1
var route := ""


func draw_field(canvas: CanvasItem, rows: Array) -> void:
    var stage := World.field(rows,chapter,route) if chapter >= 5 else Atlas.field(rows)
    if chapter>=100:
        stage = Extra.field(rows,chapter)
    if not stage:
        stage = Frontier.field(rows)
    if stage:
        canvas.draw_texture(stage, Vector2.ZERO)
        return
    # The baked ford includes continuous verges and railings across cell boundaries.
    if rows == Trial.ROWS:
        canvas.draw_texture(FIELD, Vector2.ZERO)
        return
    for y in rows.size():
        for x in rows[y].length():
            var tile: Vector2 = SAMPLES.get(rows[y][x], Vector2(96, 0))
            canvas.draw_texture_rect_region(FIELD, Rect2(x * 32, y * 32, 32, 32),
                Rect2(tile, Vector2(32, 32)))


func draw_convoy(canvas: CanvasItem, view: Dictionary) -> void:
    if view.get("chapter",-1) != 3:
        return
    var step: int = view.flags.get("cart_steps",0)
    var intact: bool = view.flags.get("cart_hp",3) > 0
    if step == 0 and intact:
        return
    # 马车与雪道来自同一张原画。起点还原为邻格雪道，粮仓保留原有图标。
    var start := Vector2(Frontier.Maps.CART)*32.0
    var rect := Rect2(start,Vector2(32,32))
    canvas.draw_texture_rect_region(Frontier.NORTH,rect,Rect2(start+Vector2(32,0),rect.size))
    if intact and step < 15:
        canvas.draw_texture_rect_region(Frontier.NORTH,Rect2(start+Vector2(step*32,0),rect.size),rect)


func draw_unit(canvas: CanvasItem, unit: Dictionary, center: Vector2, pose: String, phase: float) -> void:
    var variants := {"courier":"horse","dune":"ostrich","grey":"wolf","hart":"deer",
        "granite":"rhino","cloud":"pegasus","ember":"wyvern","bronze_beak":"griffin"}
    if unit.get("mount","") in variants:
        unit = unit.duplicate()
        unit.mount = variants[unit.mount]
    if Extra.draw_rider(canvas,unit,center,pose,phase):
        return
    if unit.team == 0 and unit.get("id",-1) >= 41 and unit.get("temporary",false):
        var guard := unit.duplicate()
        guard.sprite = {"captain":"hero_06","lance":"hero_13","bow":"lia","sword":"hero_11","axe":"bruno"}.get(unit.sprite,unit.sprite)
        unit = guard
    if Frontier.draw_actor(canvas,unit,center,pose,phase):
        return
    if unit.sprite in Atlas.ROWS:
        Atlas.draw_recruit(canvas,unit,center,pose,phase)
        return
    var row: int = ROWS.get(unit.sprite, 0 if unit.team == 0 else 6)
    var t: float = clampf(phase, 0.0, 1.0)
    var frame: int
    match pose:
        "walk":
            frame = 2 + int(t * 4) % 4
        "attack":
            frame = 6 + mini(int(t * 4), 3)
        "hurt":
            frame = 10 if t < 0.6 else 11
        _:
            frame = int(t * 2) % 2
    canvas.draw_texture_rect_region(ARMY, Rect2(center.round() - Vector2(16, 16), Vector2(32, 32)),
        Rect2(frame * 32, row * 32, 32, 32))
