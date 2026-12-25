extends RefCounted

# 交战双方在棋盘上的连线是镜头轴。变换始终从初始取景计算，跳帧不会积累偏移。
const CENTER := Vector2(640,360)
const SIZE := CENTER * 2.0
const SIDES := [Color("80e2ff"),Color("ff9576")]


static func camera(original: Transform2D, left: Vector2, right: Vector2, z: float) -> Transform2D:
    var span := (left-right).abs()
    var limit := minf(1080.0/maxf(1,span.x),520.0/maxf(1,span.y))
    var scale := lerpf(1.0,clampf(limit,1.0,1.92),z)
    var focus := (left+right)*0.5
    var result := original.scaled(Vector2.ONE*scale)
    result.origin = focus.lerp(CENTER,z)+(original.origin-focus)*scale
    return result


static func bearing(from: Vector2i, to: Vector2i) -> Vector2i:
    var delta := to-from
    if absi(delta.x) >= absi(delta.y):
        return Vector2i(signi(delta.x),0)
    return Vector2i(0,signi(delta.y))


static func markers(canvas: Node2D, cell: Vector2, side: int, z: float) -> void:
    var pulse := smoothstep(0,0.16,z)*(1.0-smoothstep(0.28,0.55,z))
    if pulse<=0:
        return
    var radius := 16.0 - pulse*2.0
    var tint := Color(SIDES[side],pulse)
    for x in [-1,1]:
        for y in [-1,1]:
            var p := cell+Vector2(x,y)*radius
            var edge := PackedVector2Array([p-Vector2(x*5,0),p,p-Vector2(0,y*5)])
            canvas.draw_polyline(edge,Color("161932",pulse*0.8),2.5)
            canvas.draw_polyline(edge,tint,1.2)


static func landscape(canvas: Node2D, texture: Texture2D, z: float, shake: Vector2, reduced: bool) -> void:
    if z<=0.0:
        return
    var frame := Rect2(shake,SIZE).grow(0.0 if reduced else 15.0*z)
    if reduced or z>=0.84:
        canvas.draw_texture_rect(texture,frame,false,Color(Color.WHITE,smoothstep(0.24,0.84,z)))
        return
    # 从交锋处展开侧景。像素行采用同一纹理坐标，前沿柔化，避免硬切与整屏白闪。
    var open := smoothstep(0.22,0.84,z)
    if open<=0:
        return
    var source := texture.get_size()
    var cursor := frame.position.y
    for row in 60:
        var next := roundf(frame.position.y+frame.size.y*(row+1)/60.0)
        var distance := absf(row-29.5)/30.0
        var opacity := smoothstep(distance*0.51,distance*0.51+0.49,open)
        if opacity>0:
            var band := Rect2(frame.position.x,cursor,frame.size.x,next-cursor)
            var region := Rect2((band.position-frame.position)/frame.size*source,band.size/frame.size*source)
            canvas.draw_texture_rect_region(texture,band,region,Color(Color.WHITE,opacity))
        cursor = next
