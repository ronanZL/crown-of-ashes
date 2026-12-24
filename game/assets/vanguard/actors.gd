extends RefCounted

const Parts: Texture2D = preload("res://assets/vanguard/parts.png")
const Extra = preload("res://assets/extra/atlas.gd")
const Jobs = preload("res://progression/career_data.gd")
enum Style { SWORD, BOW, LANCE, HEAVY, RIDER, FLYER, MAGE, BRAWLER }
const SHIELDS := ["buckler","kite","mirror","pavise","scale","vanguard"]
const ARMOR := {
    "plate":6,"brigade":6,"mail_coat":6,"fortress":7,"warden":7,"onyx":7,
    "storm":8,"archer":8,"scholar":8,"ranger":9,"scout":9,"hunter":9,
    "brigandine":10,"sand":10,"gladiator":10,"rider":10,"duke":11,"banner_coat":11,
    "cape":9,"duelist":8,"pelt":10,"tunic":9,"quilt":10,"fencer":11,"sailor":8,
    "priest":11,"scribe":9,"astral":8,"silence":7,"lace":6,"witch":7,"feather":6,
    "sunset":10,"oath":11,"golem":6,"dread":3,"lion":11,"goshen":8}
const JOB_TINT := {
    "猎人":Color(0.74,1.1,0.75),"佣兵":Color(1.12,0.82,0.63),"盗贼":Color(0.65,0.76,0.98),
    "王族剑士":Color(1.26,1.05,0.64),"海盗":Color(1.2,0.65,0.63),"暗术师":Color(1.2,0.62,1.1),
    "神官":Color(1.3,1.12,0.84),"修士":Color(0.85,1.2,1.16),"圣骑士":Color(1.1,1.14,1.35),
    "灵术师":Color(0.65,1.25,0.9),"战狼统帅":Color(0.77,0.96,1.22)}
const MATERIAL := {"银":Color(1.1,1.17,1.25),"钢":Color(0.82,0.92,1.03),
    "青":Color(1.13,0.82,0.64),"黑":Color(0.73,0.62,0.92),"暗":Color(1.1,0.58,1.07),
    "光":Color(1.2,1.08,0.81)}
const MOUNT_TINT := {
    "charger":Color(0.74,0.78,0.88), "redwing":Color(1.2,0.72,0.75),
    "snowwolf":Color(1.33,1.29,1.18), "stag":Color(0.65,1.28,1.08),
    "horn":Color(0.74,0.8,0.95), "sky":Color(0.65,0.84,1.0),
    "drake":Color(0.51,0.58,0.83), "talon":Color(0.85,1.14,1.4)}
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
    var role: String = unit.get("role","")
    if role in Jobs.PEGASUS:
        return 5
    if role in Jobs.WYVERN:
        return 6
    if role in Jobs.GRIFFIN:
        return 7
    if unit.get("flying", false):
        return NATURAL.get(hero + 1, 5) if hero + 1 in [15,21,25,31] else 5
    if unit.get("mounted", false) or role in Jobs.MOUNTED:
        if role in ["战狼统帅","战狼骑兵"]:
            return 2
        if role == "灵术师":
            return 3
        var natural: int = NATURAL.get(hero + 1, 0)
        return 0 if natural in [5,6,7] else natural
    return -1


static func _style(role: String, kind: int, armored: bool) -> int:
    var row := Jobs.row(role)
    var family: String = "" if row.is_empty() else row[0]
    if armored or family == "重甲":
        return Style.HEAVY
    if kind == 3 or family == "猎兵" and row[1].contains("弓"):
        return Style.BOW
    if kind in [5,6,7] or family == "魔法":
        return Style.MAGE
    if kind == 1:
        return Style.LANCE
    return Style.BRAWLER if kind in [2,4] else Style.SWORD


