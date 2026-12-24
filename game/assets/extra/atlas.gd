extends RefCounted

const TERRAIN: Image = preload("res://assets/extra/terrain.png")
const RIDERS: Texture2D = preload("res://assets/extra/riders.png")
const STAGES := [
    preload("res://assets/extra/vengeance.png"),
    preload("res://assets/extra/evidence.png"),
    preload("res://assets/extra/tomb.png"),
    preload("res://assets/extra/village.png"),
    preload("res://assets/extra/ward.png"),
    preload("res://assets/extra/workshop.png"),
    preload("res://assets/extra/summit.png"),
    preload("res://assets/extra/convoy.png"),
    preload("res://assets/extra/woodland.png"),
    preload("res://assets/extra/crossing.png"),
    preload("res://assets/extra/blizzard.png"),
    preload("res://assets/extra/harbor.png"),
    preload("res://assets/extra/siege.png"),
    preload("res://assets/extra/relic.png"),
]
const MOUNTS := {
    "horse": 0, "charger": 0, "ostrich": 1, "redwing": 1,
    "wolf": 2, "snowwolf": 2, "deer": 3, "stag": 3,
    "rhino": 4, "horn": 4, "pegasus": 5, "sky": 5,
    "wyvern": 6, "drake": 6, "griffin": 7, "talon": 7,
}
const KINDS := ["sword", "lance", "axe", "bow", "fist", "magic", "staff", "dragon"]
const FIRST := ["prince", "roland", "elena", "bruno", "lia"]
const DIRECTIONS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const CAPACITY := 8
static var _cache: Dictionary = {}


static func _theme(chapter: int) -> int:
    if chapter >= 101 and chapter <= 108:
        return chapter - 101
    if chapter >= 111 and chapter <= 116:
        return chapter - 111 + 8
    return -1


static func backdrop(chapter: int) -> Texture2D:
    var theme := _theme(chapter)
    return STAGES[theme] if theme >= 0 else null


static func field(rows: Array, chapter: int) -> Texture2D:
    var theme := _theme(chapter)
    if theme < 0 or rows.is_empty() or not rows[0] is String:
        return null
    var width: int = rows[0].length()
    if width == 0:
        return null
    for row: Variant in rows:
        if not row is String or row.length() != width or row.contains("\n"):
            return null
    # 用行内容而非数组引用索引，事件原地改图与回溯均可重用历史纹理。
    var key := str(theme) + "\n" + "\n".join(rows)
    var texture: Texture2D = _cache.get(key)
    if texture != null:
        _cache.erase(key)
        _cache[key] = texture
        return texture
    for row: String in rows:
        for symbol: String in row:
            if symbol not in ".f#=rb":
                return null
    var image := Image.create_empty(width * 32, rows.size() * 32, false, TERRAIN.get_format())
    for y in rows.size():
        for x in width:
            var source := _tile(rows, x, y) + Vector2i(0, 4 * theme)
            image.blit_rect(TERRAIN, Rect2i(source * 32, Vector2i(32, 32)), Vector2i(x, y) * 32)
            # 四格同为道路时填平交点，避免宽路中央留下四段路肩。
            if x > 0 and y > 0 and rows[y].substr(x - 1, 2) == "==" \
                    and rows[y - 1].substr(x - 1, 2) == "==":
                var patch := Rect2i(10, (theme * 4 + 1) * 32 + 10, 12, 12)
                image.blit_rect(TERRAIN, patch, Vector2i(x, y) * 32 - Vector2i(6, 6))
    texture = ImageTexture.create_from_image(image)
    if _cache.size() >= CAPACITY:
        _cache.erase(_cache.keys()[0])
    _cache[key] = texture
    return texture


static func _tile(rows: Array, x: int, y: int) -> Vector2i:
    var symbol: String = rows[y][x]
    var seed_value: int = (x * 37 + y * 71 + x * y * 13) ^ (y * 19 + x * x * 3 >> 2)
    match symbol:
        ".": return Vector2i(seed_value % 4, 0)
        "f": return Vector2i(4 + seed_value % 4, 0)
        "#": return Vector2i(8 + seed_value % 8, 0)
    var mask := 0
    var dry := 0
    var bank := 0
    for i in 4:
        var p: Vector2i = Vector2i(x, y) + DIRECTIONS[i]
        if p.y < 0 or p.y >= rows.size() or p.x < 0 or p.x >= rows[y].length():
            continue
        var other: String = rows[p.y][p.x]
        if other in "=b":
            mask |= 1 << i
        if other in ".f":
            dry |= 1 << i
        if other not in "rb":
            bank |= 1 << i
    if symbol == "r":
        return Vector2i(bank, 2)
    if symbol == "=":
        return Vector2i(mask, 1)
    # 无引道时沿两岸铺板。单向引道优先延伸至正对的可通行岸边。
    if mask == 0:
        mask = dry
    elif mask in [1, 2, 4, 8]:
        mask |= dry & ((mask << 2 | mask >> 2) & 15)
    return Vector2i(mask, 3)


static func _frame(pose: String, phase: float) -> int:
    var t := clampf(phase, 0.0, 1.0)
    match pose:
        "walk": return 2 + int(t * 4) % 4
        "attack": return 6 + mini(int(t * 4), 3)
        "hurt": return 10 if t < 0.6 else 11
        _: return int(t * 2) % 2


static func _uniform(unit: Dictionary, enemy: bool) -> int:
    var sprite: String = unit.get("sprite", "")
    if sprite in FIRST:
        return FIRST.find(sprite)
    if sprite.begins_with("hero_"):
        var hero := sprite.trim_prefix("hero_").to_int()
        if hero >= 1 and hero <= 34:
            return hero - 1
    var id: int = unit.get("id", 0)
    if id >= 1 and id <= 34:
        return id - 1
    return 35 if enemy else 34


static func draw_rider(canvas: CanvasItem, unit: Dictionary, center: Vector2,
        pose: String, phase: float) -> bool:
    var mount: Variant = unit.get("mount", "")
    if not mount is String or not MOUNTS.has(mount):
        return false
    var kind := KINDS.find(unit.get("kind", "lance"))
    var frame := _frame(pose, phase)
    var enemy: bool = unit.get("team", 0) != 0
    var dest := Rect2(center.round() - Vector2(24, 22), Vector2(-48 if enemy else 48, 40))
    # 坐骑、骑手、武器以同一手腕与马鞍锚点分层，保留外部画布变换。
    var beast: int = MOUNTS[mount]
    for row: int in [beast, 8 + _uniform(unit, enemy), 44 + (kind if kind >= 0 else 1)]:
        canvas.draw_texture_rect_region(RIDERS, dest, Rect2(frame * 48, row * 40, 48, 40))
    return true
