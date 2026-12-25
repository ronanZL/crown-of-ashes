extends SceneTree

const Prince = preload("res://battle/duel/prince.gd")
const Rhythm = preload("res://battle/duel/rhythm.gd")
const Scene = preload("res://scenes/start.tscn")
var art := Prince.new()
var canvas: Node2D
var font := SystemFont.new()


func _initialize() -> void:
    run.call_deferred()


func run() -> void:
    var main := Scene.instantiate()
    root.add_child(main)
    await process_frame
    var game = main.session
    game.hud.choose("gallery")
    await create_timer(0.35).timeout
    game.hud.choose("arena_defeat")
    game.hud.choose("arena_play")
    var duel = game.duel
    duel.set_process(false)
    if duel.victory!="cool" or duel.prince.density!=Prince.EDGE:
        quit(1)
        return
    duel.elapsed = duel.victory_start+duel.victory_duration*0.96
    duel.queue_redraw()
    if DisplayServer.get_name()=="headless":
        print("STANCE_GAME_OK")
        quit()
        return
    await RenderingServer.frame_post_draw
    if root.get_texture().get_image().save_png("user://stance-game.png")!=OK:
        quit(1)
        return
    duel.skip()
    main.queue_free()
    await process_frame
    root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
    root.size = Vector2i(1260,795)
    font.font_names = PackedStringArray(["Microsoft YaHei","SimHei"])
    canvas = Node2D.new()
    canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    root.add_child(canvas)
    canvas.draw.connect(paint)
    await process_frame
    await RenderingServer.frame_post_draw
    var error := root.get_texture().get_image().save_png("user://stance-sheet.png")
    if error==OK: print("STANCE_GAME_OK")
    quit(error)


func paint() -> void:
    canvas.draw_rect(Rect2(0,0,1260,795),Color("121b30"))
    var beat := Rhythm.new("sword",{"one_hand":true,"hit":true,"crit":false},0)
    for row in 3:
        var y := row*257+14
        var ink := Color("1a2946") if row==2 else Color("ffd48e")
        canvas.draw_rect(Rect2(16,y,1228,251),[Color("293859"),Color("373957"),Color("b6c9e4")][row])
        canvas.draw_string(font,Vector2(38,y+30),["艾德里安    /    击倒收势","五种胜姿","剪影检查"][row],0,-1,18,ink)
        canvas.draw_line(Vector2(38,y+211),Vector2(1220,y+211),Color("8291ad"))
        art.prepare(Prince.SILHOUETTE if row==2 else Prince.EDGE)
        for j in 5:
            var x := 167+j*239
            var key: String = "cool" if row==0 else ["cool","critical","boss","tired","somber"][j]
            var phase: float = [0.18,0.37,0.54,0.72,1.0][j] if row==0 else 1.0
            art.draw(canvas,Vector2(x,y+211),0.46,1,"idle",0,beat,0,key,phase,true)
            var caption: String = (["转身","提剑","甩剑","卸力","站定"] if row==0 else ["普通","暴击","首领","疲惫","旧友"])[j]
            canvas.draw_string(font,Vector2(x-45,y+235),caption,0,-1,16,ink)