static func _trim(role: String) -> int:
    if role in ["幻影剑士","魔剑士","游侠","圣翼骑士","圣裁骑士","龙枪骑士","自由统帅","圣者","召唤师","武僧","侠盗"]:
        return 2
    if role in ["狂战士","海霸王","破誓者","铁血君主","破城骑士","黑龙骑统帅","咒术师"]:
        return 3
    return int(Jobs.ADVANCED.has(role))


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
    var t := 0.0 if view.get("reduced",false) else clampf(phase, 0.0, 1.0)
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
    var role: String = unit.get("role","")
    var kit := _style(role,kind,unit.get("armored",false))
    var style := Style.FLYER if flying else (Style.RIDER if riding else kit)
    if riding and kit in [Style.SWORD,Style.LANCE,Style.BRAWLER]:
        kit = style
    var shadow := 3 if flying else (2 if riding else int(style == Style.HEAVY))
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
    var sway := 0
    var injured := weak or pose == "hurt" and t < 0.78
    match pose:
        "walk":
            step = beat + 1
            wind = 2 if beat % 4 in [2,3] else 1
            if mode != 1:
                sway = roundi(sin(TAU*t))
            lift = int(beat % 4 == 2)
            lean = 1
            var swing := roundi(cos(TAU*t))
            match style:
                Style.SWORD, Style.BRAWLER:
                    lean += lift
                    reach = 1 - swing
                    blade = 8 if swing <= 0 else 3
                    hand = swing
                Style.BOW:
                    lean = 2
                    reach = 2
                    hand = -1 - swing
                    wind = int(beat < 5)
                Style.LANCE:
                    blade = 9 if lift else 3
                    reach = 1 + swing
                    hand = -1
                Style.HEAVY:
                    lean = 0
                    wind = 0
                    lift = -int(beat % 4 == 0)
                    hand = -lift + swing
                    blade = 9 if kind == 1 and beat in [2,3,4] else 0
                Style.MAGE:
                    blade = 2
                    hand = -1 + swing
                    wind = int(beat >= 3)
                    lift = int(beat in [1,2,5,6])
                Style.RIDER:
                    lean += int(beat in [1,5])
                    blade = 3 if kind != 3 else 0
                    hand = -1 - lift
                    wind = 2
                Style.FLYER:
                    lean = 2
                    wind = int(beat not in [1,2])
                    lift = int(beat in [4,5])
                    hand = -swing
                    blade = guard if kind != 3 else 0
        "start":
            var f := mini(5, int(t * 6))
            step = [0,9,1,10,10,10][f]
            lift = [0,-1,0,1,1,0][f]
            wind = int(f >= 2) + int(f in [3,4])
            blade = [0,1,2,2,guard,guard][f]
            hand = [1,0,-1,-3,-2,-1][f]
            reach = int(f >= 2)
        "stop":
            step = 9 if t < 0.5 else 0
            lift = -1 if t < 0.5 else 0
            wind = int(t < 0.35)
            lean = int(t < 0.65)
        "ready":
            step = 9 if beat in [2,6] else 10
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
            var f := mini(5, int(t * 6))
            lean = [-2,-3,-1,1,1,0][f]
            lift = [-1,-2,-3,-2,-1,0][f]
            nod = [0,1,2,2,1,0][f]
            step = [10,10,9,9,0,0][f]
            wind = [0,1,2,1,0,0][f]
            hand = [-2,-1,0,0,0,0][f]
            blade = 10 if f < 5 else 0
            if mode != 1:
                sway = [-1,-2,-1,1,1,0][f]
            tone = tone.lerp(Color(1.35,0.63,0.63), 1.0 - t)
        "attack":
            var f := mini(5, int(t * 6))
            blade = [2,7,4,5,3,guard][f]
            if mode != 1 and kind not in [3,4,5,7] and f in [2,3]:
                blade = 6 if mode == 0 else 2
            step = 10
            wind = int(f in [2,3])
            reach = [0,0,4,3,1,0][f]
            lean = [-1,-1,2,2,1,0][f]
            hand = -2
        "idle":
            lift = int(beat in [2,3,4])
            nod = int(beat in [4,5])
            wind = int(beat in [3,4,5,6]) + int(beat == 5)
            sway = int(beat in [3,4,5]) * sign_x
            if kind == 0 and mode != 2:
                blade = 3
            match style:
                Style.SWORD, Style.BRAWLER:
                    hand = int(beat in [5,6])
                    reach = int(beat in [2,3])
                Style.BOW:
                    reach = 1 + lift
                    hand = -int(beat in [3,4,5])
                Style.LANCE:
                    blade = 9 if beat in [3,4] else 0
                    hand = -lift
                Style.HEAVY:
                    lift = int(beat in [3,4])
                    wind = int(beat in [5,6])
                    hand = int(beat in [5,6])
                    nod = int(beat in [3,4,5])
                Style.MAGE:
                    blade = 2
                    hand = roundi(1.5*cos(TAU*t)) - 1
                Style.RIDER, Style.FLYER:
                    step = 11 if lift else (12 if beat in [5,6] else 0)
                    hand = int(step == 12)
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
            blade = 10
            lean = 2
            step = 9
        tone = tone.lerp(Color(1.17,0.75,0.76), 0.45)
    var base := foot
    if flying:
        # 棋盘起步/停步各占首尾格的 32%，衔接展翼与落地。
        if pose == "walk":
            base.y -= [3,2,2,3,4,5,5,4][beat]
        elif pose == "start":
            step = [0,9,1,2,2,3][mini(5,int(t*6))]
            base.y -= roundi(2.0*t*t)
        elif pose == "stop":
            step = [6,7,8,9,9,0][mini(5,int(t*6))]
            base.y -= roundi(5.0*(1.0-t))
    # 落脚点与阴影对齐，飞行时仅抬升坐骑和骑手。
    var body := base + Vector2(lean * facing.x + sway, (-15 if riding else -11) - lift)
    var cloth_row := (59 if wind == 2 else 6 + wind * 3) + mode
    if not riding and mode != 2:
        _part(canvas, body, hero, cloth_row, flip, tone)
    var mount_tone := tone
    if riding:
        var key: String = unit.get("mount","")
        mount_tone *= MOUNT_TINT.get(key,Color(1.14,1.06,0.78) if key in MOUNTS else Color.WHITE)
        _part(canvas, base, step, 15 + 3 * beast + mode, flip, mount_tone)
    else:
        var gait := 1 if style == Style.HEAVY else (2 if style in [Style.MAGE,Style.LANCE,Style.BOW] else 0)
        _part(canvas, base, step + gait*13, 12 + mode, flip, tone)
    var wrist := body + Vector2((7 + reach) * sign_x, 1 + hand)
    if mode == 1 and kind in [1,2,6] and blade in [0,2,9]:
        wrist.x += 2 * sign_x
    var weapon: String = unit.get("weapon","")
    var metal: Color = MATERIAL.get(weapon.left(1),Color.WHITE)
    if mode != 1:
        wrist.y += facing.y * reach
    if mode == 2:
        _part(canvas, wrist, blade, 45 + kind, flip, tone*metal)
    elif riding:
        _part(canvas, body, hero, cloth_row, flip, tone)
    if flying and mode == 1:
        _part(canvas, base, step + 26, 15 + 3 * beast + mode, flip, mount_tone)
    if riding:
        _part(canvas, body, 12 + mode, 55, flip, tone)
    _part(canvas, body, hero, 3 + mode, flip, tone)
    if mode == 2:
        _part(canvas, body, hero, cloth_row, flip, tone)
    var kit_tone: Color = JOB_TINT.get(role,Color.WHITE)
    _part(canvas, body, kit + 8*_trim(role), 54, flip, tone*kit_tone)
    var armor: String = unit.get("armor","")
    var shield: int = ARMOR.get(armor,SHIELDS.find(armor))
    if shield >= 0:
        _part(canvas, body, shield, 55, flip, tone)
    var head := body + Vector2(facing.x * (1 + int(nod > 1)), -9 + nod)
    _part(canvas, head, hero, mode + (56 if injured else 0), flip, tone)
    if riding and mode == 0:
        _part(canvas, base, step + 13, 15 + 3 * beast, false, mount_tone)
    if reach > 0 and mode != 2:
        var arm := body + Vector2(4 * sign_x, -1)
        canvas.draw_line(arm, wrist, Color("211b32"), 4)
        canvas.draw_line(arm, wrist, Color("a2afce") * tone, 2)
    if mode != 2:
        _part(canvas, wrist, blade, 45 + kind, flip, tone*metal)
