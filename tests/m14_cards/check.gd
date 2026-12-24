extends SceneTree

const Cards = preload("res://ui/float_cards.gd")
const Board = preload("res://battle/map/board.gd")
const Art = preload("res://assets/pixel_art.gd")
const Trial = preload("res://core/contracts/trial.gd")
const Combat = preload("res://core/combat/combat.gd")
const RECTS := {"unit":Rect2(20, 596, 300, 104), "phase":Rect2(20, 20, 278, 66),
    "tile":Rect2(1038, 20, 222, 64), "forecast":Rect2(780, 494, 480, 206)}


class Overlay extends "res://ui/hud.gd":
    var cards: Dictionary

    func _draw() -> void:
        for kind: String in cards:
            Cards.draw(self, kind, cards[kind], view)


class Probe:
    var regular: Font
    var bold: Font
    var bounds: Rect2
    var labels: Array[String] = []
    var errors := 0

    func draw_rect(r: Rect2, _c: Color) -> void:
        if not bounds.encloses(r):
            push_error(str(r))
            errors += 1

    func draw_texture_rect(_a: Texture2D, r: Rect2, _b: bool) -> void:
        draw_rect(r, Color.WHITE)

    func draw_texture_rect_region(_a: Texture2D, r: Rect2, _b: Rect2) -> void:
        draw_rect(r, Color.WHITE)

    func label(t: String, x: int, y: int, w: int, px: int, _c: Color,
            align: HorizontalAlignment, heavy: bool) -> void:
        labels.append(t)
        var font := bold if heavy else regular
        while px > 12 and font.get_string_size(t, align, -1, px).x > w:
            px -= 1
        draw_rect(Rect2(x, y-px, w, px+4), Color.WHITE)
        if font.get_string_size(t, align, -1, px).x > w:
            errors += 1


var probe := Probe.new()


func check(ok: bool, msg: String) -> void:
    if not ok:
        probe.errors += 1
        push_error(msg)


func inspect(view: Dictionary) -> void:
    var snapshot := view.duplicate(true)
    probe.labels.clear()
    for kind: String in RECTS:
        probe.bounds = RECTS[kind]
        Cards.draw(probe, kind, probe.bounds, view)
    check(snapshot == view, "卡片不应改变战斗状态")


func _initialize() -> void:
    run.call_deferred()


func run() -> void:
    var hud := Overlay.new()
    hud.cards = RECTS
    probe.regular = hud.regular
    probe.bold = hud.bold
    var army := Trial.roster()
    var u: Dictionary = army[0]
    var d: Dictionary = army[3]
    u.pos = Vector2i(5, 3)
    u.hp = 16
    var view := {"rows":Trial.ROWS, "units":army, "selected":u, "target":d, "turn":3,
        "hover_cell":Vector2i(6, 2), "mode":"preview", "path":[], "moves":[], "attacks":[],
        "danger":[], "preview":Combat.preview(u, d, Trial.ROWS)}
    inspect({})
    inspect(view)
    check("防御 +1" in probe.labels and "移动 2" in probe.labels and "反击" in probe.labels, "树林与反击")
    check("16 → 8" in probe.labels and "18 → 8" in probe.labels and "61%" in probe.labels, "双方预测")
    inspect({"rows":Trial.ROWS, "hover_cell":Vector2i(7, 0), "chapter":3, "brief":"护粮东行",
        "flags":{"cart_hp":2}, "team":1, "turn":10})
    check("不可通行" in probe.labels and "护粮东行 · 粮2/3" in probe.labels
        and "敌军 第10回合" in probe.labels, "河流与章节进度")
    var alt := view.duplicate(true)
    alt.card_unit = {"team":1, "flying":true, "name":"长名字".repeat(40), "role":"长职业".repeat(40),
        "weapon":"武器".repeat(60), "durability":22, "hp":1, "max_hp":45}
    alt.chapter = 5
    alt.title = alt.card_unit.name
    alt.brief = alt.title
    alt.preview.defender.count = 0
    alt.preview.attacker.count = 2
    alt.preview.attacker.follow_damage = 13
    inspect(alt)
    check("无法反击" in probe.labels and "先攻 · 追击" in probe.labels and "移动 1" in probe.labels
        and "防御 0" in probe.labels and "敌军" in probe.labels, "追击与飞行")
    check(Cards.current({"selected":{}, "hover":d}) == d, "悬停回退")
    check("10 + 13" in probe.labels and "—" in probe.labels, "追击独立伤害")
    alt = view.duplicate(true)
    alt.selected = alt.units[0]
    alt.selected.spd = 12
    alt.target = alt.units[5]
    alt.units[3].pos = alt.target.pos
    alt.target.pos = d.pos
    alt.card_unit = alt.target
    alt.preview = Combat.preview(alt.selected, alt.target, Trial.ROWS)
    inspect(alt)
    check("无法反击" in probe.labels and "16 → 0" in probe.labels, "致命追击")
    var board := Board.new()
    board.scale = Vector2.ONE * (1280.0/480)
    board.position.y = -150
    root.add_child(board)
    board.set_art(Art.new())
    board.refresh(view)
    hud.view = view
    root.add_child(hud)
    await process_frame
    if DisplayServer.get_name() != "headless":
        for tag: String in ["field", "enemy"]:
            await RenderingServer.frame_post_draw
            var path := OS.get_environment("TEMP").path_join("m14-cards-" + tag + ".png")
            check(root.get_texture().get_image().save_png(path) == OK, path)
            print(path)
            hud.view = alt
            board.refresh(alt)
            hud.queue_redraw()
    print("M14 cards failures=", probe.errors)
    quit(int(probe.errors > 0))
