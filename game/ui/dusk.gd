extends RefCounted

# Two screen pixels per texel. Render once, using a private random stream.
var pic := Image.create(640, 360, false, Image.FORMAT_RGB8)
var rng := RandomNumberGenerator.new()

func rect(x: int, y: int, w: int, h: int, color: Color) -> void:
    if w > 0 and h > 0:
        pic.fill_rect(Rect2i(x, y, w, h), color)

func roll(a: int, b: int) -> int:
    return rng.randi_range(a, b)

func sky() -> void:
    var colors := [0x111631ff,0x363666ff,0x915383ff,0xf17c72ff,0xffbc72ff,0xffdfa1ff]
    for y in 213:
        var t: float = y / 43.0
        var base := Color.hex(colors[int(t)]).lerp(Color.hex(colors[int(t)+1]), fmod(t, 1.0))
        for x in 640:
            var d := Vector2(x-393,y-151).length()
            pic.set_pixel(x, y, base.lerp(Color("ffcd78"), 0.67 * exp(-d / 69.0)))
    for i in 145:
        var x := roll(0,639)
        var y := roll(0,83)
        rect(x,y,1,1,Color("dbbad0"))
        if i % 14 == 0:
            rect(x-1,y,3,1,Color("fff4bd"))
            rect(x,y-1,1,3,Color("fff4bd"))
    for y in range(-25,26):
        var r := int(sqrt(650-y*y))
        rect(393-r,151+y,2*r+1,1,Color("fff4bd"))
    for i in 46:
        var x := roll(0,640)
        var y := roll(36,169)
        if abs(x-393)<55 and y<155:
            continue
        var shade := Color("413964").lerp(Color("f99479"),(y-36)/140.0)
        var rim := shade.lerp(Color("ffcd83"),0.58)
        for j in 16:
            var dx := roll(-62,62)
            var h := roll(1,4+int((62-abs(dx))*0.24))
            var w := roll(9,46)
            rect(x+dx,y-h,w,h+roll(0,2),rim)
            rect(x+dx,y-h-1,w,h,shade)
            rect(x+dx-8,y+roll(3,8),roll(3,30),1,rim)
    for i in 8:
        var x := roll(313,367)
        var y := roll(98,129)
        for j in 4:
            rect(x-j,y-int(j*0.55),1,1,Color("382948"))
            rect(x+j,y-int(j*0.55),1,1,Color("382948"))

func pine(x: int, y: int, h: int, ink: Color) -> void:
    rect(x,y-h,1,h,ink)
    for j in range(3,h,2):
        var w := int(j*0.18*rng.randf_range(0.5,1.2))
        rect(x-w,y-h+j,w*2+1,2,ink)
        rect(x-w-1,y-h+j+2,2*w+3,1,ink)

func ridge(layer: int, color: Color) -> void:
    var jitter := 0.0
    for x in 640:
        jitter = jitter*0.95 + rng.randf_range(-1.6,1.6)
        var height := absf(x-389.0)*(0.29+0.08*layer)
        var y := int(174 + layer*15 - height*(0.75+0.23*sin(x*0.054+layer)+0.14*cos(x*0.13))+jitter)
        rect(x,y,1,213-y,color)
        if layer>0 and x%3 == 0:
            pine(x,y+2,roll(4,10),color)

func tower(x: int, base: int, w: int, h: int, roof: int, flag: bool = false) -> void:
    var top := base-h
    var left := x-int(w*0.5)
    var dark := Color("26213f")
    var mid := Color("513453")
    var edge := Color("c86858")
    rect(left,top,w,h,dark)
    rect(left,top,int(w*0.37),h,mid)
    rect(left,top,2,h,edge)
    for i in range(top+9,base-3,10):
        for j in range(left+3,left+w-2,5):
            rect(j,i,2,4,Color("ffbb66") if roll(0,3)==0 else Color("171933"))
    for i in [top, top+4, base-7]:
        rect(left-2,i,w+4,3,dark)
        rect(left-2,i,int(w*0.55),1,edge)
    if roof == 0:
        for j in range(left-2,left+w+2,5):
            rect(j,top-3,3,4,dark)
        return
    for i in roof:
        var r := int((w+5)*0.5*pow(float(i)/roof,1.4))
        rect(x-r,top-roof+i,2*r+1,1,dark)
        rect(x-r,top-roof+i,1+int(r*0.65),1,Color("883950"))
        rect(x-r,top-roof+i,1,1,edge)
    rect(x,top-roof-12,1,15,dark)
    if flag:
        for i in 25:
            rect(x+i+1,top-roof-11+int(2*sin(i*0.28)),1,9-int(i*0.27),Color("b82542"))

