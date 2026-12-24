extends SceneTree

const Actors = preload("res://assets/vanguard/actors.gd")
const Roster = preload("res://progression/roster.gd")
const DIRS := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const CELL := Vector2i(112,112)
var layer := Node2D.new()
var units: Array[Dictionary] = []
var direction := Vector2i.RIGHT
var pose := "idle"
var phase := 0.0
var reduced := false
var failures := 0
var draws := 0


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, label: String) -> void:
    if not ok:
        failures += 1
        push_error(label)


func cell(i: int) -> Vector2i:
    return Vector2i(i%8, floori(i/8.0))*CELL


func paint() -> void:
    draws += 1
    for i in units.size():
        var point := Vector2(cell(i))/2.0 + Vector2(28,36)
        layer.draw_rect(Rect2(point-Vector2(28,36),Vector2(56,56)),Color("37354c"))
        Actors.draw(layer,null,units[i],point,pose,phase,direction,{"reduced":reduced,"chapter":0})


func run() -> void:
    var real := DisplayServer.get_name() != "headless"
    root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
    root.size = Vector2i(896,560)
    layer.scale = Vector2(2,2)
    layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    for i in 34:
        var unit := Roster.make(i+1,Vector2i.ZERO)
        check(Actors._identity(unit)==i,"角色 %d" % i)
        units.append(unit)
    for id in [1,3,15,21,30,34]:
        var weak := Roster.make(id,Vector2i.ZERO)
        weak.hp = 1
        units.append(weak)
    var before := units.duplicate(true)
    root.add_child(layer)
    layer.draw.connect(paint)
    await process_frame
    for face: Vector2i in DIRS:
        direction = face
        for action: String in ["idle","walk","hurt","reduced"]:
            reduced = action == "reduced"
            pose = "idle" if reduced else action
            var frames: Array[Dictionary] = []
            for i in units.size():
                frames.append({})
            for beat in (2 if reduced else 8):
                phase = 0.55*beat if reduced else (beat+0.25)/8.0
                layer.queue_redraw()
                if not real:
                    await process_frame
                    continue
                await RenderingServer.frame_post_draw
                var shot := root.get_texture().get_image()
                check(shot.get_size()==root.size,"截图尺寸")
                if beat == 3:
                    var path := OS.get_environment("TEMP").path_join("m16-%s-%d.png" % [pose,DIRS.find(face)])
                    check(shot.save_png(path)==OK,path)
                for i in units.size():
                    var region := Rect2i(cell(i),CELL)
                    frames[i][hash(shot.get_region(region).get_data())] = true
            if real:
                for i in units.size():
                    var count := frames[i].size()
                    var minimum := 4 if action in ["walk","hurt"] else 3
                    check(count==1 if reduced else count>=minimum,
                        "%s %s #%d 帧数 %d" % [action,face,i+1,count])
    check(draws>=104,"绘制次数 %d" % draws)
    check(before==units,"绘制修改了单位")
    print("M16 actor real=",real," draws=",draws," failures=",failures)
    quit(int(failures>0))
