extends Node2D

signal finished

const Ford = preload("res://battle/duel/ford.gd")
const Art = preload("res://assets/pixel_art.gd")
const ENTER := 0.52
const STRIKE := 1.32
const EXIT := 0.42
const IMPACT := 0.47
const INK := Color("101629")
const GOLD := Color("ffd686")
const CREAM := Color("fff3d9")
const SKIP := Rect2(1000, 668, 280, 52)

var art := Art.new()
var font := SystemFont.new()
var backdrop: Texture2D
var units: Array[Dictionary] = []
var cells: Array[Vector2] = []
var records: Array = []
var elapsed := 0.0
var speed := 1.0
var map_scale := 1.0


func _ready() -> void:
    font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei"])
    font.font_weight = 700
    hide()
    set_process(false)
    backdrop = Ford.new().landscape()


func play(board: Node2D, a: Dictionary, b: Dictionary, events: Array, fast: bool) -> void:
    units.assign([a, b] if a.team == 0 else [b, a])
    cells.clear()
    for u: Dictionary in units:
        cells.append(board.to_global(Vector2(u.pos) * 32 + Vector2(16, 16)))
    map_scale = board.global_scale.x
    records = events
    elapsed = 0.0
    speed = 2.0 if fast else 1.0
    show()
    queue_redraw()
    set_process(true)
    await finished


func skip() -> void:
    if visible:
        set_process(false)
        hide()
        finished.emit()


func _process(delta: float) -> void:
    elapsed += delta * speed
    if elapsed >= ENTER + STRIKE * records.size() + EXIT:
        skip()
    else:
        queue_redraw()


func caption(s: String, x: float, y: float, size: int, tint: Color) -> void:
    var pos := Vector2(x - 200, y)
    draw_string_outline(font, pos, s, HORIZONTAL_ALIGNMENT_CENTER, 400, size, 5, Color(INK, tint.a))
    draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_CENTER, 400, size, tint)


func hp_before(index: int, unit: Dictionary) -> int:
    var hp: int = unit.hp
    for j in index:
        if records[j].target == unit.id:
            hp -= records[j].damage
    return hp


func gauges(index: int, t: float, alpha: float) -> void:
    var current: Dictionary = records[index]
    var title := "先 攻" if index == 0 else "反 击"
    for j in index:
        if records[j].source == current.source:
            title = "追 击"
            break
    draw_rect(Rect2(0, 0, 1280, 114), Color(INK, alpha * 0.94))
    draw_rect(Rect2(0, 112, 1280, 2), Color(GOLD, alpha * 0.75))
    caption(title, 640, 60, 30, Color(GOLD, alpha))
    caption("%d  /  %d" % [index + 1, records.size()], 640, 91, 17, Color(CREAM, alpha))
    for i in 2:
        var u := units[i]
        var x := 52 + i * 680
        var color := Color("75d9ff") if i == 0 else Color("ff8d79")
        var hp := hp_before(index, u)
        var shown := float(hp)
        if current.target == u.id:
            shown -= current.damage * smoothstep(IMPACT, IMPACT + 0.18, t)
        caption(u.name, x + 72, 54, 28, Color(color, alpha))
        caption(u.weapon, x + 240, 52, 20, Color(CREAM, alpha))
        caption("%d / %d" % [roundi(shown), u.max_hp], x + 438, 54, 24, Color(CREAM, alpha))
        draw_rect(Rect2(x, 72, 496, 13), Color("384058", alpha))
        draw_rect(Rect2(x, 72, 496.0 * hp / u.max_hp, 13), Color(GOLD, alpha))
        draw_rect(Rect2(x, 72, 496.0 * shown / u.max_hp, 13), Color(color, alpha))
    caption("白 榆 河 渡 口", 147, 704, 18, Color(GOLD, alpha))
    caption("跳过   Esc  /  B   ››", 1140, 704, 20, Color(CREAM, alpha))


