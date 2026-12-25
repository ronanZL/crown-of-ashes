extends SceneTree

const Celebration = preload("res://celebration/panel.gd")
const Roster = Celebration.Growth.Roster
var panel := Celebration.new()
var steps: Array[int] = []
var failures := 0
var checks := 0


func _init() -> void:
    _run.call_deferred()


func _check(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error(label)


func _shot(label: String) -> void:
    if "--shots" in OS.get_cmdline_user_args():
        await RenderingServer.frame_post_draw
        var image := root.get_texture().get_image()
        _check(image.save_png("user://" + label + ".png") == OK, label)


func _run() -> void:
    root.add_child(panel)
    panel.chime.connect(func(step: int) -> void: steps.append(step))
    _check(not panel.manual, "旧接口默认自动")
    panel.manual = true
    var unit := Roster.make(3, Vector2i.ZERO)
    unit.xp = 54
    var grown := unit.duplicate(true)
    grown.xp = 9
    grown.level += 1
    for i: int in [0, 1, 3, 4, 7]:
        grown[Celebration.Growth.STATS[i]] += 1
    var key := InputEventKey.new()
    key.keycode = KEY_ENTER
    key.pressed = true
    panel.play(unit, grown, "xp", false, false)
    root.push_input(key)
    _check(root.is_input_handled() and not panel._skipped, "开场按键拦截")
    panel._elapsed = panel._fill_time * 0.5
    panel.queue_redraw()
    await _shot("ribbon")
    while panel._elapsed < panel._finish:
        await process_frame
    root.push_input(key)
    _check(not panel._skipped, "末项保护")
    for i: int in 140:
        await process_frame
    _check(steps == [0, 1, 2, 3, 4], "逐项一次")
    _check(panel.visible and panel._waiting and panel._mood() == "smile", "持续等待")
    await _shot("confirm")
    key.echo = true
    root.push_input(key)
    var wheel := InputEventMouseButton.new()
    wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
    wheel.pressed = true
    root.push_input(wheel)
    _check(not panel._skipped, "长按及滚轮不确认")
    key.echo = false
    root.push_input(key)
    _check(panel._skipped, "确认键关闭")
    panel.skip()
    await panel.hidden

    steps.clear()
    await panel.play(unit, grown, "xp", false, true)
    _check(steps.is_empty() and not panel.visible, "减动无连响")
    await panel.play(unit, grown, "xp", true, false)
    _check(not panel.visible, "快速自动")
    var minor := unit.duplicate(true)
    minor.xp += 12
    await panel.play(unit, minor, "xp", false, false)
    _check(not panel.visible, "单纯经验自动")

    for id: int in Roster.Data.MEMBERS:
        var before := Roster.make(id, Vector2i.ZERO)
        var after := before.duplicate(true)
        after.level += 1
        var remarks := {}
        for count: int in [0, 1, 3, 5]:
            for i: int in count:
                after[Celebration.Growth.STATS[i]] = before[Celebration.Growth.STATS[i]] + 1
            panel.play(before, after, "xp", false, false)
            panel._elapsed = panel._finish + Celebration.GUARD
            remarks[panel._remark()] = true
            _check(Celebration.Faces.display(id, panel._mood()) != null, str(id))
            var tap := InputEventScreenTouch.new()
            tap.pressed = true
            root.push_input(tap)
            _check(panel._skipped, "触控确认")
            panel.skip()
            await panel.hidden
        _check(remarks.size() == 4, "感言随成长变化")
    print("M18B_GROWTH ", "PASS" if failures == 0 else "FAIL", " checks=", checks)
    quit(int(failures > 0))
