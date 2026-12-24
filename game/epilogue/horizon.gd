extends RefCounted

# 以两倍最近邻绘制的战后天际线。独立种子不触碰战局随机流。
const PALETTES := {
    "A":["14203b","68577c","edab68","ffc97b"],
    "B":["191f37","773b56","e76b4b","ffd5a0"],
    "C":["102846","4a808b","edc086","ffffda"],
    "S":["111d42","344c84","7ac9c6","ffe5ab"]
}
var field := Image.create(428,94,false,Image.FORMAT_RGBA8)
var rng := RandomNumberGenerator.new()


func box(x: int,y: int,w: int,h: int,tint: Color) -> void:
    field.fill_rect(Rect2i(x,y,w,h),tint)


func tower(x: int,y: int,h: int,color: Color,lit: Color) -> void:
    box(x-5,y-h,11,h,color)
    for level in 10:
        var side := floori(level*0.65)
        box(x-side,y-h-10+level,side*2+1,1,color)
    box(x,y-h-15,1,9,color)
    box(x+1,y-h-14,6,3,lit)
    box(x-6,y-h+2,13,1,color)
    for row in range(y-h+5,y-1,6):
        box(x-2,row,1,2,lit)
        box(x+2,row,1,2,lit)


func render(route: String) -> Texture2D:
    rng.seed = 713
    var palette: Array = PALETTES[route]
    var night := Color(palette[0])
    var mist := Color(palette[1])
    var dawn := Color(palette[2])
    var lit := Color(palette[3])
    var ink := Color("0e1b30")
    for y in 94:
        var light := night.lerp(mist,minf(1.0,y/39.0))
        if y>39:
            light = mist.lerp(dawn,minf(1.0,(y-39)/30.0))
        box(0,y,428,1,light)
    for i in (100 if route=="S" else 38):
        var sx := rng.randi_range(0,427)
        var sy := rng.randi_range(0,40)
        box(sx,sy,1,1,lit)
        if i%14==0:
            box(sx-1,sy,3,1,lit)
            box(sx,sy-2,1,5,lit)
    for y in range(-14,15):
        var radius := floori(sqrt(196-y*y))
        box(310-radius,41+y,radius*2+1,1,lit)
    for i in 33:
        var x := rng.randi_range(0,425)
        var y := rng.randi_range(26,59)
        box(x,y,rng.randi_range(8,62),1,mist.lerp(dawn,0.32))
        box(x+7,y-1,rng.randi_range(6,32),1,mist.lerp(dawn,0.22))
    for layer in 3:
        for x in 428:
            var height := int(56+layer*10+9*sin(x*0.032+layer)+5*cos(x*0.077+layer*3)+1.5*sin(x*0.27))
            box(x,height,1,94-height,mist.lerp(ink,0.25+0.24*layer))
    if route in ["A","B"]:
        for i in 35:
            var h := rng.randi_range(6,17)
            var x := 26+i*6
            box(x,76-h,6,h,ink)
            box(x+1,80-h,1,2,lit)
        for x: int in [66,85,112,136,153]:
            tower(x,70,43 if x==112 else 25,ink,lit)
        if route=="B":
            for i in 58:
                box(rng.randi_range(56,207),rng.randi_range(28,65),1,2,dawn)
    else:
        for i in 7:
            var x := 40+i*18
            box(x,67,16,11,ink)
            box(x+4,69,3,4,lit)
            for y in 8:
                box(x+7-y,59+y,2*y+2,1,ink)
        if route=="C":
            tower(100,70,30,ink,lit)
        else:
            for j in 7:
                box(203+j*14,18+int(sin(j*1.2)*6),3,3,lit)
    for x in 428:
        var y := int(81+3*sin(x*0.03)+4*cos(x*0.075))
        box(x,y,1,94-y,ink)
        if x%3==0 and (x<55 or x>335 or route=="S"):
            var height := rng.randi_range(3,10)
            box(x,y-height,1,height,ink)
            box(x+1,y-height-1,2,3,dawn if route=="S" else ink)
    return ImageTexture.create_from_image(field)
