extends SceneTree

const Board = preload("res://battle/map/board.gd")
const Overlay = preload("res://battle/map/m13/overlay.gd")
const Trial = preload("res://core/contracts/trial.gd")
const Art = preload("res://assets/pixel_art.gd")
const Actors = preload("res://assets/vanguard/actors.gd")

var failures := 0
var fields := 0
var ranges := 0


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, label: String) -> void:
    if not ok:
        failures += 1
        push_error(label)


func run() -> void:
    var board := Board.new()
    root.add_child(board)
    board.position = Vector2(220,24)
    board.scale = Vector2.ONE * 1.75
    board._beat.paused = true
    board._field.draw.connect(func() -> void: fields += 1)
    board._ranges.draw.connect(func() -> void: ranges += 1)
    board.set_art(Art.new())
    board.actors = Actors.new()
    var units := Trial.roster()
    var actor: Dictionary = units[0]
    actor.mov = 7
    units[1].acted = true
    var enemy: Dictionary = units[3]
    var snapshot := units.duplicate(true)
    var dest := Vector2i(6,4)
    var waypoint := Vector2i(4,5)
    var path := [actor.pos,Vector2i(3,5),waypoint,Vector2i(5,5),Vector2i(6,5),dest]
    var heat := {}
    for x in range(4,10):
        for y in range(1,6):
            heat[Vector2i(x,y)] = clampi(x-3,1,3)
    var view := {"rows":Trial.ROWS,"units":units,"selected":actor,"hover_cell":dest,
        "moves":Board.reachable(actor,units,Trial.ROWS),"attacks":[enemy.pos],"target":{},
        "danger":[actor.pos],"path":path,"mode":"selected","waypoint":waypoint,
        "pins":[enemy.id],"pinned_moves":Board.reachable(enemy,units,Trial.ROWS),"heat":heat}
    board.refresh(view)
    await process_frame
    check(board._shown == 2 and board._focus == dest,"首次显示首步")
    board._tick()
    board.refresh(view)
    check(board._shown == 3,"同一路线不重播")
    check(Overlay.threat(view,actor.pos) == 0 and Overlay.threat(view,dest) == 3,"热图替换旧危险区")
    check(Overlay.threat({"danger":[dest]},dest) == 1,"旧版危险区")
    for i in 6:
        board._tick()
    await process_frame
    check(board._shown == path.size() and fields == 1 and ranges == 1,"逐格展开且复用地形和范围")
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
        var shot := root.get_texture().get_image()
        var file := OS.get_environment("TEMP").path_join("m15-cursor.png")
        check(shot.save_png(file) == OK,"实窗截图")
        print(file)
        var sample := Vector2i(board.position+(board._center(waypoint)+Vector2(3,0))*board.scale)
        check(shot.get_pixelv(sample).is_equal_approx(Overlay.GREEN),"途经点可见")
        var lock := Vector2i(board.position+(board._center(enemy.pos)+Vector2(-8,-8))*board.scale)
        check(shot.get_pixelv(lock).is_equal_approx(Overlay.VIOLET),"锁定徽章可见")
        var fee := Vector2i(board.position+(board._center(path[4])+Vector2(6,9))*board.scale)
        check(shot.get_pixelv(fee).is_equal_approx(Overlay.GOLD),"林地费用图标可见")
    heat[dest] = 2
    board.refresh(view)
    await process_frame
    check(fields == 1 and ranges == 2,"原地改变威胁数刷新范围")
    view.pinned_moves.clear()
    view.heat.clear()
    board.refresh(view)
    await process_frame
    check(ranges == 3 and Overlay.threat(view,actor.pos) == 0,"清空热图和敌方移动范围")
    path[3] = Vector2i(4,4)
    path.resize(4)
    board.refresh(view)
    check(board._shown == 3,"改道保留公共段")
    for kind: String in ["accept","cancel","blocked"]:
        board.feedback(dest,kind)
        await process_frame
        check(board._effect == kind and board._effect_cell == dest,"反馈 "+kind)
        for i in 10:
            board._tick()
        check(board._effect == "" and not board.is_processing(),"反馈结束")
    view.mode = "busy"
    view.path = []
    view.selected = {}
    view.waypoint = Board.OUT
    board.refresh(view)
    var walk := [Vector2i(5,5),Vector2i(6,5),Vector2i(6,4),Vector2i(6,3),Vector2i(7,3),Vector2i(7,4)]
    board.play_move(actor.id,walk,1.0)
    board.set_process(false)
    board._process(1.0)
    await process_frame
    check(board._tracks.size() == 5,"五种地表足迹")
    var surfaces := ["f",".","=","b","r"]
    for i in board._tracks.size():
        check(board._tracks[i].tile == surfaces[i],"足迹地表顺序")
    for i in 10:
        board._tick()
    await process_frame
    check(board._tracks.is_empty(),"足迹消退")
    view.mode = "selected"
    view.selected = actor
    view.path = path
    view.reduced = true
    path.append(Vector2i(5,4))
    board.refresh(view)
    var clock := board._elapsed
    board.feedback(dest,"blocked")
    for i in 10:
        board._tick()
    check(board._shown == path.size() and board._elapsed == clock and board._effect == "","减动静态反馈")
    check(snapshot == units,"未改单位数据")
    board.refresh({})
    check(board._preview.is_empty() and board._tracks.is_empty(),"清屏")
    print("M15 cursor failures=",failures)
    quit(int(failures != 0))
