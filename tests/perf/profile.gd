extends SceneTree

const Scene = preload("res://scenes/start.tscn")
const Match = preload("res://campaign/match.gd")
const AI = preload("res://ai/tactics.gd")
var game: Match


func _initialize() -> void:
    var args := OS.get_cmdline_user_args()
    if args.size() != 2 or not args[0].begins_with("coa-perf-") or OS.get_user_data_dir().get_file() != args[0]:
        push_error("Use tests/perf/run.ps1 with an isolated project")
        quit(1)
        return
    var pid := FileAccess.open("res://perf.pid", FileAccess.WRITE)
    pid.store_line(str(OS.get_process_id()))
    pid.close()
    run.call_deferred()


func report(label: String, samples: Array[int]) -> void:
    samples.sort()
    var n := samples.size()
    var limits := {"frame": 16700, "select": 50000, "forecast": 100000, "ai": 250000}
    if label in limits and DisplayServer.get_name() != "headless":
        var measured: int = samples[ceili(n * 0.95)-1] if label == "frame" else samples.back()
        print("PERF Q299 ", label, " ", "PASS" if measured <= limits[label] else "MISS")
    print("PERF ", label, " n=", n, " p50/p95/max_ms=", samples[ceili(n * 0.5)-1] / 1000.0,
        "/", samples[ceili(n * 0.95)-1] / 1000.0, "/", samples.back() / 1000.0)


func round_trip() -> bool:
    game.action("campaign")
    game.action("skip_lines")
    if game.mode != "idle" or game.campaign.chapter != 0:
        return false
    var expected := game.snapshot().duplicate(true)
    var writes: Array[int] = []
    var reads: Array[int] = []
    for i in 30:
        game.action("save")
        if game.mode != "slots":
            return false
        var before := Time.get_ticks_usec()
        game.action("manual_01")
        writes.append(Time.get_ticks_usec() - before)
        if game.mode != "idle" or not game.campaign.book.last_error.is_empty():
            return false
        game.action("menu")
        game.action("load")
        if game.mode != "slots" or not game.army.is_empty():
            return false
        before = Time.get_ticks_usec()
        game.action("manual_01")
        reads.append(Time.get_ticks_usec() - before)
        if game.mode != "idle" or game.snapshot() != expected:
            return false
    report("save", writes)
    report("load", reads)
    game.action("menu")
    return game.mode == "menu"


# 独立压力夹具，使用试炼兵种和正式棋盘，不写入战役。
func stress() -> bool:
    game.action("start")
    var templates := Match.Trial.roster()
    var rows: Array[String] = []
    var army: Array = []
    for y in 30:
        rows.append(".".repeat(36))
    for i in 75:
        var ally := i < 20
        var unit: Dictionary = templates[i % 3 if ally else 3 + (i - 20) % 6].duplicate(true)
        unit.id = i + 1 if ally else 101 + i - 20
        @warning_ignore("integer_division")
        unit.pos = Vector2i(16 - i / 5 * 3, 5 + i % 5 * 4) if ally else Vector2i(17 + (i - 20) / 11 * 3, 5 + (i - 20) % 11 * 2)
        army.append(unit)
    game.rows = rows
    game.army = army
    game.position_board()
    game.ready_for_input("")
    var selects: Array[int] = []
    var forecasts: Array[int] = []
    var decisions: Array[int] = []
    for i in 55:
        var before := Time.get_ticks_usec()
        game.press(army[i % 20].pos)
        selects.append(Time.get_ticks_usec() - before)
        if game.mode != "selected" or game.moves.size() < 2:
            return false
        game.action("cancel")
        game.press(army[0].pos)
        before = Time.get_ticks_usec()
        game.press(army[20].pos)
        forecasts.append(Time.get_ticks_usec() - before)
        if game.mode != "preview" or game.preview.is_empty():
            return false
        game.action("cancel")
        game.action("cancel")
        before = Time.get_ticks_usec()
        var plan := AI.choose(army[20+i], army, rows, game.board_script, game.combat)
        decisions.append(Time.get_ticks_usec() - before)
        if plan.dest not in game.board_script.reachable(army[20+i], army, rows):
            return false
    report("select", selects)
    report("forecast", forecasts)
    report("ai", decisions)
    game.press(army[0].pos)
    return game.mode == "selected" and game.board.visible


func run() -> void:
    var main := Scene.instantiate()
    root.add_child(main)
    game = main.session
    var display := DisplayServer.get_name().to_lower()
    if display == "headless":
        await process_frame
    else:
        await RenderingServer.frame_post_draw
        if root.size != Vector2i(1920,1080):
            push_error("Unexpected window size " + str(root.size))
            quit(1)
            return
    var elapsed := Time.get_unix_time_from_system() * 1000.0 - OS.get_cmdline_user_args()[1].to_int()
    print("PERF ", display, " size=", root.size, " startup_ms=", elapsed, " menu_static_bytes=", OS.get_static_memory_usage())
    if game.mode != "menu" or not round_trip() or not stress():
        push_error("Benchmark failed in " + game.mode + " " + game.message)
        quit(1)
        return
    var frames: Array[int] = []
    var drawn := Engine.get_frames_drawn()
    var last := Time.get_ticks_usec()
    for i in 660:
        game.hover(Vector2i(15, 5 + i % 3))
        await process_frame
        var now := Time.get_ticks_usec()
        if i >= 60:
            frames.append(now - last)
        last = now
    print("PERF frames_drawn=", Engine.get_frames_drawn() - drawn)
    if display != "headless" and Engine.get_frames_drawn() - drawn < 600:
        push_error("Insufficient rendered frames")
        quit(1)
        return
    report("frame", frames)
    print("PERF static_bytes=", OS.get_static_memory_usage(), " peak_static_bytes=", OS.get_static_memory_peak_usage())
    print("PERF_OK ", display)
    quit(0)
