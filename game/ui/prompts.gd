extends RefCounted

const Caps = preload("res://remap/caps.gd")

# 同一套键帽从实际绑定读取，重绑定、键盘和手柄切换时即刻重绘。
static func strip(canvas: CanvasItem, font: Font, bindings, controller: bool, pairs: Array, center: Vector2, radius := 26, limit := 1180.0, backdrop := true) -> Rect2:
    var tokens := []
    var length := 10.0
    var size := roundi(radius*0.65)
    for entry: Array in pairs:
        var key: String = bindings.hint(entry[0],controller) if bindings else ""
        if key=="":
            continue
        var w := float(Caps.width(key,radius))
        var width := w+font.get_string_size(entry[1],HORIZONTAL_ALIGNMENT_LEFT,-1,size).x+23
        if length+width<=limit:
            tokens.append([key,entry[1],w,width])
            length += width
    var rect := Rect2((center-Vector2(length/2.0,radius/2.0+8)).round(),Vector2(length,radius+16))
    if not tokens.is_empty():
        if backdrop:
            canvas.draw_rect(rect,Color("081322ed"))
            canvas.draw_rect(rect,Color("98815b"),false,1)
        var x := rect.position.x+15.0
        for token: Array in tokens:
            if controller:
                Caps.draw(canvas,font,Vector2(x+token[2]*0.5,center.y).round(),token[0],radius)
            else:
                Caps.draw_key(canvas,font,Vector2(x+token[2],center.y).round(),token[0],radius,token[2])
            canvas.draw_string(font,Vector2(x+token[2]+6,center.y+size*0.35).round(),token[1],HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color("fff4d9"))
            x += token[3]
    return rect


static func footer(canvas: CanvasItem, font: Font, pairs: Array, center: Vector2, limit := 1180.0) -> void:
    var n: Node = canvas
    while n!=null and not n.has_method("ready_for_input"):
        n = n.get_parent()
    if n!=null and n.hud and n.hud.controls!="touch":
        strip(canvas,font,n.hud.bindings,n.hud.controls!="keys",pairs,center,24,limit,false)
