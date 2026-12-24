extends SceneTree

const Land = preload("res://assets/scenery/land.gd")
const Fx = preload("res://assets/scenery/scenery.gd")
const Maps = preload("res://core/contracts/campaign_maps.gd")
const Frontier = preload("res://core/contracts/frontier.gd")

var canvas := Node2D.new()
var view := {"chapter":1,"rows":[".....",".#..f","....."],"reduced":true}
var failed := false


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, message: String) -> void:
    if not ok:
        failed = true
        push_error(message)


func run() -> void:
    check(Land.label(".",0) == "石制地板","palace")
    check(Land.label("#",9,"B") != Land.label("#",9),"port")
    check(Land.label(".",17,"S") != Land.label(".",17,"C"),"final routes")
    for chapter: int in range(-1,20)+range(101,109)+range(111,117):
        var routes := ["A","B","C","S"] if chapter in [17,18,19] else (["A","B"] if chapter == 9 else [""])
        for route: String in routes:
            var labels := {}
            for symbol: String in ".=frb#":
                var label := Land.label(symbol,chapter,route)
                check(not label.is_empty() and label != "未知地形" and not labels.has(label),"label %d%s %s" % [chapter,route,symbol])
                labels[label] = true
    var palace := Fx._layout({"chapter":0,"rows":Maps.PALACE})
    check(Vector3i(7,4,11) in palace.relief.ground,"stairs")
    var fort := Fx._layout({"chapter":4,"rows":Frontier.KEEP})
    check(Vector3i(5,4,8) in fort.relief.roofs and Vector3i(5,4,0) in fort.relief.ground,"wall")
    check(Vector3i(5,4,1) not in fort.relief.ground,"no internal wall")
    var river := {"chapter":2,"rows":Frontier.rows(2)}
    var bridge := Fx._layout(river)
    check(Vector3i(8,4,6) in bridge.relief.ground,"deck")
    river.rows[4] = river.rows[4].replace("bb","rr")
    check(Vector3i(8,4,6) not in Fx._layout(river).relief.ground,"removed deck")
    check(Vector3i(1,1,7) in Fx._layout({"rows":[".=.","rbr",".=."]}).relief.ground,"vertical deck")
    var late := {"chapter":17,"route":"B","rows":[".", "#"]}
    var fence := Fx._layout(late)
    late.route = "S"
    check(fence.relief.roofs.is_empty() and not Fx._layout(late).relief.roofs.is_empty(),"route change")
    var cover := Fx._protection({"walker_cell":Vector2i(1,0),"path":[Vector2i.ZERO]})
    check(cover[Vector2i(1,0)] == 0.14 and cover[Vector2i.ZERO] == 0.14 and cover[Vector2i(2,0)] < 1,"walker")
    if DisplayServer.get_name() != "headless":
        canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
        root.add_child(canvas)
        canvas.draw.connect(paint)
        var base: Image = await capture(Vector2i(-1,-1))
        var roof: Image = await capture(Vector2i(1,0))
        var tree: Image = await capture(Vector2i(4,0))
        check(region(base,1,0) != region(roof,1,0) and region(base,4,0) == region(roof,4,0),"local roof")
        check(region(base,4,0) != region(tree,4,0) and region(base,1,0) == region(tree,1,0),"local tree")
        check(region(base,1,1) == region(roof,1,1),"keep building")
    else:
        canvas.free()
    print("M16_MAP_", "FAIL" if failed else "PASS", " ",DisplayServer.get_name())
    quit(1 if failed else 0)


func region(frame: Image, x: int, y: int) -> PackedByteArray:
    return frame.get_region(Rect2i(x*32,y*32,32,32)).get_data()


func capture(cell: Vector2i) -> Image:
    view.walker_cell = cell
    canvas.queue_redraw()
    await process_frame
    await RenderingServer.frame_post_draw
    return root.get_texture().get_image()


func paint() -> void:
    Fx.floor_fx(canvas,view,0.3)
    Fx.foreground(canvas,view,0.3)
