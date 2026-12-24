extends RefCounted

const Portraits = preload("res://assets/portraits/atlas.gd")
const Art = preload("res://assets/pixel_art.gd")
const Movement = preload("res://core/contracts/movement.gd")
const LAND := {".":"草地", "=":"道路", "b":"桥梁", "r":"河流", "#":"石墙", "f":"树林"}
const INK := Color("090f1b")
const NIGHT := Color("142135")
const BRASS := Color("a37b4f")
const GOLD := Color("ffd587")
const PAPER := Color("fff3db")
const MIST := Color("c3d2e4")
const BLUE := Color("85e3ff")
const RED := Color("ff9689")
const MID := HORIZONTAL_ALIGNMENT_CENTER
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT


static func current(view: Dictionary) -> Dictionary:
    for key: String in ["card_unit", "selected", "hover"]:
        var unit: Dictionary = view.get(key, {})
        if not unit.is_empty():
            return unit
    return {}


static func goal(view: Dictionary) -> String:
    var flags: Dictionary = view.get("flags", {})
    var brief: String = view.get("brief", "")
    match view.get("chapter", -1):
        -1: return "全灭敌军 · 艾德里安存活" if brief.is_empty() else brief
        0: return "王子抵达南门 · " + ("已救出平民" if flags.get("civilian_saved", false) else "可救平民")
        1: return "全灭山贼 · 守住民居 · 到访招募"
        2: return brief + " · 余%d队" % flags.get("refugee_groups", 3)
        3: return brief + " · 粮%d/3" % flags.get("cart_hp", 3)
        4: return brief + " · %d/8" % flags.get("round_4", 0)
    return brief


# Use local coordinates without changing the caller's canvas transform.
static func draw(h, kind: String, rect: Rect2, view: Dictionary) -> void:
    var card := Painter.new()
    card.h = h
    card.origin = rect.position.round()
    match kind:
        "unit": card.unit_card(current(view))
        "phase": card.phase(view, goal(view))
        "tile": card.tile(view, current(view))
        "forecast": card.forecast(view)


