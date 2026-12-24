extends Control

const Stage = preload("res://direction/stage.gd")
const Horizon = preload("res://ui/horizon.gd")
const Maps = preload("res://core/contracts/campaign_maps.gd")
const GOLD := Color("f4ca81")
const INK := Color("0a1120")
const CENTER := Vector2(640, 360)
const LENGTH := {"prologue": 7.8, "chapter": 1.65, "phase": 0.98, "event": 2.15}

var _font := SystemFont.new()
var _kind := ""
var _text := ""
var _detail := ""
var _enemy := false
var _reduced := false
var _skip := false
var _elapsed := 0.0
var _duration := 0.0
var _cell := Vector2i.ZERO
var _stage: Stage
var _sky: Horizon
var _home := Transform2D.IDENTITY
var _extent := Vector2.ZERO


func _init() -> void:
    hide()
    size = CENTER * 2
    clip_contents = true
    mouse_filter = MOUSE_FILTER_STOP
    _font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei"])
    _font.font_weight = 700


func _ready() -> void:
    set_process_input(false)


func skip() -> void:
    _skip = true


func _input(event: InputEvent) -> void:
    get_viewport().set_input_as_handled()
    if event.is_pressed() and not event.is_echo() and (
        event is InputEventKey or event is InputEventJoypadButton or event is InputEventScreenTouch
        or (event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT])
    ):
        skip()


func play(game: Node, kind: String, data: Dictionary = {}) -> void:
    if visible or not is_inside_tree() or kind not in LENGTH or game.fast:
        return
    var view: Dictionary = game.hud.view
    _reduced = game.duel.reduced
    _kind = kind
    _enemy = false
    _text = data.get("title", view.get("title", "出击"))
    _detail = "出　击"
    _cell = data.get("cell", Vector2i(-1, -1))
    if kind == "prologue" and (_reduced or game.rows != Maps.PALACE):
        _kind = "chapter"
        _detail = "护送王子至南门" if game.rows == Maps.PALACE else "出　击"
    if kind == "phase":
        _enemy = data.get("team", game.team) == 1
        _text = "敌 方 回 合" if _enemy else "我 方 回 合"
        _detail = "第 %d 回合" % data.get("turn", game.turn)
    elif kind == "event":
        _text = str(data.get("text", "战况有变")).replace("\n", " ")
        _detail = view.get("markers", {}).get(_cell, "战场快报")
    _elapsed = 0.0
    _duration = LENGTH[_kind]
    _skip = false
    _home = game.board.transform
    if _kind == "prologue" or (_kind == "event" and Stage._inside(_cell, game.rows)):
        _sky = Horizon.new()
        _sky.show_behind_parent = true
        add_child(_sky)
        _stage = Stage.new()
        _sky.add_child(_stage)
        _stage.prepare(game, _kind == "prologue")
        _sky.scene = game.duel.backdrop
        _extent = Vector2(game.rows[0].length(), game.rows.size()) * 32
    set_process_input(true)
    show()
    while not _skip and _elapsed < _duration and is_inside_tree() and not game.fast:
        _frame()
        await get_tree().process_frame
        _elapsed += get_process_delta_time()
    set_process_input(false)
    if _sky:
        _sky.hide()
        _sky.queue_free()
        _stage = null
        _sky = null
    self_modulate = Color.WHITE
    hide()


func _frame() -> void:
    var t := _elapsed
    var fade := smoothstep(0.0, 0.16, minf(t, _duration - t))
    self_modulate.a = 1.0 if _reduced else fade
    if _stage:
        _stage.time = t
        _stage.queue_redraw()
        var point := Vector2(_cell) + Vector2.ONE * 0.5
        var pixels := 114.0
        var mix := 1.0
        if _kind == "prologue":
            var rise := smoothstep(1.35, 2.85, t)
            var south := smoothstep(4.65, 6.40, t)
            point = Vector2(4.6, 7.25).lerp(Vector2(7.5, 1.6), rise)
            point.y += 9.5 * south
            pixels = lerpf(102, 98, rise) - south * 13
            mix = 1.0 - smoothstep(6.40, 7.45, t)
            self_modulate.a = 1.0 - smoothstep(7.45, 7.8, t)
        elif not _reduced:
            mix = smoothstep(0, 0.48, t) * (1.0 - smoothstep(1.65, 2.12, t))
        var scale_to := Vector2.ONE * pixels / 32
        var offset := Vector2(640, 316) - point * pixels
        # 边缘地标也给字幕和取景框留出余量。
        offset = offset.clamp(size - _extent * scale_to - Vector2(235, 285), Vector2(235, 165))
        _stage.scale = _home.get_scale().lerp(scale_to, mix)
        _stage.position = _home.origin.lerp(offset, mix).round() if mix > 0 else _home.origin
        _sky.fit(_sky.scene, Rect2(_stage.position, _extent * _stage.scale))
    queue_redraw()


