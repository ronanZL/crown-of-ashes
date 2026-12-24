extends RefCounted

const Actors = preload("res://assets/vanguard/actors.gd")
const Bonds = preload("res://skills/bonds.gd")
const Ledger = preload("res://camp/ledger.gd")
const DARK := "282338"
const WOOD := "79443a"
const LIGHT := "df9557"
const CANVAS := "ffdb93"
const ORIGIN := Vector2(40,136)
const SCALE := 3
var art := Image.create(400,164,false,Image.FORMAT_RGBA8)
var rng := RandomNumberGenerator.new()
var texture: Texture2D
var chapter := -1
var people: Array[int] = []
var group := 0
var topics := {}


func gather(l: Ledger) -> void:
    people.clear()
    topics.clear()
    var c := l.camp
    for id: int in c.order:
        var u: Dictionary = l.members.get(id,{})
        if u.is_empty() or u.get("temporary",false) or u.get("dead",false) or u.get("team",0) != 0:
            continue
        if l.flags.get("absent_%02d" % id,false) or l.flags.get("dead_%02d" % id,false) or Bonds.state(c,id) not in ["","here"]:
            continue
        people.append(id)
    var ready := {}
    if c.get("has_bonds",false) and c.get("relationships",{}).has("pairs"):
        for pair: Dictionary in Bonds.list(c):
            if pair.a not in people or pair.b not in people:
                continue
            for option: Dictionary in pair.choices:
                if option.reason == "":
                    ready[pair.a] = pair.b
                    ready[pair.b] = pair.a
                    break
    for id: int in people:
        var u: Dictionary = l.members[id]
        var destination := l.region(mini(l.cleared+1,19))
        var topic: String = [
            "去%s的路上，我来断后。你们放心走。",
            "下一站是%s。要一起核对行军路线吗？",
            "水囊都灌满了，撑到%s应该够用。",
            "天亮前就得往%s赶。后半夜换我守吧。"
        ][id%4] % destination
        var tag := "行军"
        if l.cleared == 19:
            topic = "一路走到这里，总算能把这堆火守到天亮了。"
        elif l.cleared+1 in Ledger.SPECIAL:
            topic = [
                "柴还够烧一阵。把那段旧事讲完吧。",
                "今晚不用拔营。来听听老兵们讲的往事吧。",
                "老兵们说起当年，连手里的汤凉了都没察觉。",
                "你看，火边还空着个位置。坐下听会儿？"
            ][id%4]
            tag = "往事"
        elif l.cleared == 9:
            topic = "港口的潮气会锈了刀，记得上油。" if l.title(9) == "黄金的港口" else "从北境回来，马蹄里还嵌着碎冰。"
        elif l.cleared == 16:
            topic = "议会散了。明早去%s，一起走吧。" % l.region(17)
        elif l.cleared == 18:
            topic = "明天就是「%s」了。今夜早点歇着吧。" % l.title(19)
        elif l.cleared == 3 and id == 31:
            topic = "白羽飞马认得营门了。明早我先去探路。"
            tag = "归队"
        if u.hp < u.max_hp or u.get("battle",{}).has("injury_cost"):
            topic = "伤口还有些疼。我想先去看看行囊里的药。"
            tag = "伤势"
        elif u.durability == 0:
            topic = "武器磨钝了。还能普攻，战技得等修好再用。"
            tag = "武器"
        if ready.has(id):
            topic = "我和%s还有些话要说。一起去听听吧。" % l.members[ready[id]].name
            tag = "支援"
        topics[id] = [tag,topic]
    group = clampi(group,0,pages()-1)
    if chapter != l.cleared:
        chapter = l.cleared
        build()


func pages() -> int:
    return maxi(1,ceili(people.size()/4.0))


func box(x: int,y: int,w: int,h: int,color: String) -> void:
    art.fill_rect(Rect2i(x,y,w,h),Color(color))


func beam(x: int,y: int,w: int,h: int) -> void:
    box(x,y,w,h,DARK)
    box(x+1,y+1,w-2,h-2,WOOD)
    box(x+1,y+1,w-2,1,LIGHT)