class Painter:
    var h: Variant
    var origin: Vector2

    func box(x: int, y: int, w: int, height: int, color: Color) -> void:
        if w > 0:
            h.draw_rect(Rect2(origin + Vector2(x, y), Vector2(w, height)), color)

    func line(value: String, x: int, y: int, w: int, px: int, color: Color = PAPER,
            align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, heavy: bool = false) -> void:
        var font: Font = h.bold if heavy else h.regular
        var s := value.left(w).replace("\n", " ").replace("\r", " ").replace("\t", " ")
        if font.get_string_size(s, align, -1, 14).x > w:
            var low := 0
            var high := s.length()
            while low < high:
                var n := ceili((low + high) * 0.5)
                if font.get_string_size(s.left(n) + "…", align, -1, 14).x <= w:
                    low = n
                else:
                    high = n - 1
            s = s.left(low) + "…"
        h.label(s, int(origin.x) + x, int(origin.y) + y, w, px, color, align, heavy)

    # Two crossed blades, outlined against the recessed centre column.
    func blades() -> void:
        for side: int in [-1, 1]:
            for i in 12:
                var x := 239 + side*(i-6)*2
                var y := 38 + i*2
                box(x-2, y, 6, 4, INK)
                box(x, y, 2, 3, PAPER if i < 9 else BRASS)
                if i > 0 and i < 9:
                    box(x-2*side, y, 2, 2, MIST)
            for i in 5:
                box(239+side*(i+1)*2, 60-i*2, 2, 2, GOLD)
            box(238+side*12, 61, 4, 4, GOLD)
            box(239+side*12, 62, 2, 2, BRASS)

    func frame(w: int, height: int, tint: Color) -> void:
        box(4, 0, w-8, height, INK)
        box(0, 4, w, height-8, INK)
        box(2, 2, w-4, height-5, BRASS)
        box(4, 3, w-8, height-8, NIGHT)
        box(8, 2, w-16, 1, GOLD)
        box(5, 5, w-10, 2, tint.darkened(0.36))
        box(5, 7, w-10, 23, NIGHT.lerp(tint, 0.12))
        box(5, height-7, w-10, 2, INK)
        for edge: int in [0, w-1]:
            var sign_x := 1 if edge == 0 else -1
            for step in 3:
                var x := edge + sign_x*(10+step*4)
                box(x, 4, 2, 3-step, GOLD)
                box(x, height-7+step, 2, 3-step, BRASS)
        for x: int in [6, w-7]:
            for y: int in [6, height-7]:
                box(x-3, y-1, 7, 3, BRASS)
                box(x-1, y-3, 3, 7, BRASS)
                box(x-1, y-1, 3, 3, GOLD)
                box(x-1, y-1, 1, 1, PAPER)

    func bar(x: int, y: int, w: int, u: Dictionary, after: int, tint: Color) -> void:
        var hp: int = u.get("hp", 0)
        var cap := maxi(1, u.get("max_hp", hp))
        var before := roundi(w * clampf(float(hp)/cap, 0, 1))
        var left := roundi(w * clampf(float(after)/cap, 0, 1))
        box(x-1, y-1, w+2, 11, INK)
        box(x, y, w, 9, Color("344458"))
        box(x, y, before, 9, Color("db8041"))
        box(x, y, before, 2, GOLD)
        box(x, y, left, 9, tint.darkened(0.32))
        box(x, y, left, 6, tint)
        box(x, y, left, 2, tint.lightened(0.55))
        for i in range(1, 10):
            box(x+roundi(w*i*0.1), y, 1, 9, Color("09142377"))

    func unit_card(u: Dictionary) -> void:
        var ally: bool = u.get("team", 0) == 0
        var tint := BLUE if ally else RED
        frame(300, 104, tint)
        if u.is_empty():
            line("未选中角色", 12, 59, 276, 19, MIST, MID)
            return
        var hp: int = u.get("hp", 0)
        var low: bool = hp*4 <= u.get("max_hp", hp)
        var icon := Portraits.portrait(u.get("id", 0), "grief" if low else "resolve") if ally else null
        box(11, 9, 74, 86, BRASS)
        box(12, 10, 72, 84, NIGHT.lerp(tint, 0.24))
        box(12, 67, 72, 27, NIGHT.lerp(tint, 0.10))
        if icon:
            h.draw_texture_rect(icon, Rect2(origin+Vector2(12, 10), Vector2(72, 84)), false)
        else:
            var row: int = Art.ROWS.get(u.get("sprite", ""), 6 if not ally else 0)
            h.draw_texture_rect_region(Art.ARMY, Rect2(origin+Vector2(12, 16), Vector2(72, 72)),
                Rect2(0, row*32, 32, 32))
        line(u.get("name", "—"), 94, 28, 141, 21, tint, HORIZONTAL_ALIGNMENT_LEFT, true)
        line("已行动" if u.get("acted", false) else ("我方" if ally else "敌军"), 237, 27, 49, 15, tint, RIGHT)
        line(u.get("role", "—"), 94, 49, 120, 16)
        line("Lv.%s" % u.get("level", 1), 216, 49, 70, 16, GOLD, RIGHT)
        line("HP", 94, 68, 26, 15, MIST, HORIZONTAL_ALIGNMENT_LEFT, true)
        bar(123, 57, 86, u, hp, RED if low else Color("79dfb4"))
        line("%d / %d" % [hp, u.get("max_hp", hp)], 212, 68, 74, 16, RED if low else PAPER, RIGHT, true)
        line("武器", 94, 90, 36, 15, MIST)
        var uses: String = "%d/%d" % [u.durability, u.get("max_durability", u.durability)] if u.has("durability") else ""
        line(u.get("weapon", "—"), 135, 90, 151 if uses.is_empty() else 92, 17, GOLD)
        line(uses, 230, 90, 56, 15, MIST, RIGHT)

    func phase(view: Dictionary, objective: String) -> void:
        var ally: bool = view.get("team", 0) == 0
        var tint := BLUE if ally else RED
        frame(278, 66, tint)
        line(view.get("title", "白榆河渡口"), 14, 27, 148, 18, GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
        line(("我方" if ally else "敌军") + " 第%d回合" % view.get("turn", 1), 164, 27, 100, 16, tint, RIGHT)
        line(objective, 14, 52, 250, 17)

    func tile(view: Dictionary, u: Dictionary) -> void:
        var rows: Array = view.get("rows", [])
        var cell: Vector2i = view.get("hover_cell", Vector2i(-1, -1))
        if cell.x < 0:
            cell = u.get("pos", cell)
        var key := ""
        if cell.y >= 0 and cell.y < rows.size() and cell.x >= 0 and cell.x < rows[cell.y].length():
            key = rows[cell.y][cell.x]
        frame(222, 64, Color("95d3a6"))
        if key not in LAND:
            line("地形  —", 12, 39, 198, 17, MIST, MID)
            return
        box(11, 10, 44, 44, BRASS)
        h.draw_texture_rect_region(Art.FIELD, Rect2(origin+Vector2(12, 11), Vector2(42, 42)),
            Rect2(Art.SAMPLES[key], Vector2(32, 32)))
        var cost := Movement.cost(u, key)
        var forest: bool = key == "f" and not u.get("flying", false)
        var move := "移动 %d" % cost if cost > 0 else "不可通行"
        if u.is_empty() and forest:
            move = "步2 / 骑3"
        var tile_name := preload("res://assets/scenery/land.gd").label(key,view.get("chapter",-1),view.get("flags",{}).get("route" if view.get("chapter",-1)>=17 else "route9",""))
        line(tile_name, 64, 27, 72, 16, GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
        line(move, 138, 27, 72, 16, PAPER if cost > 0 else RED, RIGHT)
        line("防御 +1" if forest else "防御 0", 64, 50, 68, 16, PAPER)
        line("回避 +20" if forest else "回避 0", 132, 50, 76, 16, PAPER, RIGHT)

    func forecast(view: Dictionary) -> void:
        frame(480, 206, GOLD)
        var preview: Dictionary = view.get("preview", {})
        box(204, 8, 72, 190, INK)
        blades()
        line("预测", 204, 29, 72, 18, GOLD, MID, true)
        for i in 4:
            var y := 99 + i*30
            box(12, y-22, 456, 1, Color("445167"))
            line(["生命", "伤害", "命中", "暴击"][i], 204, y, 72, 17, MIST, MID)
        for i in 2:
            var u: Dictionary = view.get("selected" if i == 0 else "target", {})
            var p: Dictionary = preview.get("attacker" if i == 0 else "defender", {})
            var x := 14 + i*268
            var tint := BLUE if u.get("team", i) == 0 else RED
            var count: int = p.get("count", 0)
            var status := "先攻" if i == 0 else "反击"
            if count == 0:
                status = "无法攻击" if i == 0 else "无法反击"
            elif count == 2:
                status += " · 追击"
            box(x-3, 7, 192, 28, NIGHT.lerp(tint, 0.24))
            box(x-3, 7, 192, 2, tint)
            line(u.get("name", "—"), x, 29, 186, 20, tint, MID, true)
            line(u.get("weapon", "—"), x, 55, 97, 17)
            line("—" if p.is_empty() else status, x+98, 55, 88, 16, tint, RIGHT, true)
            var hp: int = u.get("hp", 0)
            var after: int = p.get("remaining_hp", hp)
            bar(x, 62, 186, u, after, tint)
            line("%d → %d" % [hp, after] if not p.is_empty() else "—", x, 99, 186, 20,
                RED if after <= 0 else PAPER, MID, true)
            var damage := str(p.get("damage", 0))
            if count == 2:
                damage += " + %d" % p.get("follow_damage", 0)
            var values := [damage, "%d%%" % p.get("hit", 0), "%d%%" % p.get("crit", 0)]
            for j in 3:
                line(values[j] if count else "—", x, 129+j*30, 186, 20,
                    (GOLD if j == 0 else PAPER) if count else MIST, MID, true)
