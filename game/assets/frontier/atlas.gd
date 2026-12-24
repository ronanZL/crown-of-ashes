extends RefCounted

const Maps = preload("res://core/contracts/frontier.gd")
const BRIDGE: Texture2D = preload("res://assets/frontier/bridge.png")
const BROKEN: Texture2D = preload("res://assets/frontier/broken.png")
const NORTH: Texture2D = preload("res://assets/frontier/north.png")
const KEEP: Texture2D = preload("res://assets/frontier/keep.png")
const COMPANY: Texture2D = preload("res://assets/frontier/company.png")
const DUELS := [
    preload("res://assets/frontier/duel_2.png"),
    preload("res://assets/frontier/duel_3.png"),
    preload("res://assets/frontier/duel_4.png"),
]


static func field(rows: Array) -> Texture2D:
    if rows == Maps.BRIDGE:
        return BRIDGE
    if rows == Maps.NORTH:
        return NORTH
    if rows == Maps.KEEP:
        return KEEP
    var broken: Array = Maps.rows(2)
    broken[Maps.CROSSING.y] = broken[Maps.CROSSING.y].replace("bb", "rr")
    return BROKEN if rows == broken else null


static func backdrop(index: int) -> Texture2D:
    return DUELS[index - 2] if index >= 2 and index <= 4 else null


static func _frame(pose: String, phase: float) -> int:
    var t: float = clampf(phase, 0.0, 1.0)
    match pose:
        "walk":
            return 2 + int(t * 4) % 4
        "attack":
            return 6 + mini(int(t * 4), 3)
        "hurt":
            return 10 if t < 0.6 else 11
        _:
            return int(t * 2) % 2


static func draw_actor(canvas: CanvasItem, unit: Dictionary, center: Vector2,
        pose: String, phase: float) -> bool:
    var key: String = unit.get("sprite", "")
    if key.length() != 7 or not key.begins_with("hero_"):
        return false
    var id: int = key.right(2).to_int()
    if id < 6 or id > 34 or key != "hero_%02d" % id:
        return false
    # 透明留边容纳突刺与翼尖，脚底仍与旧图集对齐在中心下方 11 像素。
    var width: int = 48 if unit.get("team", 0) == 0 else -48
    var dest := Rect2(center.round() - Vector2(24, 22), Vector2(width, 40))
    var source := Rect2(_frame(pose, phase) * 48, (id - 6) * 40, 48, 40)
    canvas.draw_texture_rect_region(COMPANY, dest, source)
    return true
