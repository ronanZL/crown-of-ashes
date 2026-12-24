extends "res://ui/dusk.gd"

# 同一舞台脚底线，背景按章节缓存。所有随机细节只用场景自己的随机流。
func landscape(chapter: int) -> Texture2D:
    rng.seed = 9087
    if chapter == 0:
        courtyard()
    else:
        road()
    rect(0,335,640,25,Color("101629"))
    rect(0,335,640,1,Color("936043"))
    return ImageTexture.create_from_image(pic)


func masonry(y: int, stride: int, height: int, color: Color) -> void:
    var x := -roll(0,stride)
    while x < 640:
        var block := color.lightened(roll(0,8)*0.01)
        rect(x,y,stride-1,height-1,block)
        rect(x,y,stride-1,1,block.lightened(0.11))
        rect(x+1,y+1,1,height-2,block.lightened(0.05))
        for i in 4:
            rect(x + roll(0,stride-7), y+roll(2,height-3), roll(1,6), 1,block.darkened(0.13))
        x += stride


func courtyard() -> void:
    pic.fill(Color("101328"))
    for i in 17:
        masonry(i*14,38,14,Color("282745"))
    for x in range(20,640,100):
        # 尖拱窗和两侧石柱。
        for j in 121:
            var width := mini(23, j / 2)
            rect(x-width,74+j,width*2,1,Color("101429"))
            if width > 5:
                var light := Color("662942").lerp(Color("fb7c39"),j/126.0)
                rect(x-width+4,74+j,width*2-8,1,light)
        for j in [-10,0,10]:
            rect(x+j-2,87+absi(j),4,108-absi(j),Color("181934"))
        for j in [119,156,193]:
            rect(x-23,j,46,4,Color("181934"))
        var p := x+50
        rect(p-15,50,30,188,Color("15152a"))
        rect(p-12,50,20,182,Color("4a4058"))
        rect(p-9,55,4,170,Color("846073"))
        for j in [67,74,210,222,233]:
            rect(p-21,j,42,8,Color("171833"))
            rect(p-19,j,38,4,Color("62475a"))
            rect(p-19,j,38,1,Color("df885a"))
        rect(p-12,82,24,78,Color("791f36"))
        for j in 12:
            rect(p-j,106+j,2*j,1,Color("edaf56"))
            rect(p-j,130-j,2*j,1,Color("edaf56"))
            rect(p-12+j,160+j,24-2*j,1,Color("791f36"))
    for i in 9:
        masonry(242+i*11,60+i*6,11,Color("37334e").darkened(i*0.058))
    for x in [70,270,370,570]:
        rect(x-3,190,6,25,Color("170f23"))
        rect(x-10,185,20,6,Color("180f28"))
        for j in 19:
            var w := roll(2,9)
            rect(x-w+roll(-2,2),166+j,2*w,1,Color("f74315"))
        rect(x-4,174,8,12,Color("fff190"))
        for y in range(126,241):
            for col in range(x-48,x+48):
                var light := exp(-Vector2(col-x,y-179).length()/19.0)
                pic.set_pixel(col,y,pic.get_pixel(col,y).lerp(Color("ff8924"),light*0.62))
        for j in 20:
            rect(x+roll(-17,17),roll(115,164),1,2,Color("ffb950"))


func road() -> void:
    for y in 242:
        rect(0,y,640,1,Color("476798").lerp(Color("ffe0a8"),y/242.0))
    for i in 60:
        rect(roll(0,640),roll(75,172),roll(10,74),roll(1,4),Color("f2e3c8"))
    ridge(0,Color("697e8c"))
    ridge(1,Color("49655d"))
    for i in 70:
        pine(roll(0,639),233,roll(28,85),Color("324944"))
    rect(0,227,640,115,Color("6b783c"))
    for x in [42,235,410,592]:
        rect(x-43,168,86,69,Color("ac7252"))
        for j in range(-43,44,14):
            rect(x+j,173,4,66,Color("4c3441"))
        for j in 47:
            var width := j+7
            rect(x-width,131+j,2*width,1,Color("8f4737") if j%7 else Color("c87348"))
        rect(x-54,178,108,6,Color("402b32"))
        rect(x-15,194,30,45,Color("392737"))
        for j in [-33,22]:
            rect(x+j,193,12,18,Color("ffbd64"))
            rect(x+j+5,193,2,18,Color("513440"))
    for x in range(0,640,41):
        rect(x,216,6,30,Color("44323b"))
        rect(x,216,6,2,Color("ffce88"))
    for y in [221,232]:
        rect(0,y,640,5,Color("674537"))
        rect(0,y,640,1,Color("f4b774"))
    for x in 640:
        rect(x,249+roll(-3,3),1,95,Color("a57750"))
    for i in 1600:
        rect(roll(0,639),roll(240,340),roll(1,13),roll(1,2),Color("bc915c") if i%2 else Color("845846"))
