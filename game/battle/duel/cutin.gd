extends RefCounted

const Rhythm = preload("res://battle/duel/rhythm.gd")
const Puppet = preload("res://battle/duel/puppet.gd")
const Portraits = preload("res://assets/portraits/atlas.gd")
const INK := Color("0b1023")
const LIGHT := Color("fff6d9")

# 纹章从中轴向外逐行绘制，亮面、暗面分别用两种色阶。
const SEALS := {
    "anvil": [
        "  #","  ##"," ##"," #","  #","#","           +","         +",
        "+++++++++++","##########","#########","#######","#####","####","###","###","####","#####","#######","#######"],
    "leaf": [
        "#","##","###","# ##","#  ##","#   ##","#    ##","##   ##","# #   ##",
        "#  #  ##","#   ###","#    ##","#    ##","#   ##","#  ##","# ##","###","##","#","#"],
    "dawn": [
        "#", "#", "#    +", "##  +", "## #", "#####    +",
        "#++### ##", "  ++####", "   ++##", "    +###",
        "    +######", "    +###", "   ++##", "  ++####",
        "#++### ##", "#####    +", "## #", "##  +", "#    +", "#", "#"],
    "oath": [
        "#", "###", "+#####", "  ++#####", "#    ++##", "#      ##",
        "##  #  ##", "#####  ##", "##  #  ##", "#      ##", "#  ++  ##",
        "#  +  ##", "#    +##", "#    ##", "#   +##", "#   ##",
        "   +##", "   ##", "  ##", " ##", "#"],
    "rose": [
        "##", "  #", "#  #", "++  #", " +  #  ##", "   ####  #",
        "  ##   + #", " ##  ++  #", "## ##   #", "  # +###",
        "# #  ##", "  # +  #", "##  ++  #", "  ##  + #", " + #    #",
        " +  ####", "   #", "  #   ++", "##  +++", "# ++", "#"],
    "boss": [
        "         #", "        ##", " #      ##", " ##    ##", " ###   ##",
        "# ### ###", "#  #####", "#   ####  #", "##   ##  ##",
        " ###    ##", "  ###  ###", "#   #####", "##    ##", " ##   #  +",
        "  ##    ++", "   ##  ++", "#   # ++", "##   ++", " ## ++", " ###", "  #"],
    "": [
        "#", "##", "##", "# #", "# #", "# #   ##", "# #  ##",
        "# # ##", "# ###  ##", "# ##  ##", "# #  ##", "#   ##",
        "## ##", " ###", "  #", " #", "#"]
}


static func seal(canvas: Node2D, mark: String, hue: Color, a: float, tier: int) -> void:
    var rows: Array = SEALS.get(mark,SEALS[""])
    var size := 6 + tier - (2 if mark=="boss" else 0)
    for y in rows.size():
        var row: String = rows[y]
        for x in row.length():
            if row[x] == " ":
                continue
            for side in [-1,1]:
                if x == 0 and side == 1:
                    continue
                var bright := 0.0 if row[x]=="+" else (0.88 if side<0 else 0.42)
                var pos := Vector2(x*side,y-floori(rows.size()*0.5))*size
                canvas.draw_rect(Rect2(pos,Vector2.ONE*size),Color(hue.lerp(LIGHT,bright),a))


static func gleam(canvas: Node2D, center: Vector2, hue: Color, strength: float) -> void:
    var r := roundi(10*strength)
    if r <= 0:
        return
    canvas.draw_set_transform(center)
    for j in 3:
        var w := r*(9-j*4)
        var h := 2+j*3
        canvas.draw_rect(Rect2(-w,-h,2*w,2*h),Color(hue,0.45*strength))
    canvas.draw_rect(Rect2(-r*6,-2,12*r,4),Color(LIGHT,strength))
    canvas.draw_rect(Rect2(-2,-r*3,4,6*r),Color(LIGHT,strength))


