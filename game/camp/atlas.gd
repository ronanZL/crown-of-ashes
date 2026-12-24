extends RefCounted

# 半分辨率绘图。地貌、树群和建筑只生成一次，不使用战役随机流。
const POINTS := [Vector2i(114,142), Vector2i(191,66), Vector2i(290,162), Vector2i(330,69),Vector2i(169,209)]
var field := Image.create(400, 238, false, Image.FORMAT_RGBA8)
var rng := RandomNumberGenerator.new()


func box(x: int, y: int, w: int, h: int, color: String) -> void:
    field.fill_rect(Rect2i(x,y,w,h), Color(color))


func hill(x: int, y: int, size: int) -> void:
    for i in size:
        var w := floori(i * 0.85) + rng.randi_range(0,1)
        var shade := floori(i * 0.24 + sin(i * 0.75) * 2)
        box(x-w-1,y-size+i,2*w+3,1,"304555")
        box(x-w,y-size+i,w+shade+1,1,"e6ece0" if i < size/3.0 else "90988a")
        box(x+shade+1,y-size+i,maxi(1,w-shade),1,"a6c5c1" if i < size/3.0 else "52656a")


func pine(x: int, y: int) -> void:
    box(x-3,y,8,2,"34564c")
    box(x,y-3,1,4,"4b4238")
    for i in 10:
        var w := floori(i * 0.43)
        box(x-w,y-11+i,w*2+1,1,"163e41")
        box(x-w,y-11+i,w+1,1,"80a155" if i < 5 else "427257")


func road(a: Vector2i, b: Vector2i) -> void:
    for i in 120:
        var p := Vector2(a).lerp(Vector2(b), i / 120.0)
        var x := int(p.x)
        var y := int(p.y + 4 * sin(i * PI / 30))
        box(x-2,y-2,5,5,"8a714c")
    for i in 120:
        var p := Vector2(a).lerp(Vector2(b), i / 120.0)
        var x := int(p.x)
        var y := int(p.y + 4 * sin(i * PI / 30))
        box(x-1,y-1,3,3,"edd28a")
        if i % 5 == 0:
            box(x,y,1,1,"bf965e")


func tower(x: int, y: int, height: int, roof: String) -> void:
    box(x-7,y-height,15,height,"283348")
    box(x-6,y-height+1,8,height-2,"ebce95")
    box(x+2,y-height+1,5,height-2,"967968")
    box(x-2,y-height+4,3,5,"394460")
    for i in 11:
        var w := floori(i * 0.9)
        box(x-w-1,y-height-10+i,2*w+3,1,"34334a")
        box(x-w,y-height-10+i,w+1,1,roof)
    box(x-3,y-7,6,7,"392e39")


func build(chapter: int = 0) -> Texture2D:
    rng.seed = 545
    for y in 238:
        var river := int(229 + 17 * sin(y * 0.052) - y * 0.22)
        var coast := int(32 + y * 0.32 + 12 * sin(y * 0.069) + 6 * cos(y * 0.19))
        for x in 400:
            var d := mini(x-coast, absi(x-river)-6)
            var v := sin(x*0.093+y*0.035)+cos(y*0.124)+sin((x-y)*0.055)+rng.randf()*0.32
            var c := "658752" if v < 0.2 else ("88a759" if v < 1.5 else "a9b860")
            if d < 4:
                c = "d4bf79"
            if d < 1:
                c = "98d5bc" if d > -2 else ("398da0" if d > -10 else "235975")
            field.set_pixel(x,y,Color(c))
        if y % 4 == 0:
            box(rng.randi_range(0,coast-10),y,7,1,"70bcc4")
            box(river-4,y,5,1,"78cccb")
    for row in 3:
        for i in 12:
            var x := i * 36 + rng.randi_range(-8,8)
            if x < 200 or x > 260:
                hill(x, 14 + 11*row + rng.randi_range(-6,6), rng.randi_range(23,42))
    for y in range(46,246,3):
        for x in range(40,410,5):
            if sin(x*0.055)+cos(y*0.1+x*0.04) > 0.86 and rng.randf() < 0.72 and field.get_pixel(mini(x,399),mini(y,237)).g > 0.44 and x > 53+y*0.32 and absf(x-229-17*sin(y*0.052)+y*0.22)>13:
                pine(x+rng.randi_range(-2,2),y)
    road(POINTS[0],POINTS[1])
    road(POINTS[0],POINTS[2])
    road(POINTS[2],POINTS[3])
    for i in 11:
        box(197+i*3,146,3,15,"553f39")
        box(197+i*3,147,2,13,"d5aa70")
        if i % 5 == 0:
            box(197+i*3,144,3,4,"754639")
            box(197+i*3,158,3,4,"754639")
    if chapter >= 10:
        road(POINTS[0],POINTS[4])
        var stable: Vector2i = POINTS[4]
        box(stable.x-17,stable.y-14,34,15,"edc578")
        box(stable.x-10,stable.y-11,20,12,"512f2b")
        for j in 10:
            box(stable.x-10-j,stable.y-23+j,20+2*j,1,"8c4330" if j%3 else "bf6840")
        for j in 7:
            box(stable.x-22+j*7,stable.y-5,2,8,"66372d")
        box(stable.x-22,stable.y-3,44,2,"cf9858")
    for i in 4:
        var p: Vector2i = POINTS[i]
        box(p.x-23,p.y-6,47,11,"364a3d")
        if i == 1:
            for dx: int in [-12,8]:
                box(p.x+dx,p.y-24,2,24,"503944")
                box(p.x+dx-5,p.y-22,12,12,"ffdf9b")
                box(p.x+dx-3,p.y-20,8,8,"bb4937")
                box(p.x+dx-1,p.y-18,4,4,"ffdf9b")
        elif i == 2:
            # 双排布篷，沿街摆放木柜。
            for dx: int in [-20,2]:
                var x: int = p.x+dx
                var y: int = p.y-17 if dx < 0 else p.y-23
                box(x,y,18,p.y-y,"5e3932")
                box(x+2,y+6,14,p.y-y-10,"352536")
                box(x,y+13,18,3,"e6b364")
                for j in 5:
                    var color := "d64f31" if j%2 == 0 else "ffdb89"
                    box(x-1+j*4,y-3,4,9,color)
                    box(x-1+j*4,y+5,4,2,"93372a" if j%2 == 0 else "cb9658")
        else:
            var roof: String = ["ee6642","","f99d45","71bcdb"][i]
            tower(p.x-14,p.y,15,roof)
            tower(p.x+14,p.y,15,roof)
            tower(p.x,p.y,29,roof)
            if i == 3:
                box(p.x-1,p.y-50,2,12,"fce7a0")
                box(p.x-4,p.y-47,8,2,"fce7a0")
            else:
                for j in 5:
                    box(p.x-13+j*6,p.y-10,4,4,"d3b894")
                box(p.x-13,p.y-7,28,7,"99877a")
                box(p.x-3,p.y-7,6,7,"3c3242")
    box(114,88,1,16,"3b3441")
    box(115,88,14,7,"c23839")
    box(115,89,11,2,"ffb746")
    if chapter >= 14:
        for y in 238:
            for x in 400:
                var color := field.get_pixel(x,y)
                if color.g > color.r and color.g > color.b:
                    field.set_pixel(x,y,Color(color.r*1.27,color.g*0.87,color.b*0.88))
    return ImageTexture.create_from_image(field)
