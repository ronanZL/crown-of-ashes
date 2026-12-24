extends RefCounted

const FACE := {"A": Color("83e6a7"), "B": Color("ff9280"),
    "X": Color("7ecfff"), "Y": Color("ffdb72")}
const INK := Color("09121f")


static func width(label: String, size: int = 26) -> float:
    if FACE.has(label):
        return float(size)
    return _key_width(label, size)


static func _key_width(label: String, size: int) -> float:
    var units := 0.52
    for letter in label:
        units += 0.54 if letter.unicode_at(0) > 127 else 0.36
    return ceilf(size * maxf(1.12, units))


static func draw(canvas: CanvasItem, font: Font, center: Vector2, label: String, size: int = 26) -> void:
    _paint(canvas, font, center, label, size, FACE.has(label), width(label, size))


# 键盘上的 A、B、X、Y 仍绘制矩形键帽。
static func draw_key(canvas: CanvasItem, font: Font, right: Vector2, label: String, size: int = 26, limit: float = 180) -> void:
    var w := minf(limit, _key_width(label, size))
    _paint(canvas, font, right - Vector2(w * 0.5, 0), label, size, false, w)


static func _paint(canvas: CanvasItem, font: Font, center: Vector2, label: String, size: int, face: bool, w: float) -> void:
    if label.is_empty():
        return
    var r := size * 0.5
    var stroke := maxf(1.0, size * 0.05)
    if face:
        canvas.draw_circle(center, r, INK, true, -1, true)
        canvas.draw_circle(center, r - stroke, FACE[label], true, -1, true)
        canvas.draw_circle(center, r - stroke, Color("ffffffaa"), false, 1, true)
    else:
        var box := StyleBoxFlat.new()
        box.bg_color = Color("20384f")
        box.border_color = Color("b9d9ec")
        box.set_border_width_all(roundi(stroke))
        box.set_corner_radius_all(roundi(size * 0.20))
        canvas.draw_style_box(box, Rect2(center - Vector2(w * 0.5, r), Vector2(w, size)))
    var px := roundi(size * (0.62 if face else 0.53))
    while px > 6 and font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w - 4:
        px -= 1
    var baseline := (font.get_ascent(px) - font.get_descent(px)) * 0.5
    var pos := (center + Vector2(-w * 0.5, baseline)).round()
    if face:
        canvas.draw_string_outline(font, pos, label, HORIZONTAL_ALIGNMENT_CENTER, w, px, 1, INK)
    canvas.draw_string(font, pos, label, HORIZONTAL_ALIGNMENT_CENTER, w, px, INK if face else Color.WHITE)
