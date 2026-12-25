extends RefCounted

# 固定落点、抛高和飞行时间，逐帧回看时碎石轨迹不变。
const CHIPS := [
    Vector3(-74, 19, 0.21), Vector3(51, 12, 0.16), Vector3(-52, 27, 0.24),
    Vector3(-93, 9, 0.17), Vector3(86, 24, 0.22), Vector3(64, 36, 0.27),
    Vector3(-113, 31, 0.26), Vector3(121, 14, 0.19), Vector3(99, 8, 0.15)
]


static func draw(canvas: CanvasItem, ground: Vector2, direction: float, age: float,
        heavy: bool, reduced: bool) -> void:
    if reduced or age < 0.0 or age >= 0.30:
        return
    var facing := -1.0 if direction < 0.0 else 1.0
    var origin := ground.round()
    var spread := 1.0 - pow(1.0 - age / 0.30, 3.0)
    var flash := 1.0 - smoothstep(0.0, 0.16 if heavy else 0.11, age)
    var dust := 1.0 - smoothstep(0.06, 0.30, age)
    for side: int in [-1, 1]:
        var dx := facing * side
        var reach := (92.0 if side > 0 else 81.0) if heavy else (25.0 if side > 0 else 47.0)
        var edge := 16.0 + reach * spread
        if flash > 0.0:
            # 沿地面分段推开，留出靴底的暗部。
            var length := 12.0 + reach * 0.38
            var tip := origin + Vector2(dx * (edge + 8.0), 1)
            var gold := Color("ffda8c", flash * (0.98 if heavy else 0.68))
            _bar(canvas, tip, length, 2, gold)
            _bar(canvas, tip + Vector2(-dx * length * 0.67, 2), length * 0.42, 2, gold)
            if heavy:
                _bar(canvas, tip + Vector2(dx * length * 0.64, -2), 9, 2, gold)
        var strength := dust * (0.86 if heavy else 0.58)
        var size := (8.0 if heavy else 4.0) + spread * (14.0 if heavy else 7.0)
        _puff(canvas, origin + Vector2(dx * edge, -spread * 5), size, strength, dx)
        if heavy or side < 0:
            _puff(canvas, origin + Vector2(dx * edge * 0.68, -spread * 2), size * 0.7, strength * 0.8, dx)

    var scale := 1.0 if heavy else 0.68
    for i in (CHIPS.size() if heavy else 3):
        var chip: Vector3 = CHIPS[i]
        var t := age / (chip.z * scale)
        if t >= 1.0:
            continue
        var x := lerpf(signf(chip.x) * (15 + i % 3 * 6), chip.x, t)
        var point := origin + Vector2(facing * x, -4.0 * chip.y * t * (1.0 - t)) * scale
        var alpha := 1.0 - smoothstep(0.62, 1.0, t)
        if heavy and i % 2 == 0:
            _bar(canvas, point, 6, 5, Color("865944", alpha))
        _bar(canvas, point + Vector2.UP, 4 if heavy else 3, 2, Color("ffdfa1", alpha))


static func _puff(canvas: CanvasItem, base: Vector2, size: float, alpha: float, dx: float) -> void:
    var drift := Vector2(dx * 0.55, -1.0) * size
    _bar(canvas, base, size * 1.65, 4, Color("95634e", alpha))
    _bar(canvas, base + drift * 0.24, size, size * 0.46, Color("d19969", alpha))
    _bar(canvas, base + drift * 0.5, size * 0.55, 3, Color("f3ca8c", alpha))


static func _bar(canvas: CanvasItem, center: Vector2, width: float, height: float, color: Color) -> void:
    var size := Vector2(width, height).round()
    canvas.draw_rect(Rect2((center - size * 0.5).round(), size), color)
