extends RefCounted

const Parts: Texture2D = preload("res://assets/vanguard/parts.png")
const Extra = preload("res://assets/extra/atlas.gd")
const ENEMIES := ["axe", "lance", "bow", "sword", "captain", "fist", "magic", "staff"]
const GUARDS := [3, 12, 4, 10, 5, 13, 6, 9]
const MOUNTS := {"courier":0, "dune":1, "grey":2, "hart":3, "granite":4,
    "cloud":5, "ember":6, "bronze_beak":7}
const NATURAL := {2:8, 3:9, 6:0, 15:7, 16:1, 19:3, 21:6, 22:4, 23:0, 25:6, 30:2, 31:5}
const FIRES := [Vector2(48,144), Vector2(432,144), Vector2(176,144), Vector2(304,144),
    Vector2(176,224), Vector2(304,224), Vector2(176,16), Vector2(304,16),
    Vector2(48,16), Vector2(432,16), Vector2(176,352), Vector2(304,352)]


static func _identity(unit: Dictionary) -> int:
    var key: String = unit.get("sprite", "")
    var first := Extra.FIRST.find(key)
    if first >= 0:
        return first
    if key.begins_with("hero_"):
        return clampi(key.right(2).to_int(), 1, 34) - 1
    var role := ENEMIES.find(key)
    if role < 0:
        role = maxi(0, ENEMIES.find(unit.get("kind", "sword")))
    return 34 + role if unit.get("team", 0) != 0 else GUARDS[role]


static func _mount(unit: Dictionary, hero: int) -> int:
    var key: String = unit.get("mount", "")
    if MOUNTS.has(key):
        return MOUNTS[key]
    if Extra.MOUNTS.has(key):
        return Extra.MOUNTS[key]
    if unit.get("flying", false):
        return NATURAL.get(hero + 1, 5) if hero + 1 in [15,21,25,31] else 5
    if unit.get("mounted", false):
        return NATURAL.get(hero + 1, 0)
    return -1


static func _light(chapter: int, center: Vector2, phase: float) -> Color:
    if chapter == 0:
        var distance := 104.0
        for fire: Vector2 in FIRES:
            distance = minf(distance, center.distance_to(fire))
        var heat := (1.0 - distance / 104.0) * (0.87 + 0.13 * sin(phase * TAU * 2.0 + center.y))
        return Color(0.91, 0.91, 1.02).lerp(Color(1.33, 1.01, 0.75), heat)
    if chapter in [3,9,18,107]:
        return Color(0.93, 1.0, 1.09)
    if chapter in [5,6,15,19]:
        return Color(0.95,0.93,1.04)
    return Color(1.03, 1.0, 0.96)


static func _part(canvas: CanvasItem, at: Vector2, col: int, row: int, flip: bool, tint: Color) -> void:
    var pos := at - Vector2(23 if flip else 24, 20)
    canvas.draw_texture_rect_region(Parts, Rect2(pos, Vector2(-48 if flip else 48, 40)),
        Rect2(col * 48, row * 40, 48, 40), tint)