func castle() -> void:
    for x in range(422,640):
        var y := int(209-43*clampf((x-422)/48.0,0,1)+6*sin(x*0.12)+roll(-3,3))
        rect(x,y,1,213-y,Color("302340"))
        rect(x,y+roll(6,27),1,213-y,Color("191b36"))
    tower(474,173,15,60,30)
    tower(526,171,17,72,35)
    tower(500,168,26,87,41,true)
    tower(492,167,48,45,0)
    tower(462,179,17,42,26,true)
    tower(519,176,21,53,32)
    tower(545,178,15,40,20)
    tower(493,181,13,37,19)
    tower(473,182,14,27,0)
    for i in 58:
        var x := roll(435,568)
        var y := roll(176,201)
        if x+y<645:
            continue
        rect(x,y,roll(2,4),1,Color("ffac57"))
    for x in range(321,451):
        var dx := (x-321)%22-11
        var h := 21-int(sqrt(maxi(0,81-dx*dx))*1.6)
        rect(x,193,1,h,Color("422843"))
        rect(x,192,1,1,Color("cd6956"))
        if dx == 0:
            rect(x,189,1,4,Color("422843"))
    tower(439,210,11,24,16)

func water(menu: bool) -> void:
    for y in range(213,360):
        for x in 640:
            var sample_x := clampi(x+roll(-4,4),0,639)
            var reflection := pic.get_pixel(sample_x, 423-y)
            pic.set_pixel(x,y,reflection.lerp(Color("23214a"),0.32+(y-213)*0.004))
        for i in 12:
            var dx := roll(-110,110)
            var glitter := Color("fff6ab") if abs(dx)<roll(5,31) else Color("f39471")
            rect(393+dx,y,roll(1,12),1,glitter.lerp(Color("302849"),(y-213)*0.006))
    for layer in 3:
        var ink := Color(["262142","161932","0b1023"][layer])
        for x in 640:
            var offset := x-395.0+36*sin(layer*3.8)
            var shore := 88-layer*16
            var taper := maxf(0.0,shore-absf(offset))
            if taper>43:
                continue
            var y := int(253+layer*48-abs(offset)*(0.36+0.05*layer)+9*sin(x*0.039+layer)+roll(-2,2)+taper*0.47)
            var bottom := int(253+layer*48+roll(1,4))
            rect(x,y,1,bottom-y,ink)
            if bottom>y:
                rect(x-2,bottom,roll(2,9),1,ink)
            if taper==0 and roll(0,4)==0:
                pine(x,y+3,roll(6,18)+int(abs(offset)*0.15),ink)
    for x in 640:
        var y := int(347-0.001*(x-392)*(x-392)+6*sin(x*0.05)+roll(-4,4))
        rect(x,y,1,360-y,Color("090f20"))
        if x>580 and x%12==0:
            pine(x,y,roll(100,194),Color("090f20"))
    if not menu:
        return
    for x in 330:
        var opacity := 0.8*(1.0-smoothstep(166,330,x))
        for y in 360:
            pic.set_pixel(x,y,pic.get_pixel(x,y).lerp(Color("091326"),opacity))

func render(menu := true) -> Texture2D:
    rng.seed = 51838
    sky()
    ridge(0,Color("bb6170"))
    ridge(1,Color("824969"))
    ridge(2,Color("553761"))
    castle()
    water(menu)
    return ImageTexture.create_from_image(pic)