func pine(x: int,y: int,h: int) -> void:
    box(x-1,y-h,3,h,"422d38")
    for i in range(h-3):
        var w := int(i*0.28) + i%6
        box(x-w,y-h+i,2*w+1,1,"192c38")
        box(x-w,y-h+i,w,1,"885039" if chapter >= 14 else "34524a")
        if i%6 == 5:
            box(x-w,y-h+i,3,1,"d99148" if chapter >= 14 else "7b8453")


func shelter(x: int,y: int,roof: String,shade: String,striped: bool = false) -> void:
    for dx in [-23,19]:
        beam(x+dx,y-18,5,19)
    box(x-20,y-18,40,16,"443039")
    for i in 18:
        var w := 10+i
        box(x-w-1,y-34+i,w*2+3,1,DARK)
        box(x-w,y-34+i,w*2,1,roof)
        box(x+int(w*0.4),y-34+i,int(w*0.6)+1,1,shade)
        if striped:
            for j in range(-3,4,2):
                box(x+roundi(j*w/4.0),y-34+i,maxi(2,int(w/4.0)),1,CANVAS)
        elif i%4 == 3:
            box(x-w,y-34+i,w+3,1,shade)
    box(x-28,y-17,56,2,DARK)
    box(x-27,y-17,38,1,LIGHT)


func crate(x: int,y: int) -> void:
    beam(x,y,12,11)
    for i in 8:
        box(x+2+i,y+1+i,1,2,LIGHT)
        box(x+9-i,y+1+i,1,2,"ac6340")


func lamp(x: int,y: int) -> void:
    box(x-2,y-4,5,8,DARK)
    box(x-1,y-3,3,5,"ff9135")
    box(x,y-2,1,3,"fff5af")