func effects(event: Dictionary, t: float, pos: Vector2, direction: float) -> void:
    var p := clampf((t - IMPACT) / 0.48, 0.0, 1.0)
    if p <= 0.0 or p >= 1.0:
        return
    var tint := GOLD if event.crit else CREAM
    if event.hit and p < 0.47:
        var k := p / 0.47
        var radius := (165.0 if event.crit else 110.0) * sqrt(k)
        for j in 14:
            var ray := Vector2.RIGHT.rotated(j * TAU / 14 + 0.27)
            var start := pos + ray * radius * (0.6 if j % 2 else 1.0)
            draw_line(start, start + ray * (1.0 - k) * 54, tint, 6.0 * (1.0 - k))
        var cut := Vector2(direction * 76, 108)
        draw_line(pos - cut, pos + cut, Color(GOLD, 1.0 - k), 18 * (1.0 - k))
        draw_line(pos - cut, pos + cut, Color.WHITE, 6 * (1.0 - k))
    var text := "闪避"
    if event.hit:
        text = ("暴击 " if event.crit else "") + "−%d" % event.damage
    caption(text, pos.x, pos.y - 107 - 74 * sqrt(p), 54 if event.crit else 42,
        Color(tint, 1.0 - smoothstep(0.70, 1.0, p)))


func _draw() -> void:
    if not visible or records.is_empty():
        return
    var beat := (elapsed - ENTER) / STRIKE
    var index := clampi(floori(beat), 0, records.size() - 1)
    var t := clampf(beat - index, 0, 1)
    var zoom := smoothstep(0.0, ENTER, elapsed) * (1.0 - smoothstep(0.0, EXIT, elapsed - ENTER - records.size() * STRIKE))
    var event: Dictionary = records[index]
    var attacker := 0 if event.source == units[0].id else 1
    var direction := 1.0 if attacker == 0 else -1.0
    var bow: bool = units[attacker].kind == "bow"
    var hit_pos := Vector2(640 + direction * 315, 466)
    var recoil := smoothstep(IMPACT, 0.56, t) - smoothstep(0.64, 0.90, t)
    var dead: bool = event.hit and event.damage >= hp_before(index, units[1 - attacker])
    draw_texture_rect(backdrop, Rect2(0, 0, 1280, 720), false, Color(Color.WHITE, zoom))
    for i in [1 - attacker, attacker]:
        var side := -1.0 if i == 0 else 1.0
        var pos := cells[i].lerp(Vector2(640 + side * 315, 466), zoom)
        pos.y -= (85 + side * 48) * sin(PI * zoom)
        var scale_factor := lerpf(map_scale, 8.0, zoom)
        var pose := "idle"
        var phase := fmod(elapsed * 1.7, 1.0)
        if i == attacker:
            var dash := smoothstep(0.09, 0.46, t) - smoothstep(0.67, 0.97, t)
            pos.x += direction * ((30 if bow else 476) * dash - 25 * sin(PI * clampf(t / 0.23, 0, 1)))
            if t > (0.05 if bow else 0.29) and t < 0.70:
                pose = "attack"
                phase = inverse_lerp(0.05 if bow else 0.29, 0.70, t)
            elif not bow and dash > 0:
                pose = "walk"
                phase = fmod(t * 4, 1.0)
        elif event.hit:
            pos.x += direction * recoil * (78 if event.crit else 42)
            if recoil > 0 or (dead and t > IMPACT):
                pose = "hurt"
                phase = clampf((t - IMPACT) * 3, 0, 1)
            if dead:
                var fall := smoothstep(0.65, 0.93, t)
                scale_factor *= 1.0 - fall
                pos.y += fall * 90
        else:
            var dodge := smoothstep(0.34, IMPACT, t) - smoothstep(0.60, 0.84, t)
            pos += Vector2(direction * 106, -32) * dodge
        if scale_factor > 0.01:
            draw_set_transform(pos, 0, Vector2.ONE * scale_factor)
            art.draw_unit(self, units[i], Vector2.ZERO, pose, phase)
            draw_set_transform(Vector2.ZERO)
    if bow and t >= 0.25 and t < IMPACT:
        var flight := inverse_lerp(0.25, IMPACT, t)
        var tip := hit_pos - Vector2(direction * 530 * (1.0 - flight), 42 * sin(PI * flight))
        var axis := Vector2(direction, -0.25 * cos(PI * flight))
        draw_line(tip - axis * 74, tip, INK, 9)
        draw_line(tip - axis * 72, tip, CREAM, 4)
        draw_line(tip - axis * 15, tip, GOLD, 10)
    effects(event, t, hit_pos, direction)
    gauges(index, t, smoothstep(0.45, 1.0, zoom))
