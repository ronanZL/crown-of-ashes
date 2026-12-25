extends SceneTree

const Scene = preload("res://scenes/start.tscn")
const Match = preload("res://campaign/match.gd")
const Prince = preload("res://battle/duel/prince.gd")
const Rhythm = preload("res://battle/duel/rhythm.gd")
const IDS := [1,2,11]
const NAMES := ["艾德里安","罗兰","凯尔"]
const CUTS := [["strike","second"],["strike","follow"],["critical","draw"],
    ["critical","finish"],["strike","miss"],["strike","","riposte"]]
const CLOSE := ["cool","critical","boss","tired","somber"]
var fails := 0
var picture := false
var folder := ""
var frame := 0
var artists: Array[Prince] = []
var canvas: Node2D
var font := SystemFont.new()


func _initialize() -> void:
    call_deferred("run")


func check(ok: bool, msg: String) -> void:
    if not ok:
        push_error(msg)
        fails += 1


func shot(key: String) -> void:
    await RenderingServer.frame_post_draw
    check(root.get_texture().get_image().save_png(folder+"/"+key+".png")==OK,key)


func run() -> void:
    picture = DisplayServer.get_name()!="headless"
    var movie := picture and "--reel" in OS.get_cmdline_user_args()
    folder = ProjectSettings.globalize_path("user://m19a")
    DirAccess.make_dir_recursive_absolute(folder)
    var main := Scene.instantiate()
    root.add_child(main)
    await process_frame
    var game: Match = main.session
    var duel := game.duel
    var hud := game.hud
    var rng := game.rng.state
    hud.choose("gallery")
    await create_timer(0.35).timeout
    hud.choose("arena_mount")
    for i in 3:
        if i>0: hud.choose("arena_sword")
        var unit: Dictionary = game.arena.fighter()
        check(unit.id==IDS[i] and unit.kind=="sword" and not unit.get("mounted",false),"步剑换人 %d"%i)
        if picture: await shot("menu%d"%i)
        for k in 11:
            hud.choose("arena_pair" if k==0 else ("arena_follow" if k<6 else "arena_defeat"))
            var events := hash(game.arena.sample().events)
            hud.choose("arena_play")
            var art := duel.prince
            if not art.modern() or art.pages.is_empty() or art.hero!=unit.id:
                push_error("未加载独立图集 %d"%unit.id)
                quit(1)
                return
            if k==0:
                var path := "/prince/" if i==0 else "/rig19/hero%d/"%unit.id
                check(path in art.pages[0].resource_path,"角色纹理串用")
                check(art.data.CLIPS==Prince.Edge.CLIPS and art.data.FRAMES.size()==757,"帧序")
                var memory := 0
                for page in art.pages:
                    memory += page.get_width()*page.get_height()*4
                print("HERO ",unit.id," bytes ",memory)
            if k<6:
                var actual := []
                for beat in duel.beats: actual.append(beat.cut)
                check(actual==CUTS[k],"出招顺序 %s"%str(actual))
            else:
                check(duel.victory==CLOSE[k-6],"胜姿 "+duel.victory)
            if movie and k in [0,6]:
                while duel.visible:
                    await shot("%05d"%frame)
                    frame += 1
                    await process_frame
            else:
                duel.set_process(false)
                if picture and k in [0,6,7]:
                    duel.elapsed = duel.beats[1].contact if k==0 else duel.victory_start+duel.victory_duration*.96
                    duel.queue_redraw()
                    await shot("hero%d-%d"%[unit.id,k])
                duel.skip()
            check(hash(duel.records)==events and game.rng.state==rng,"试演写入战局")
        # Separate real battle entry, outside the gallery playback path.
        var sample := game.arena.sample()
        duel.play(game.board,sample.a,sample.b,sample.events,false,false)
        check(duel.prince.modern() and duel.prince.hero==unit.id,"实战入口")
        duel.skip()
    hud.choose("arena_sword")
    check(game.arena.fighter().id==1,"返回王子")
    if picture:
        for id in IDS:
            var art := Prince.new()
            art.select_actor({"team":0,"id":id,"kind":"sword","mounted":false},Prince.EDGE)
            artists.append(art)
        main.queue_free()
        await process_frame
        root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
        root.size = Vector2i(1320,855)
        font.font_names = PackedStringArray(["Microsoft YaHei","SimHei"])
        canvas = Node2D.new()
        canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
        root.add_child(canvas)
        canvas.draw.connect(paint)
        await process_frame
        await shot("lineup")
    if fails==0: print("M19A_OK 33 demos / 3 battle entries / reel ",frame)
    quit(int(fails>0))


func paint() -> void:
    var beat := Rhythm.new("sword",{"one_hand":true,"hit":true,"crit":false},0)
    canvas.draw_rect(Rect2(0,0,1320,855),Color("101827"))
    for j in 4:
        canvas.draw_string(font,Vector2(146+j*320,42),["对峙","斜斩","突刺","收势"][j],0,-1,20,Color("f4d098"))
    for i in 3:
        var y := 66+i*260
        canvas.draw_rect(Rect2(22,y,1276,250),[Color("223757"),Color("363651"),Color("213c43")][i])
        canvas.draw_string(font,Vector2(44,y+33),NAMES[i],0,-1,20,Color("fed28a"))
        canvas.draw_line(Vector2(44,y+223),Vector2(1276,y+223),Color("839ba8"))
        for j in 4:
            beat.cut = "critical" if j==2 else "strike"
            var x: int = [147,427,738,1150][j]
            artists[i].draw(canvas,Vector2(x,y+223),.54,1,"attack" if j in [1,2] else "idle",0,beat,Rhythm.IMPACT,"cool" if j==3 else "",1,true)