static func draw(duel: Node2D, beat: Rhythm, attacker: int, u: Dictionary) -> void:
    if beat.cue<=beat.start+beat.entry:
        return
    var p := inverse_lerp(beat.start+beat.entry,beat.cue,duel.get("elapsed"))
    var a := smoothstep(0,0.17,p)*(1.0-smoothstep(0.79,1,p))
    if a < 0.001:
        return
    var reduced: bool = duel.get("reduced")
    var motion := 0.5 if reduced else p
    var style := Puppet.Stance.new(u)
    var hue := style.hue if style.mark!="" else (Color("ff8965") if attacker else Color("64e9e0"))
    var mark := style.mark
    if u.team==0 and u.id in [4,5]:
        hue = Color("ffa45e") if u.id==4 else Color("82dfad")
        mark = "anvil" if u.id==4 else "leaf"
    var d := 1 if attacker==0 else -1
    var origin := Vector2(640,382)
    var mirror := Vector2(d,1)
    duel.draw_rect(Rect2(0,114,1280,556),Color(INK,0.92*a))
    duel.draw_set_transform(origin,0,mirror)
    # 阶梯状斜切面，纹章落在进攻方向，背光沿相反方向拉长。
    for i in 40:
        var x := i*32-640
        var y := 40-i*2
        var base := INK.lerp(hue,0.12+0.24*(1.0-absf(i-13)*0.035))
        duel.draw_rect(Rect2(x,y-154,32,308),Color(base,a))
        for side in [-1,1]:
            duel.draw_rect(Rect2(x,y+side*149,32,6),Color(hue,a))
            duel.draw_rect(Rect2(x,y+side*163,32,2),Color(LIGHT,0.78*a))
    duel.draw_set_transform(origin,-0.062*d,mirror)
    for i in 54:
        var x := fmod(i*313.0+motion*(420+170*(i%4)),1740)-1020
        var y := i*73%264-132
        var length := 48+i*79%275
        duel.draw_rect(Rect2(x,y,length,2+i%4*2),Color(hue if i%3 else INK,a*0.36))
    var center := origin+Vector2(270*d,-16)
    duel.draw_set_transform(center,0,mirror)
    for radius in [140,132]:
        var tone := Color(hue,0.62*a) if radius==140 else Color(INK,0.85*a)
        duel.draw_colored_polygon(PackedVector2Array([Vector2.UP*radius,Vector2.RIGHT*radius,
            Vector2.DOWN*radius,Vector2.LEFT*radius]),tone)
    seal(duel,mark,hue,a,beat.tier)
    for side in [-1,1]:
        for j in 3:
            var x: int = side*(160+j*25)
            var r := 9-j*2
            duel.draw_colored_polygon(PackedVector2Array([Vector2(x-r,0),Vector2(x,-r),
                Vector2(x+r,0),Vector2(x,r)]),Color(LIGHT,a))
    var slide := roundf(14*smoothstep(0,0.28,motion)+7*motion-13)*4
    var face := origin+Vector2((-148+slide)*d,0)
    var study: bool = u.team==0 and u.id in range(1,Portraits.COUNT+1)
    var portrait := Portraits.display(u.id,"critical" if study else "resolve",false) if u.team==0 else null
    var shine := a*(0.42 if reduced else 1.0-smoothstep(0.0,0.29,absf(p-0.39)))
    if study:
        var width := 602.0 if beat.chain_mode=="double" else 488.0
        var height := width*portrait.get_height()/portrait.get_width()
        duel.draw_set_transform(face,0,mirror)
        var top := maxf(-263,-height*0.50)
        duel.draw_texture_rect(portrait,Rect2(-width/2.0,top,width,height),false,Color(Color.WHITE,a))
        if beat.chain_mode=="double":
            gleam(duel,center,hue,shine)
    elif portrait:
        duel.draw_set_transform(face,0,mirror*5)
        duel.draw_texture_rect_region(portrait,Rect2(-48,-51,96,92),Rect2(0,0,96,92),Color(Color.WHITE,a))
        var jewels := {"dawn":Vector2(-15,-25),"oath":Vector2(8,-24),"rose":Vector2(-18,-15)}
        if style.mark in jewels:
            gleam(duel,face+jewels[style.mark]*mirror*5,hue,shine)
    else:
        # 敌将披风与盔饰分层，普通士兵沿用各自的头肩和职业配色。
        if style.mark=="boss":
            duel.draw_set_transform(face,0,mirror)
            for i in 40:
                var x := -64-i*16
                var y := 24+mini(i,16)*4+roundf(4*sin(i*0.32-motion*3))*4
                duel.draw_rect(Rect2(x,y,16,206-y),Color("591d39",a))
                duel.draw_rect(Rect2(x,y,16,12),Color("e14a47",a))
                duel.draw_rect(Rect2(x,y+16,16,4),Color(LIGHT,a))
                duel.draw_rect(Rect2(x,y+24,16,26+i*2),Color("99223c",a))
        duel.draw_set_transform(Vector2.ZERO)
        var puppet: Puppet = duel.get("puppet")
        puppet.closeup(duel,u,face,8.0,a)
        if style.mark=="boss" and Puppet.costume(u)==34:
            gleam(duel,face+Vector2(78*d,-56),hue,shine)
    duel.draw_set_transform(origin,0,mirror)
    for i in 40:
        var y := 194-i*2
        duel.draw_rect(Rect2(i*32-640,y,32,280-y),Color(INK,a))
        duel.draw_rect(Rect2(i*32-640,y,32,5),Color(hue,a))
        duel.draw_rect(Rect2(i*32-640,y+10,32,2),Color(LIGHT,a))
    duel.draw_set_transform(Vector2.ZERO)
    if study and beat.chain_mode!="double":
        var line: String = Portraits.CRIES[u.id-1]
        duel.caption(line,center.x,589,29,Color(LIGHT,a))