func build() -> void:
    rng.seed = 16019
    for y in 164:
        for x in 400:
            var d := absf(fposmod(x+sin(y*0.09)*8,100)-50)
            var path := d < 10 or absf(y-72+sin(x*0.08)*4)<9 or y>118
            var v := sin(x*0.11+y*0.07)+sin(y*0.31)+rng.randf()*0.65+0.4
            var ground := ["3a4840","50563b","68643e","857044"]
            var trail := ["774a3e","92583e","a66a44","bd804e"]
            var col: String = (trail if path else ground)[clampi(int(v+1),0,3)]
            if y < 32:
                col = ["855579","bf6a69","ed9567","ffd080"][y>>3]
                if Vector2(x-198,y-14).length()<10:
                    col = "ffe6a3"
                if y>19+sin(x*0.058)*6+sin(x*0.13)*3:
                    col = "725069"
                if y>25+cos(x*0.082)*4:
                    col = "463954"
            art.set_pixel(x,y,Color(col))
    for x in range(0,400,5):
        if abs(x-200)>32:
            pine(x,36,rng.randi_range(14,34))
    for i in 470:
        var x := rng.randi_range(0,398)
        var y := rng.randi_range(36,163)
        box(x,y,rng.randi_range(1,4),1,"623d39" if i%2 else "cf9458")
    for x in [0,395]:
        for y in range(56,185,18):
            pine(x,y,34)
    for x in [50,150,250,350]:
        box(x-28,52,59,5,"513637")
        box(x-28,107,59,5,"513637")
    # 旗帐、哨门、车队和马棚。
    shelter(50,55,"367084","21435c")
    for i in 16:
        box(30,39+i,17-i,1,CANVAS)
        box(54+i,39+i,16-i,1,"c88b53")
    beam(48,7,3,15)
    box(51,8,14,7,"b2393c")
    box(54,10,5,2,CANVAS)
    for x in [124,169]:
        beam(x,14,8,42)
        lamp(x+3,36)
        box(x-2,13,12,4,"ad5138")
    beam(121,21,59,6)
    for i in 8:
        box(133+i*4,27,2,4+i%2*2,DARK)
    for i in 14:
        var w := roundi(sqrt(196-i*i))
        box(246-w,40-i,2*w+17,1,"af714b")
        box(246-w,40-i,2*w,1,CANVAS)
        box(246+w,40-i,1,1,LIGHT)
        box(246-w,40-i,1,1,DARK)
    box(237,36,14,4,"69433a")
    box(239,33,10,3,"69433a")
    box(241,31,6,2,"69433a")
    beam(227,40,49,8)
    for x in [236,263]:
        for i in range(-6,7):
            for j in range(-6,7):
                if i*i+j*j<=36:
                    art.set_pixel(x+i,50+j,Color(DARK if i*i+j*j>16 else LIGHT))
        box(x-1,49,3,3,WOOD)
    crate(269,36)
    shelter(350,55,"9b503b","67353a")
    for x in [340,355]:
        box(x,39,8,11,LIGHT)
        box(x-3,40,8,6,"f4b765")
        box(x,37,2,3,LIGHT)
        box(x,41,1,1,DARK)
        box(x+6,39,3,9,WOOD)
    beam(326,47,49,5)
    # 锻炉、炊事棚、篝火、条纹商棚。
    beam(58,68,10,22)
    shelter(50,110,"54617a","363951")
    box(48,97,16,11,"99463a")
    box(50,99,12,8,"f87834")
    box(52,102,8,5,"ffdd75")
    box(28,99,15,4,"25253a")
    box(32,103,7,6,"343249")
    box(28,99,15,1,"c3c2aa")
    shelter(150,110,"b96738","783437")
    beam(126,101,48,8)
    for x in [130,139,156]:
        box(x,98,7,3,CANVAS)
        box(x+1,96,5,3,"f39a36")
    lamp(166,96)
    for i in range(24,0,-1):
        for j in range(-i,i+1):
            var w := roundi(sqrt(i*i-j*j)*0.48)
            box(250+j,101-w,1,2*w+1,"c47a40" if i>16 else "eb9240")
    for i in 12:
        box(248+roundi(cos(i*PI/6)*14),99+roundi(sin(i*PI/6)*7),5,4,"51404a")
    beam(240,98,21,5)
    shelter(350,110,"af3942","833449",true)
    beam(328,101,44,8)
    crate(319,99)
    # 柜台后的行商、包头巾与腰带。
    box(346,94,10,7,DARK)
    box(347,95,8,5,"388985")
    box(347,87,8,9,DARK)
    box(348,89,6,6,LIGHT)
    box(349,92,1,1,DARK)
    box(352,92,1,1,DARK)
    box(346,87,10,4,CANVAS)
    box(347,86,8,2,"efb66e")
    box(350,88,2,2,"b23649")
    for x in [336,342,360]:
        box(x,94,3,6,"e9d086")
        box(x-1,96,5,4,"59aa95")
    lamp(370,96)
    texture = ImageTexture.create_from_image(art)


func draw_scene(canvas: Control,l: Ledger,tick: int) -> void:
    canvas.draw_texture_rect(texture,Rect2(ORIGIN,Vector2(1200,492)),false)
    canvas.draw_set_transform(ORIGIN,0,Vector2(3,3))
    for i in 17:
        var w := 8-int(i*0.45)
        var x := 250+roundi(sin(i*0.43+tick)*i*0.26)
        canvas.draw_rect(Rect2(x-w,98-i,2*w,1),Color("fc592e"))
        if i < 11:
            canvas.draw_rect(Rect2(x-w+3,98-i,2*w-6,1),Color("ffdf60"))
    for i in 6:
        var h := (tick*2+i*7)%24
        canvas.draw_rect(Rect2(248+roundi(sin(i+h*0.3)*8),89-h,1,2),Color("ffe286"))
    for i in mini(4,people.size()-group*4):
        var u: Dictionary = l.members[people[group*4+i]]
        Actors.draw(canvas,null,u,Vector2(50+100*i,136),"idle",float((tick+i)%8)/8.0,
            Vector2i.RIGHT if i<2 else Vector2i.LEFT,{})
    canvas.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