static func draw(canvas: CanvasItem, _art: RefCounted, unit: Dictionary, center: Vector2,
        pose: String, phase: float, facing: Vector2i, view: Dictionary) -> void:
    var hero := _identity(unit)
    var beast := _mount(unit, hero)
    var riding := beast >= 0
    var kind := maxi(0, Extra.KINDS.find(unit.get("kind", "sword")))
    var flip := facing.x < 0
    var sign_x := -1 if flip else 1
    var mode := 1 if facing.x != 0 else (2 if facing.y < 0 else 0)
    var t := clampf(phase, 0.0, 1.0)
    var foot := center.round() + Vector2(0, 10)
    var tone := _light(view.get("chapter", -1), center, t)
    var tile := Vector2i((center/32.0).floor())
    var rows: Array = view.get("rows",[])
    if tile.y>=0 and tile.y<rows.size() and tile.x>=0 and tile.x<rows[tile.y].length() and rows[tile.y][tile.x]=="f":
        tone *= Color(0.85,0.98,0.89)
    if unit.get("acted",false):
        tone *= Color(0.60,0.65,0.72)
        t = 0.0
    elif unit.get("hp",10)*2<=unit.get("max_hp",10):
        tone *= Color(1.04,0.93,0.89)
    var weak: bool = unit.get("hp", 10) * 4 <= unit.get("max_hp", 10)
    var flying := beast in [5,6,7]
    var shadow := 3 if flying else (2 if riding else (1 if unit.get("armored", false) else 0))
    _part(canvas, foot, shadow, 53, false, Color.WHITE)
    var step := 0
    var wind := 0
    var lift := 0
    var lean := 0
    var nod := 0
    var reach := 0
    var hand := 0
    var blade := 0
    var guard := 3 if kind in [0,2] else 2
    var beat := int(t * 8) % 8
    match pose:
        "walk":
            step = beat + 1 if beat < 7 else 0
            wind = int(step in [2,3,6,7])
            lift = int(step in [3,7])
            lean = 1
            hand = 1 if step < 4 else -1
        "start":
            var f := mini(5, int(t * 6))
            step = [0,9,1,8,8,8][f]
            lift = [0,-1,0,1,1,0][f]
            wind = int(f in [2,3,4])
            blade = [0,1,2,2,guard,guard][f]
            hand = [1,0,-1,-3,-2,-1][f]
            reach = int(f >= 2)
        "stop":
            step = 9 if t < 0.5 else 0
            lift = -1 if t < 0.5 else 0
            wind = int(t < 0.35)
            lean = int(t < 0.65)
        "ready":
            step = 9 if beat in [2,6] else 8
            wind = int(beat in [2,3,4])
            blade = guard
            hand = -1
            match kind:
                0, 2:
                    blade = 2 if beat in [2,3,4] else 3
                    lean = int(beat >= 4)
                1:
                    reach = int(beat >= 4) * 2
                    blade = 3 if beat >= 4 else 2
                3:
                    blade = 2 if beat >= 4 else 1
                    reach = int(beat >= 4)
                4:
                    reach = int(beat in [1,5]) * 3
                    hand = -2
                _:
                    hand = -2 + roundi(2.0 * sin(TAU * t))
            lift = int(beat in [2,6])
        "hurt":
            lean = -2 if t < 0.55 else -1
            lift = -2 if t < 0.55 else -1
            nod = 1
            blade = 6
            tone = tone.lerp(Color(1.35,0.63,0.63), 1.0 - t)
        "attack":
            var f := mini(5, int(t * 6))
            blade = [2,7,4,5,3,guard][f]
            if mode != 1 and kind not in [3,4,5,7] and f in [2,3]:
                blade = 6 if mode == 0 else 2
            step = 8
            wind = int(f in [2,3])
            reach = [0,0,4,3,1,0][f]
            lean = [-1,-1,2,2,1,0][f]
            hand = -2
        _:
            nod = int(beat in [4,5,6])
            if pose == "hover":
                hand = -1
                lift = 1
                wind = int(beat < 4)
                tone *= Color(1.09,1.09,1.09)
    if weak and pose != "hurt":
        nod += 2
        lift -= 1
        hand += 1
        if pose in ["hover","idle","stop"]:
            blade = 6
            lean = 2
        tone = tone.lerp(Color(1.17,0.75,0.76), 0.45)
    var base := foot
    if flying:
        base.y -= 1 + int(beat in [2,3,4])
        if pose == "idle":
            step = 2 if beat < 4 else 0
    # 脚和马蹄固定在阴影平面，只有躯干、披风和手腕叠加动作偏移。
    if not riding and mode != 2:
        var cloak := base + Vector2(lean * facing.x, -9 - lift)
        _part(canvas, cloak, hero, 6 + mode + wind * 3, flip, tone)
    if riding:
        _part(canvas, base, step, 15 + 3 * beast + mode, flip, tone)
    else:
        _part(canvas, base, step, 12 + mode, flip, tone)
    var body := base + Vector2(lean * facing.x, (-14 if riding else -9) - lift)
    var wrist := body + Vector2((6 + reach) * sign_x, 1 + hand)
    if mode != 1:
        wrist.y += facing.y * reach
    if mode == 2:
        _part(canvas, wrist, blade, 45 + kind, flip, tone)
    elif riding:
        _part(canvas, body, hero, 6 + mode + wind * 3, flip, tone)
    _part(canvas, body, hero, 3 + mode, flip, tone)
    if mode == 2:
        _part(canvas, body, hero, 8 + wind * 3, flip, tone)
    _part(canvas, body + Vector2(facing.x * int(nod > 1), -8 + nod), hero, mode, flip, tone)
    if riding and mode == 0:
        _part(canvas, base, step + 10, 15 + 3 * beast, false, tone)
    if reach > 0 and mode != 2:
        var arm := body + Vector2(4 * sign_x, -1)
        canvas.draw_line(arm, wrist, Color("211b32"), 4)
        canvas.draw_line(arm, wrist, Color("a2afce") * tone, 2)
    if mode != 2:
        _part(canvas, wrist, blade, 45 + kind, flip, tone)
