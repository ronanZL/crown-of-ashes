extends SceneTree

const Fx = preload("res://assets/scenery/scenery.gd")
const Art = preload("res://assets/pixel_art.gd")
const Chapters = preload("res://content/chapters.gd")
const March = preload("res://content/march/operations.gd")
const Council = preload("res://content/council/operations.gd")
const Finale = preload("res://content/finale/operations.gd")
const Optional = preload("res://content/optional/operations.gd")
const Trial = preload("res://core/contracts/trial.gd")
const Frontier = preload("res://core/contracts/frontier.gd")

var art := Art.new()
var view: Dictionary
var canvas := Node2D.new()
var failed := false
var elapsed := 0.0
var output: String
var draws := 0


func check(ok: bool, message: String) -> void:
    if not ok:
        failed = true
        push_error(message)


func _initialize() -> void:
    run.call_deferred()


func run() -> void:
    output = OS.get_environment("TEMP").replace("\\","/").path_join("coa-scenery-%d" % OS.get_process_id())
    check(DirAccess.make_dir_recursive_absolute(output) == OK, "output")
    canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    canvas.draw.connect(paint)
    root.add_child(canvas)
    var chapter := Chapters.chapter(0)
    view = {"rows":chapter.rows, "chapter":0, "units":chapter.army, "selected":chapter.army[0],
            "hover_cell":Vector2i(5,2), "reduced":false, "path":[Vector2i(7,2)]}
    var original := view.duplicate(true)
    var layout := Fx._layout(view)
    check(layout.palace and layout.edges.has(Vector2i(5,3)), "column")
    check(layout == Fx._layout(view.duplicate(true)), "cache")
    var fade := Fx._protection(view)
    check(fade[Vector2i(7,1)] == 0.08 and fade[Vector2i(5,2)] == 0.08 and
            fade[Vector2i(9,2)] == 0.27 and fade[Vector2i(7,2)] == 0.14, "fade")
    check(not Fx._snow({"chapter":9,"flags":{"route9":"B"}}) and Fx._snow({"chapter":9}) and
            Fx._snow({"chapter":17,"route":"A"}) and not Fx._snow({"chapter":18,"route":"S"}) and
            Fx._snow({"chapter":107}) and Fx._snow({"chapter":113}), "snow")
    var bridge := {"rows":["b."], "chapter":2}
    check(Fx._layout(bridge).water.is_empty(), "bridge")
    bridge.rows[0] = "r."
    check(Fx._layout(bridge).water.size() == 1, "bridge collapse")
    var first: Image = await capture("palace",0.0)
    var second: Image = await capture("fire",0.41)
    if first:
        check(first.get_data() != second.get_data(), "motion")
    check(view == original, "mutated view")
    view.reduced = true
    first = await capture("still",0.0)
    second = await capture("",1.24)
    if first:
        check(first.get_data() == second.get_data(), "reduced motion")
    view.reduced = false
    for index in [1,2,3,4]:
        if index == 1:
            chapter = Chapters.chapter(1)
            view.rows = chapter.rows
            view.units = chapter.army
        else:
            view.rows = Frontier.rows(index)
            view.units = []
        view.chapter = index
        view.path = []
        view.selected = {}
        view.hover_cell = Vector2i(-1,-1)
        await capture("map%d" % index, 1.5)
    view.rows = Trial.ROWS
    view.chapter = -1
    await capture("", 0.3)
    for index in range(5,20) + range(101,109) + range(111,117):
        var routes := ["A","B","C","S"] if index in [17,18,19] else (["A","B"] if index == 9 else [""])
        for route: String in routes:
            art.route = route
            view.chapter = index
            view.flags = {"route":route, "route9":route}
            if index < 11:
                view.rows = March.rows(index,view.flags)
            elif index < 17:
                view.rows = Council.rows(index,view.flags)
            elif index < 20:
                view.rows = Finale.rows(index,view.flags)
            else:
                view.rows = Optional.rows(index,view.flags)
            check(not view.rows.is_empty(), "map %d%s" % [index,route])
            var label := "map%d%s" % [index,route] if index in [9,14,113] else ""
            await capture(label, 0.8)
    check(draws >= 48, "draw callbacks")
    check(Fx._cache.size() <= 4, "bounded cache")
    print("Scenery checks ", "failed" if failed else "passed", " ", draws, " draws ", output)
    quit(1 if failed else 0)


func capture(label: String, t: float) -> Image:
    elapsed = t
    art.chapter = view.chapter
    var size := Vector2(view.rows[0].length(),view.rows.size())*32
    canvas.scale = Vector2.ONE * minf(1280/size.x,720/size.y)
    canvas.position = ((Vector2(1280,720) - size*canvas.scale)*0.5).round()
    canvas.queue_redraw()
    await process_frame
    if DisplayServer.get_name() == "headless":
        await process_frame
        return null
    await RenderingServer.frame_post_draw
    if label == "" and not view.reduced:
        return null
    var frame := root.get_texture().get_image()
    if label != "":
        check(frame.save_png(output.path_join(label+".png")) == OK, "save")
    return frame


func paint() -> void:
    draws += 1
    art.draw_field(canvas, view.rows)
    Fx.floor_fx(canvas, view, elapsed)
    for unit: Dictionary in view.units:
        art.draw_unit(canvas,unit,Vector2(unit.pos*32)+Vector2(16,16),"idle",0.0)
    Fx.foreground(canvas, view, elapsed)
