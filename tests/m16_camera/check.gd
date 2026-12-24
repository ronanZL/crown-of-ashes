extends SceneTree

const Board = preload("res://battle/map/board.gd")
const Art = preload("res://assets/pixel_art.gd")
const Actors = preload("res://assets/vanguard/actors.gd")
const Trial = preload("res://core/contracts/trial.gd")
const DIMS := Vector2(15,12)
const BOUNDS := Rect2(40,30,640,480)

var board := Board.new()
var failures := 0
var changes := 0
var units := Trial.roster()
var dest := Vector2i(5,4)
var view := {"rows":Trial.ROWS,"bounds":BOUNDS,"units":units,"selected":units[0],
    "target":{},"hover_cell":dest,"mode":"selected","moves":Board.reachable(units[0],units,Trial.ROWS),
    "path":[units[0].pos,Vector2i(3,5),Vector2i(4,5),Vector2i(4,4),dest],
    "attacks":[Vector2i(6,3),Vector2i(6,4),Vector2i(6,5)],"heat":{},
    "healing_cells":[units[2].pos],"risk":{"lethal":true},"reduced":true}


func check(ok: bool, label: String) -> void:
    if not ok:
        failures += 1
        push_error(label)


func _initialize() -> void:
    run.call_deferred()


func run() -> void:
    var parent := Node2D.new()
    root.add_child(parent)
    parent.position = BOUNDS.position
    parent.add_child(board)
    board._beat.paused = true
    board.set_art(Art.new())
    board.actors = Actors.new()
    board.camera_changed.connect(func() -> void: changes += 1)
    for x in range(4,9):
        for y in range(2,6):
            view.heat[Vector2i(x,y)] = x-3
    var snapshot := view.duplicate(true)
    board.refresh(view)
    var anchor := BOUNDS.get_center()
    board.camera_zoom(0,anchor,BOUNDS,DIMS)
    check(board.scale.x == 1.25 and board.position == Vector2(20,0),"适配居中")
    var point := board.to_local(anchor)
    for level in [1,2,3]:
        board.camera_zoom(level,anchor,BOUNDS,DIMS)
        check(board.scale.x == mini(level+1,3) and board.to_local(anchor).is_equal_approx(point),"锚点与整倍数")
    check(changes == 3,"变换才通知 HUD")
    board.camera_pan(Vector2.ZERO,BOUNDS,DIMS)
    board.camera_follow(Vector2(5,2))
    check(board.position == Vector2(-93,0) and not board.is_processing(),"减动即停")
    view.reduced = false
    board.camera_pan(Vector2.ZERO,BOUNDS,DIMS)
    board.camera_follow(Vector2(5,2))
    board._process(1.0/60)
    check(board.position.x < 0 and board.position.x > -93 and board.position == board.position.round(),"提前平滑滚动")
    for i in 40:
        board._process(1.0/60)
    check(board.position.x == -93 and not board.is_processing(),"像素收敛并停止处理")
    board.camera_follow(Vector2(14,11))
    check(BOUNDS.has_point(board.to_global(board._center(Vector2i(14,11)))),"跳格当帧可见")
    board.camera_pan(Vector2.ZERO,BOUNDS,DIMS)
    board.camera_follow(Vector2(5,2))
    for i in 120:
        board.camera_observe(Vector2(0.03,0),1.0/120)
    check(board.position == Vector2(-26,0) and not board.is_processing(),"手动接管与亚像素积累")
    board.camera_observe(Vector2.ONE,3)
    check(board.position == Vector2(-800,-672),"观察边界")
    var event := InputEventMouseMotion.new()
    event.position = board.to_global(board._center(Vector2i(14,11)))
    check(board._cell(event) == Vector2i(14,11),"观察后鼠标反算")
    board.walking_at.connect(board.camera_follow)
    board.play_move(1,[Vector2i(2,5),Vector2i(3,5)],0.2)
    for i in 60:
        board._process(1.0/60)
    check(board.position.x > -800 and not board.is_processing(),"走路结束后镜头独立停稳")
    view.reduced = true
    check(view == snapshot,"观察和跟随保留选格与输入字典")
    if DisplayServer.get_name() != "headless":
        parent.position = Vector2.ZERO
        view.bounds = Rect2(0,0,1280,720)
        board.camera_zoom(1,Vector2(480,360),view.bounds,DIMS)
        board.camera_pan(Vector2.ZERO,view.bounds,DIMS)
        board.refresh(view)
        await pixels()
    board.refresh({})
    print("M16 camera failures=",failures)
    quit(int(failures > 0))


func pixels() -> void:
    await RenderingServer.frame_post_draw
    var before := root.get_texture().get_image()
    var face := Rect2i(Vector2i(board.to_global(board._center(units[0].pos)))-Vector2i(14,20),Vector2i(28,20))
    var badge := Vector2i(board.to_global(board._center(dest)+Vector2(-10,5)))
    check(before.get_pixelv(badge) == Color.WHITE,"致命角标")
    var cross := Vector2i(board.to_global(Vector2(units[2].pos)*32+Vector2(5,5)))
    check(before.get_pixelv(cross) == Board.Overlay.GREEN,"骑士治疗十字")
    var edge := Vector2i(board.to_global(Vector2(6,3)*32+Vector2(2,16)))
    check(before.get_pixelv(edge) == Board.Overlay.RED,"攻击内侧红边")
    for i in 3:
        var start := Vector2(4+i,2)*32
        for mark in i+1:
            var sample := Vector2i(board.to_global(start+Vector2(5+mark*4,26)))
            check(before.get_pixelv(sample) == Board.Overlay.HOT[i],"分级威胁斜纹")
    for kind: String in ["accept","cancel","blocked"]:
        board.feedback(units[0].pos,kind)
        await RenderingServer.frame_post_draw
        var shot := root.get_texture().get_image()
        check(shot.get_region(face).get_data() == before.get_region(face).get_data(),"反馈避开脸 "+kind)
        check(shot.get_data() != before.get_data(),"反馈可见 "+kind)
        if kind == "accept":
            check(shot.save_png(OS.get_environment("TEMP").path_join("m16-camera.png")) == OK,"窗口截图")
    view.risk.lethal = false
    board.refresh(view)
    await RenderingServer.frame_post_draw
    check(root.get_texture().get_image().get_pixelv(badge) != Color.WHITE,"取消风险后移除角标")
