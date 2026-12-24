extends SceneTree

const Fx = preload("res://assets/scenery/scenery.gd")
const Art = preload("res://assets/pixel_art.gd")
const Frontier = preload("res://core/contracts/frontier.gd")
const Council = preload("res://content/council/operations.gd")
const Chapters = preload("res://content/chapters.gd")

var art := Art.new()
var canvas := Node2D.new()
var view: Dictionary
var elapsed := 0.0
var failed := false
var stress := false
var timings: Array[int] = []
var output := OS.get_environment("TEMP").replace("\\","/").path_join("coa-env15-%d" % OS.get_process_id())


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, label: String) -> void:
    if not ok:
        failed = true
        push_error(label)


func run() -> void:
    canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    canvas.draw.connect(paint)
    root.add_child(canvas)
    check(DirAccess.make_dir_recursive_absolute(output) == OK, "capture directory")
    var probe := {"chapter":9,"flags":{"route9":"B"},"rows":["rb#f",".f#."]}
    var coast := Fx._layout(probe)
    check(not coast.snow and coast.water.size() == 1 and coast.banners.is_empty(), "coast")
    check(coast.leaves.size() == 2, "anchors")
    probe.flags.route9 = "A"
    var north := Fx._layout(probe)
    check(north.banners == PackedVector2Array([Vector2(64,0)]), "fortification")
    check(north.snow and north.leaves.is_empty() and north != coast, "route cache")
    probe.rows[0] = "rr#f"
    check(Fx._layout(probe).water.size() == 2, "bridge collapse")
    probe.chapter = 13
    probe.rows = Council.rows(13,{})
    probe.flags.archive_fire = 1
    check(Fx._layout(probe).fires == [Vector2(336,252)], "archive fire")
    probe.flags.archive_safe = true
    check(Fx._layout(probe).fires.is_empty(), "archive safe")
    var fade := Fx._protection({"target":{"pos":Vector2i(2,3)},"path":[Vector2i.ONE]})
    check(Fx._fade(fade,Vector2(78,100)) == 0.08 and Fx._fade(fade,Vector2(40,40)) == 0.14, "focus")
    for chapter in 5:
        view = {"chapter":chapter,"units":[],"reduced":false}
        if chapter < 2:
            var data := Chapters.chapter(chapter)
            view.rows = data.rows
            view.units = data.army
        else:
            view.rows = Frontier.rows(chapter)
        var original := view.duplicate(true)
        art.chapter = chapter
        var first: Image = await capture(0.4)
        var next: Image = await capture(1.65)
        if first:
            check(first.get_data() != next.get_data(), "animated %d" % chapter)
            check(first.save_png(output.path_join("chapter%d.png" % chapter)) == OK, "save png")
        check(view == original, "read only")
        view.reduced = true
        first = await capture(0.4)
        next = await capture(1.65)
        if first:
            check(first.get_data() == next.get_data(), "reduced %d" % chapter)
    stress = true
    var rows: Array[String] = []
    for i in 128:
        rows.append(("rf#." if i%2 else "#.rf").repeat(48))
    view = {"chapter":9,"rows":rows,"units":[]}
    for i in 80:
        view.units.append({"pos":Vector2i(i,10)})
    var start := Time.get_ticks_usec()
    var layout := Fx._layout(view)
    var cold := Time.get_ticks_usec()-start
    check(layout.edges.size() == 32 and layout.water.size() == 40 and layout.banners.size() == 5, "budgets")
    check(layout.water[-1].y > 3800 and Fx._cache.size() <= 4, "coverage and cache")
    for i in 40:
        await capture(float(i)/15)
    timings.sort()
    check(timings.size() >= 40 and Fx._layout(view) == layout, "draw count and reuse")
    var median := timings[floori(timings.size()*0.5)]
    check(median < 5000, "cached draw over 5 ms")
    print("192x128 cold_us=",cold," median_us=",median," p95_us=",timings[floori(timings.size()*0.95)])
    print("M15_ENVIRONMENT_", "FAIL" if failed else "PASS", " ",DisplayServer.get_name()," ",output)
    quit(1 if failed else 0)


func capture(t: float) -> Image:
    elapsed = t
    canvas.queue_redraw()
    await process_frame
    if DisplayServer.get_name() == "headless":
        await process_frame
        return null
    await RenderingServer.frame_post_draw
    if stress:
        return null
    var frame := root.get_texture().get_image()
    return frame.get_region(Rect2i(0,0,view.rows[0].length()*32,view.rows.size()*32))


func paint() -> void:
    if view.is_empty():
        return
    if not stress:
        art.draw_field(canvas,view.rows)
    var start := Time.get_ticks_usec()
    Fx.floor_fx(canvas,view,elapsed)
    if not stress:
        for unit: Dictionary in view.units:
            art.draw_unit(canvas,unit,Vector2(unit.pos*32)+Vector2(16,16),"idle",0.0)
    Fx.foreground(canvas,view,elapsed)
    if stress:
        timings.append(Time.get_ticks_usec()-start)
