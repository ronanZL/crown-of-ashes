extends RefCounted

# 以 Image 导入，拼接时不需要从 GPU 读回地形像素。
const TILES: Image = preload("res://assets/atlas_world/terrain.png")
const DUELS := [
    preload("res://assets/atlas_world/cells.png"),
    preload("res://assets/atlas_world/fort.png"),
    preload("res://assets/atlas_world/west.png"),
    preload("res://assets/atlas_world/ruins.png"),
    preload("res://assets/atlas_world/snow.png"),
    preload("res://assets/atlas_world/port.png"),
    preload("res://assets/atlas_world/elm.png"),
    preload("res://assets/atlas_world/ravine.png"),
    preload("res://assets/atlas_world/frontier.png"),
    preload("res://assets/atlas_world/archive.png"),
    preload("res://assets/atlas_world/grove.png"),
    preload("res://assets/atlas_world/founders.png"),
    preload("res://assets/atlas_world/council.png"),
    preload("res://assets/atlas_world/march.png"),
    preload("res://assets/atlas_world/rampart.png"),
    preload("res://assets/atlas_world/crown.png"),
    preload("res://assets/atlas_world/standard.png"),
    preload("res://assets/atlas_world/comrades.png"),
    preload("res://assets/atlas_world/dawn.png"),
    preload("res://assets/atlas_world/ring.png"),
    preload("res://assets/atlas_world/sanctuary.png"),
    preload("res://assets/atlas_world/covenant.png"),
    preload("res://assets/atlas_world/forgotten.png"),
    preload("res://assets/atlas_world/resonance.png"),
    preload("res://assets/atlas_world/balance.png"),
]
const DIRECTIONS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const CAPACITY := 8
static var _cache: Dictionary = {}


static func _theme(chapter: int, route: String) -> int:
    if chapter < 5 or chapter > 19 or route not in ["", "A", "B", "C", "S"]:
        return -1
    if chapter >= 17:
        # 四线依次占三行，空路线沿用默认 A。
        return 13 + 3 * "ABCS".find(route if route != "" else "A") + chapter - 17
    if chapter >= 11:
        return chapter - 4
    if route in ["C", "S"]:
        return -1
    if chapter == 10:
        return 6
    if chapter == 9 and route == "B":
        return 5
    return chapter - 5


static func backdrop(chapter: int, route: String = "") -> Texture2D:
    var theme := _theme(chapter, route)
    return DUELS[theme] if theme >= 0 else null


static func field(rows: Array, chapter: int, route: String = "") -> Texture2D:
    var theme := _theme(chapter, route)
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
    var image := Image.create_empty(width * 32, rows.size() * 32, false, TILES.get_format())
    for y in rows.size():
        for x in width:
            var source := _tile(rows, x, y) + Vector2i(0, 4 * theme)
            image.blit_rect(TILES, Rect2i(source * 32, Vector2i(32, 32)), Vector2i(x, y) * 32)
            # 四格同为道路时填平交点，避免宽路中央留下四段路肩。
            if x > 0 and y > 0 and rows[y].substr(x - 1, 2) == "==" \
                    and rows[y - 1].substr(x - 1, 2) == "==":
                var patch := Rect2i(10, (theme * 4 + 1) * 32 + 10, 12, 12)
                image.blit_rect(TILES, patch, Vector2i(x, y) * 32 - Vector2i(6, 6))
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
