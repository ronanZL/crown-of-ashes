extends SceneTree

const Board = preload("res://battle/map/board.gd")
const Trial = preload("res://core/contracts/trial.gd")
const Art = preload("res://assets/pixel_art.gd")


class Probe extends RefCounted:
    var frames := {}
    var floors := 0
    var fronts := 0

    func draw(canvas: Node2D, art: RefCounted, unit: Dictionary, center: Vector2,
            pose: String, phase: float, facing: Vector2i, _view: Dictionary) -> void:
        frames[unit.id] = [pose,phase,facing]
        art.draw_unit(canvas,unit,center,pose,phase)

    func floor_fx(_canvas: Node2D, _view: Dictionary, _elapsed: float) -> void:
        floors += 1

    func foreground(_canvas: Node2D, _view: Dictionary, _elapsed: float) -> void:
        fronts += 1


var board := Board.new()
var probe := Probe.new()
var steps: Array[Vector2i] = []
var failed := 0
var fields := 0


func check(ok: bool, message: String) -> void:
    if not ok:
        push_error(message)
        failed += 1


func _initialize() -> void:
    run.call_deferred()


func run() -> void:
    var army := Trial.roster()
    var u: Dictionary = army[0]
    army[1].acted = true
    army[3].hp = 10
    var snapshot := army.duplicate(true)
    var dest := Vector2i(5,3)
    var path := Board.path_to(u,dest,army,Trial.ROWS)
    var view := {"rows":Trial.ROWS,"units":army,"selected":u,"target":{},"hover_cell":dest,
        "moves":Board.reachable(u,army,Trial.ROWS),"attacks":[Vector2i(6,3)],"path":path,
        "extra_reach":[Vector2i(5,2),Vector2i(6,4),Vector2i(6,5)],
        "danger":[dest,Vector2i(6,3),Vector2i(6,2)],"mode":"selected"}
    board.position = Vector2(220,24)
    board.scale = Vector2.ONE*1.75
    root.add_child(board)
    board._beat.paused = true
    board.actors = probe
    board.scenery = probe
    board._field.draw.connect(func() -> void: fields += 1)
    board.footstep.connect(func(_unit: Dictionary, cell: Vector2i) -> void: steps.append(cell))
    board.set_art(Art.new())
    board.refresh(view)
    await process_frame
    check(probe.frames.size() == 9 and probe.frames[1][0] == "start","全员、起手")
    check(probe.frames[2][1] != probe.frames[3][1],"独立相位")
    check(probe.frames[1][2] == path[1]-path[0],"路径首步")
    board._tick()
    board.refresh(view)
    board._tick()
    board._tick()
    await process_frame
    check(probe.frames[1][0] == "ready" and fields == 1,"持续待命、地形复用")
    check(probe.fronts >= 2 and probe.floors >= 2,"环境接线")
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
        var image := root.get_texture().get_image()
        var filename := OS.get_environment("TEMP").path_join("m13-board.png")
        check(image.save_png(filename) == OK,filename)
        print(filename)
        var sample := Vector2i(board.position + Vector2(75,190.5)*1.75)
        var full := image.get_pixelv(sample)
        view.show_bars = true
        board.refresh(view)
        await RenderingServer.frame_post_draw
        var visible := root.get_texture().get_image().get_pixelv(sample)
        check(full != visible and visible.b > 0.8,"满血条开关")
    view.path = []
    for dir: Vector2i in [Vector2i.LEFT,Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN]:
        view.hover_cell = u.pos + dir
        board.refresh(view)
        await process_frame
        check(probe.frames[1][2] == dir,"四向转身")
    view.selected = {}
    view.hover_cell = army[3].pos
    view.mode = "idle"
    board.refresh(view)
    await process_frame
    check(probe.frames[1][0] == "idle" and probe.frames[1][2] == Vector2i.RIGHT,"取消回正")
    check(probe.frames[101][0] == "hover","悬停")
    var route := [Vector2i(6,4),Vector2i(7,4),Vector2i(7,3),Vector2i(8,3)]
    board.play_move(1,route,1.0)
    board.set_process(false)
    board._process(0.5)
    await process_frame
    check(board._tracks[0].tile == "r" and probe.frames[1][2] == Vector2i.UP,"水波和拐弯")
    board._process(0.46)
    await process_frame
    check(probe.frames[1][0] == "stop","落脚")
    board._process(0.06)
    check(steps == route.slice(1),"每格一次脚步")
    view.reduced = true
    view.hidden_ids = [2]
    probe.frames.clear()
    board.refresh(view)
    board.play_move(1,route,0)
    await process_frame
    check(not probe.frames.has(2) and board._tracks.is_empty() and steps.size() == 3,"隐藏、减动和瞬移")
    var elapsed := board._elapsed
    board._tick()
    check(elapsed == board._elapsed,"减动暂停待机")
    board.play_strike({"source":1,"target":101,"damage":8,"hit":true,"crit":false},1.0)
    board.set_process(false)
    board._process(0.4)
    await process_frame
    check(probe.frames[1][0] == "attack" and probe.frames[101][0] == "hurt","攻防姿态")
    check(probe.frames[1][2] == -probe.frames[101][2],"交战相向")
    board._process(0.7)
    check(snapshot == army,"未改规则状态")
    print("M13 board failures=",failed)
    quit(int(failed > 0))