func _label(value: String, baseline: float, px: int, tint: Color, width: float = 1080) -> void:
    var line := value if value.length() <= 100 else value.left(99) + "…"
    while line.length() > 1 and _font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
        line = line.left(line.length() - 2) + "…"
    var p := Vector2(640 - width * 0.5, baseline)
    draw_string_outline(_font, p, line, HORIZONTAL_ALIGNMENT_CENTER, width, px, 5, INK)
    draw_string(_font, p, line, HORIZONTAL_ALIGNMENT_CENTER, width, px, tint)


func _ribbon(y: float, heading: String, sub: String, px: int) -> void:
    var accent := Color("ff9583") if _enemy else Color("8ce5ff")
    var fabric := Color("5e1b29") if _enemy else Color("12395a")
    var h := 38.0 + px * 0.68
    draw_rect(Rect2(0, y-h, 1280, 2*h), Color(INK, 0.94))
    for side: int in [-1, 1]:
        var edge := Vector2(640 + 640 * side, y)
        var inward := Vector2(-side, 0)
        var down := Vector2(0, h-4)
        draw_colored_polygon(PackedVector2Array([edge-down, edge-down+inward*260,
            edge+inward*176, edge+down+inward*260, edge+down]), fabric)
        for i in 3:
            var tip := edge + inward * (160 - i*19)
            draw_polyline(PackedVector2Array([tip-down, tip-inward*76, tip+down]), Color(accent, 0.65-i*0.18), 4)
        draw_line(Vector2(0, y+side*(h-4)), Vector2(1280, y+side*(h-4)), GOLD, 2)
        var gem := Vector2(640 + side * 123, y - px * 0.62 - 6)
        draw_line(gem, gem-inward*115, GOLD, 1)
        draw_colored_polygon(PackedVector2Array([gem+Vector2.UP*6, gem+Vector2.RIGHT*9,
            gem+Vector2.DOWN*6, gem+Vector2.LEFT*9]), GOLD)
    _label(heading, y - px*0.62 + 2, 21, GOLD, 225)
    _label(sub, y + px*0.64 + 6, px, accent if _kind == "phase" else Color("fff3d5"), 946)


func _focus(cell: Vector2i) -> void:
    var p := _stage.transform * (Vector2(cell) * 32 + Vector2(16, 16))
    var r := 16 * _stage.scale.x + (5.0 if _reduced else 6.0 + sin(_elapsed*6)*3)
    for corner: Vector2 in [Vector2(-1,-1), Vector2(1,-1), Vector2(-1,1), Vector2(1,1)]:
        var v := p + corner*r
        var bracket := PackedVector2Array([v - Vector2(corner.x*22, 0), v, v - Vector2(0, corner.y*22)])
        draw_polyline(bracket, INK, 9)
        draw_polyline(bracket, GOLD, 5)


func _draw() -> void:
    if not visible:
        return
    if _kind == "prologue":
        var t := _elapsed
        draw_rect(Rect2(0, 0, 1280, 54), INK)
        draw_rect(Rect2(0, 617, 1280, 103), INK)
        draw_line(Vector2(0, 618), Vector2(1280, 618), GOLD, 2)
        _label(_text, 36, 22, GOLD)
        draw_string(_font, Vector2(1110, 35), "按键或轻触跳过", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("c3cddd"))
        var caption := "西门失守，帝国先锋已经冲进回廊。"
        if t >= 4.85:
            caption = "趁包围尚未合拢，护送王子撤至南门！"
            if 5.86 < t and t < 6.9:
                _focus(Maps.EXIT)
        elif t >= 2.15:
            caption = "罗兰、艾琳娜分从两翼赶来，护住了王子。"
        _label(caption, 679, 29, Color("fff0ce"))
    elif _kind == "event":
        if _stage and (_reduced or (_elapsed > 0.36 and _elapsed < 1.8)):
            _focus(_cell)
        _ribbon(612, _detail, _text, 27)
    else:
        draw_rect(Rect2(Vector2.ZERO, size), Color(INK, 0.25))
        _ribbon(360, _detail, _text, 45)
