extends SceneTree

const Board = preload("res://battle/map/board.gd")
const Trial = preload("res://core/contracts/trial.gd")
const Art = preload("res://assets/pixel_art.gd")
const Actors = preload("res://assets/vanguard/actors.gd")
const Careers = preload("res://progression/careers.gd")
const Catalog = preload("res://camp/catalog.gd")
const DIRS := [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN]
const POSES := ["idle","walk","start","stop","hover","ready","attack","hurt"]
const SIZE := Vector2i(960,768)
var board := Board.new()
var samples: Array[Dictionary] = []
var failures := 0
var phase := 0.0
var pose := "idle"
var direction := Vector2i.RIGHT
var elapsed := 0
var draws := 0


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, label: String) -> void:
    if not ok:
        failures += 1
        push_error(label)


func populate() -> void:
    check(Actors._style("重甲兵",1,false)==Actors.Style.HEAVY,"职业重甲")
    check(Actors._style("枪兵",1,false)==Actors.Style.LANCE,"持枪")
    check(Actors._style("猎人",3,false)==Actors.Style.BOW,"箭袋")
    check(Actors._style("魔法师",5,false)==Actors.Style.MAGE,"法衣")
    check(Actors._style("剑士",0,false)==Actors.Style.SWORD,"剑带")
    for i in 34:
        var u := Careers.Roster.make(i+1,Vector2i(1+2*(i%7),1+2*floori(i/7.0)))
        check(Actors._identity(u)==i,"身份 %d" % i)
        check((Actors._mount(u,i)>=0)==(u.mounted or u.flying),"初始坐骑 %d" % i)
        samples.append(u)
    for job: String in ["誓约领主","铁血君主","自由统帅","破誓者"]:
        var prince := samples[0].duplicate(true)
        prince.level = 10
        var camp := {"certificates":{"王权之证":1,"失落的契约":1}}
        check(Careers.change(prince,camp,10,job).ok and Actors._identity(prince)==0,job)
        prince.hp = prince.max_hp
        samples.append(prince)
    for key: String in Catalog.MOUNTS:
        var rider := samples[2].duplicate(true)
        rider.mount = key
        check(Actors._mount(rider,2)>=0,key)
        samples.append(rider)
    for armor: String in Actors.SHIELDS:
        var knight := samples[0].duplicate(true)
        knight.armor = armor
        samples.append(knight)
    var promotions := {"游侠":5,"神射手":5,"魔法骑士":7,"大贤者":7,"重装骑士":9,
        "枪术大师":13,"先锋骑士":13,"金翼骑士":15,"圣裁骑士":15}
    for job: String in promotions:
        var index: int = promotions[job]-1
        var promoted := samples[index].duplicate(true)
        promoted.level = 10
        var camp := {"certificates":{"晋升之证":1}}
        check(Careers.change(promoted,camp,10,job).ok and Actors._identity(promoted)==index,job)
        promoted.hp = promoted.max_hp
        samples.append(promoted)
    for weapon: String in ["钢剑","银枪","铁弓"]:
        var armed := samples[0].duplicate(true)
        armed.weapon = weapon
        armed.kind = Careers.Roster.WEAPONS[weapon][0]
        samples.append(armed)
    check(Actors._mount({"role":"飞马骑士"},14)==5,"转飞马")
    check(Actors._mount({"role":"骑士"},14)==0,"飞兵转地面骑士")
    check(Actors._mount({"role":"狮鹫骑士"},0)==7,"转狮鹫")
    check(Actors._mount({"role":"龙骑士"},0)==6,"转龙骑士")


func paint() -> void:
    var start := Time.get_ticks_usec()
    for i in samples.size():
        var point := Vector2(24+48*(i%10),30+48*floori(i/10.0))
        board.draw_rect(Rect2(point-Vector2(24,30),Vector2(48,48)),Color("403950"))
        board._unit(samples[i],point,pose,phase,direction)
    elapsed += Time.get_ticks_usec()-start
    draws += 1


func save(shot: Image, label: String) -> void:
    var path := OS.get_environment("TEMP").path_join("m15-actors-"+label+".png")
    check(shot.get_size()==SIZE and shot.save_png(path)==OK,path)
    print(path)


func run() -> void:
    var real := DisplayServer.get_name() != "headless"
    root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
    root.size = SIZE
    populate()
    var old := samples.duplicate(true)
    root.add_child(board)
    board.scale = Vector2(2,2)
    board._beat.paused = true
    board.set_art(Art.new())
    board.actors = Actors.new()
    board.refresh({"rows":Trial.ROWS,"units":samples.slice(0,34),"selected":{},"target":{},
        "hover_cell":Vector2i(0,0),"mode":"busy","moves":[],"attacks":[],"path":[],"show_bars":true})
    await process_frame
    if real:
        await RenderingServer.frame_post_draw
        save(root.get_texture().get_image(),"board")
    board._view.clear()
    board._field.hide()
    board._ranges.hide()
    board.draw.connect(paint)
    for action: String in POSES:
        pose = action
        var frames: Array[Dictionary] = []
        for i in samples.size():
            frames.append({})
        var count := 32 if action in ["walk","idle"] else (24 if action in ["start","stop"] else 4)
        var beats := floori(count/4.0)
        for beat in count:
            phase = ((beat%beats)+0.1)/beats if beats>1 else 0.45
            direction = DIRS[floori(float(beat)/beats)]
            board.queue_redraw()
            if real:
                await RenderingServer.frame_post_draw
                var shot := root.get_texture().get_image()
                if beats>1 and beat==2:
                    save(shot,action)
                var unique := {}
                for i in samples.size():
                    var rect := Rect2i(96*(i%10),96*floori(i/10.0),96,96)
                    var pixels := hash(shot.get_region(rect).get_data())
                    if action=="idle" and beat==0 and unique.has(pixels):
                        print("duplicate ",unique[pixels]," ",i)
                    unique[pixels] = i
                    frames[i][pixels] = true
                if action=="idle" and beat==0:
                    check(unique.size()==samples.size(),"身份、晋升、换乘、盾牌 %d/%d" % [unique.size(),samples.size()])
                if beats>1 and beat%beats==beats-1:
                    for i in frames.size():
                        var minimum := 4 if action=="walk" else 3
                        if action in ["start","stop"]:
                            minimum = 4 if samples[i].flying else 2
                        check(frames[i].size()>=minimum,"%s %s %d 帧数 %d" % [action,direction,i,frames[i].size()])
                        frames[i].clear()
            else:
                await process_frame
        if real and count==4:
            for i in frames.size():
                check(frames[i].size()==4,"%s %d 朝向数 %d" % [action,i,frames[i].size()])
    check(old==samples,"绘制不得修改单位")
    if real:
        check(draws>=128,"实窗绘制")
        print("Board._unit CPU us per batch of ",samples.size(),": ",elapsed/maxi(1,draws))
    print("M15_ACTORS_OK" if failures==0 else "M15_ACTORS_FAILED")
    quit(int(failures>0))
