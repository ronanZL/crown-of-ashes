extends SceneTree

const Celebration = preload("res://celebration/panel.gd")
const Growth = preload("res://progression/growth.gd")
const Roster = Growth.Roster
var panel := Celebration.new()
var failures: int = 0
var checks: int = 0
var shots: bool = "--shots" in OS.get_cmdline_user_args()


func _init() -> void:
    _run.call_deferred()


func _check(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        push_error(label)
        failures += 1


func _capture(label: String) -> void:
    if shots:
        await RenderingServer.frame_post_draw
        var image: Image = root.get_texture().get_image()
        _check(image.get_pixel(150, 120) != image.get_pixel(0, 0), label + " 非空")
        _check(image.save_png("user://%s.png" % label) == OK, label)
    panel.skip()
    await panel.hidden


func _run() -> void:
    root.add_child(panel)
    _check(not panel.visible and not panel.is_processing_input(), "默认隐藏")
    var lines: Dictionary = {}
    for id: int in Roster.Data.MEMBERS:
        var line: String = Celebration.LINES[id]
        _check(not line.is_empty() and not lines.has(line), str(id))
        lines[line] = true

    var unit: Dictionary = Roster.make(1, Vector2i.ZERO)
    unit.xp = 93
    var grown: Dictionary = unit.duplicate(true)
    var result: Dictionary = Growth.objective(grown, 134, 1, 42, 100)
    var saved: Array = [unit.duplicate(true), grown.duplicate(true)]
    panel.play(unit, grown, "xp", false, false)
    _check(panel._xp_total() == 93 and panel._gain == result.gain, "初值")
    panel._elapsed = panel._fill_time * 0.5
    _check(panel._xp_total() == 160, "回绕")
    panel._elapsed = panel._finish
    panel.queue_redraw()
    _check(panel._xp_total() == 227 and panel._changed.size() == result.changes.size(), "连续升级")
    await _capture("growth")
    _check([unit, grown] == saved, "成长只读")

    var final: Dictionary = unit.duplicate(true)
    Growth.objective(final, 4000, 1, 42, 100)
    panel.play(unit, final, "xp", false, true)
    _check(final.level == Growth.MAX_LEVEL and panel._changed.size() >= 5, "满级与多项成长")
    await _capture("special")

    var doll: Dictionary = Roster.make(29, Vector2i.ZERO)
    var empty: Dictionary = doll.duplicate(true)
    Growth.objective(empty, 100, 1, 1, 100)
    panel.play(doll, empty, "xp", false, true)
    _check(empty.level == doll.level + 1 and panel._changed.is_empty() and panel._elapsed == panel._finish, "空升及减动")
    await _capture("empty")

    var warrior: Dictionary = Roster.make(4, Vector2i.ZERO)
    warrior.level = 10
    var brave: Dictionary = warrior.duplicate(true)
    var camp := {"certificates": {"晋升之证": 1}}
    _check(Growth.Careers.change(brave, camp, 8, "勇士").ok, "真实晋升")
    saved = [warrior.duplicate(true), brave.duplicate(true)]
    panel.play(warrior, brave, "career", false, true)
    _check(panel._new_weapons == "弓 E", "新资格")
    await _capture("career")
    _check([warrior, brave] == saved, "转职只读")

    var trained: Dictionary = unit.duplicate(true)
    trained.learned_name = "破阵斩"
    panel.play(unit, trained, "skill", false, true)
    await _capture("skill")
    var key := InputEventKey.new()
    key.keycode = KEY_ENTER
    var mouse := InputEventMouseButton.new()
    mouse.button_index = MOUSE_BUTTON_LEFT
    var joy := InputEventJoypadButton.new()
    joy.button_index = JOY_BUTTON_A
    var touch := InputEventScreenTouch.new()
    for event: InputEvent in [key, mouse, joy, touch]:
        panel.play(unit, trained, "skill", false, false)
        event.set("pressed", true)
        root.push_input(event)
        _check(panel._skipped and root.is_input_handled(), event.get_class())
        event.set("pressed", false)
        root.push_input(event)
        await panel.hidden
    var minor: Dictionary = unit.duplicate(true)
    minor.xp += 5
    await panel.play(unit, minor, "xp", true, false)
    _check(not panel.visible and not panel.is_processing_input(), "自然结束")
    if shots:
        print(OS.get_user_data_dir())
    print("M15_GROWTH ", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
    quit(int(failures > 0))
