extends Node2D

# 非方形屏幕在地图边缘延续本章侧景，保留地格的原始比例。
var scene: Texture2D
var outline := Rect2()

func fit(image: Texture2D, rect: Rect2) -> void:
    if scene!=image or outline!=rect:
        scene = image
        outline = rect
        queue_redraw()

func _draw() -> void:
    draw_rect(Rect2(0,0,1280,720),Color("101a29"))
    if scene:
        draw_texture_rect(scene,Rect2(0,0,1280,720),false,Color("887e91"))
    draw_rect(Rect2(0,0,1280,720), Color("09152c5e"))
    for i in 12:
        draw_rect(outline.grow(3+i*3),Color("060e1c16"),false,6)
    draw_rect(outline.grow(4),Color("bd955f"),false,1)
    draw_rect(outline.grow(2),Color("201d30"),false,3)
    draw_rect(outline.grow(1),Color("ffe0a9"),false,1)
