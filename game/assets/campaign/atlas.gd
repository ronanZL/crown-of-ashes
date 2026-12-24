extends RefCounted

const Maps = preload("res://core/contracts/campaign_maps.gd")
const PALACE: Texture2D = preload("res://assets/campaign/palace.png")
const VILLAGE: Texture2D = preload("res://assets/campaign/village.png")
const RECRUITS: Texture2D = preload("res://assets/campaign/recruits.png")
const ROWS := {"bruno": 0, "lia": 1}


static func field(rows: Array) -> Texture2D:
    if rows == Maps.PALACE:
        return PALACE
    if rows == Maps.VILLAGE:
        return VILLAGE
    return null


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


static func draw_recruit(canvas: CanvasItem, unit: Dictionary, center: Vector2,
        pose: String, phase: float) -> void:
    var row: int = ROWS.get(unit.get("sprite", ""), -1)
    if row < 0:
        return
    var frame: int = _frame(pose, phase)
    canvas.draw_texture_rect_region(RECRUITS, Rect2(center.round() - Vector2(16, 16), Vector2(32, 32)),
        Rect2(frame * 32, row * 32, 32, 32))
