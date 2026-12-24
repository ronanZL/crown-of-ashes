extends "res://ui/dusk.gd"

# Background and planks are baked once. The board and the fighters can then
# travel independently during the camera move without rasterizing the sky again.
func landscape() -> Texture2D:
    render(false)
    for edge in [0, 639]:
        for i in 35:
            var x := clampi(edge + roll(-85,85), 15, 624)
            pine(x,252,roll(44,110) - (absi(x-edge) >> 1), Color("16162e"))
    # Glints on the river, upstream from the bridge.
    for i in 210:
        var x := roll(150,475)
        var y := roll(220,243)
        rect(x,y,roll(2,12),1,Color("eda070") if absi(x-389)<23 else Color("9f738a"))
    rect(0,244,640,116,Color("38243a"))
    for i in 15:
        var y := 245+i*7
        var x := -roll(0,115)
        while x<640:
            var w := roll(80,170)
            var lit := Color("a45b48").lerp(Color("47283a"),i/15.0+roll(-5,5)*0.015)
            rect(x,y,w-1,6,lit)
            rect(x,y,w-1,1,lit.lightened(0.22))
            for j in 9:
                rect(x+roll(0,w-25),y+roll(1,5),roll(3,22),1,lit.darkened(0.15))
            for end in [x+3,x+w-6]:
                rect(end,y+2,2,2,Color("392538"))
            x += w
    for x in 640:
        var shadow := pow(absf(x-320.0)/320.0,2.0)
        for y in range(244,350):
            pic.set_pixel(x,y,pic.get_pixel(x,y).lerp(Color("12142b"),0.52*shadow+0.26*(y-244)/106.0))
    # Stone coping and low wooden guardrail.
    for y in [219,234,244]:
        rect(0,y,640,5,Color("26192c"))
        rect(0,y,640,1,Color("ed9663"))
        rect(0,y+1,640,2,Color("774047"))
    for x in range(20,640,60):
        rect(x-5,212,10,36,Color("201a30"))
        rect(x-4,214,5,31,Color("754047"))
        rect(x-7,210,14,6,Color("43273a"))
        rect(x-7,210,14,1,Color("ffbe77"))
        rect(x-5,216,10,2,Color("22192f"))
        rect(x-5,220,10,1,Color("bc745c"))
    for i in 16:
        var x := i*40
        rect(x,330,39,20,Color("201a30"))
        rect(x,330,39,2,Color("593344"))
        rect(x+1,333,38,4,Color("35233a"))
    rect(0,337,640,23,Color("101629"))
    return ImageTexture.create_from_image(pic)
