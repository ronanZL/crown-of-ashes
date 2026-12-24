extends SceneTree

const Screen = preload("res://personal/panel.gd")
const R = preload("res://progression/roster.gd")
const Q = preload("res://personal/quests.gd")
const FULL := {"orders": true, "survivors": true, "intervention": true, "elm": true,
    "capital": true, "aid": true, "prisoners": true, "spared": true, "council_route": "S"}
var panel := Screen.new()
var checks := 0
var failures := 0
var closed := 0


func _initialize() -> void:
    _run.call_deferred()


func check(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error(label)


func _close() -> void:
    closed += 1
    panel.hide()


func _capture(name: String) -> void:
    await process_frame
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
        var image := root.get_texture().get_image()
        check(image.get_size() == Vector2i(1280,720), "窗口尺寸")
        var folder := OS.get_environment("PERSONAL_SHOTS")
        if not folder.is_empty():
            check(image.save_png(folder.path_join(name + ".png")) == OK, "截图 " + name)


func _key(code: Key) -> void:
    for pressed in [true, false]:
        var e := InputEventKey.new()
        e.keycode = code
        e.pressed = pressed
        root.push_input(e, true)


func _pad(code: JoyButton) -> void:
    for pressed in [true, false]:
        var e := InputEventJoypadButton.new()
        e.button_index = code
        e.pressed = pressed
        root.push_input(e, true)


func _stick(value: float) -> void:
    var e := InputEventJoypadMotion.new()
    e.axis = JOY_AXIS_LEFT_X
    e.axis_value = value
    root.push_input(e, true)


func _click(id: String) -> void:
    for b: Dictionary in panel.buttons:
        if b.id == id:
            var point: Vector2 = b.rect.get_center()
            for down in [true, false]:
                var e := InputEventMouseButton.new()
                e.button_index = MOUSE_BUTTON_LEFT
                e.position = point
                e.pressed = down
                root.push_input(e, true)
            return
    check(false, "缺少按钮 " + id)


func _run() -> void:
    root.add_child(panel)
    panel.closed.connect(_close)
    await process_frame
    var camp := {}
    var u := R.make(3, Vector2i.ZERO)
    u.level = 16
    panel.open(u, camp, 6, {})
    await _capture("quest")
    check(camp.is_empty(), "仅查阅不写入")
    _key(KEY_ENTER)
    check(camp.personal.records["03"].started, "键盘调查")
    _pad(JOY_BUTTON_A)
    await _capture("dialogue")
    _stick(0.8)
    _stick(0.9)
    _stick(0.0)
    check(panel.buttons[panel.selected].id == "finish1", "摇杆单步")
    _pad(JOY_BUTTON_A)
    await _capture("confirm")
    check(panel.buttons.size()==1 and panel.buttons[0].id=="confirm" and not Q.completed(camp,3), "互斥选择等待二次确认")
    _pad(JOY_BUTTON_B)
    check(not Q.completed(camp, 3), "手柄取消")
    _click("finish0")
    _click("confirm")
    check(Q.completed(camp, 3) and u.personal.awakened and u.personal.choice == Q.Stories.ROWS[3].choices[0], "鼠标确认")
    await _capture("awake")
    var saved := u.duplicate(true)
    _click("read")
    _key(KEY_ENTER)
    _key(KEY_ENTER)
    check(u == saved, "对话回看不重发")
    _pad(JOY_BUTTON_B)
    _key(KEY_ENTER)
    _pad(JOY_BUTTON_A)
    _click("back")
    check(not panel.visible and u == saved and closed == 1, "隐藏不处理输入")
    var blocked := R.make(25, Vector2i.ZERO)
    panel.open(blocked, camp, 13, {"visitor_25": true})
    _click("start")
    check(not blocked.has("personal"), "访客锁定")
    await _capture("locked")
    _click("conditions")
    await _capture("conditions")
    _pad(JOY_BUTTON_B)
    _key(KEY_ESCAPE)
    var fighter := R.make(14, Vector2i.ZERO)
    fighter.level = 35
    panel.open(fighter, camp, 10, {})
    _pad(JOY_BUTTON_A)
    _pad(JOY_BUTTON_A)
    _pad(JOY_BUTTON_A)
    _pad(JOY_BUTTON_DPAD_RIGHT)
    _pad(JOY_BUTTON_A)
    _click("claim")
    _click("equip")
    check(fighter.weapon == "无相" and fighter.bound == 14, "领取装备")
    _click("remove")
    check(fighter.weapon == "钢拳套", "卸下")
    for id in range(1, 35):
        var hero := R.make(id, Vector2i.ZERO)
        panel.open(hero, {}, 16, FULL)
        for button: Dictionary in panel.buttons:
            check(Rect2(0, 0, 1280, 720).encloses(button.rect), "按钮不越界")
        _click("start")
        _click("next")
        _click("finish1")
        _click("confirm")
        check(hero.personal.done and hero.personal.choice == Q.Stories.ROWS[id].choices[1], "逐人结案 %d" % id)
        if id in [1, 2, 7, 19, 34]:
            await _capture("hero%d" % id)
    _gear()
    print("personal_panel %s: %d checks, %d failures" % [DisplayServer.get_name(), checks, failures])
    quit(int(failures > 0))


# 与 Gear.current / wield 相同的平铺记录，不引用其他工作树。
const FLAT := ["weapon", "kind", "mt", "hit", "wt", "crit", "min_range", "max_range", "magic",
    "durability", "max_durability", "forge", "price", "item_key", "rune", "light_delta", "bound", "required"]


func _fixture(id: int) -> Dictionary:
    var u := R.make(id, Vector2i.ZERO)
    u.merge({"bag": [], "armor": "shield", "gear_bonus": {"wt": 3, "def": 2},
        "forge": 2, "rune": "light", "price": 650, "item_key": "steel", "bound": 0,
        "light_delta": 1, "required": 30})
    u.wt += 3
    u.def += 2
    return u


func _gear() -> void:
    var hero := _fixture(14)
    var original := hero.duplicate(true)
    var camp := {"spares": []}
    panel.open(hero, camp, 16, FULL)
    for key in ["start", "next", "finish0", "confirm", "claim", "equip"]:
        _click(key)
    check(hero.has_all(FLAT) and hero.wt == 6 and hero.armor == "shield" and hero.def == original.def,
        "专武不重复防具重量")
    check(hero.bound == 14 and hero.item_key == "" and hero.rune == "" and hero.forge == 0, "专武绑定")
    hero.durability = 7
    _click("remove")
    for key: String in FLAT:
        check(hero[key] == original[key], "还原 " + key)
    check(hero.personal.stored.wt == 3 and hero.personal.stored.durability == 7, "保管原重与耐久")
    var personal: Dictionary = hero.personal.stored
    hero.personal.erase("stored")
    hero.bag = [{"supply": "potion"}, personal]
    panel.open(hero, camp, 16, FULL)
    _click("equip")
    check(hero.weapon == "无相" and hero.durability == 7 and hero.bag.size() == 2
        and hero.bag[1].weapon == original.weapon and hero.bag[1].wt == original.wt - 3, "背包原位替换")
    _click("remove")
    check(hero.weapon == original.weapon and hero.bag[1].weapon == "无相"
        and Q.Gear.locate(hero, camp).size() == 1, "行囊无复制")
    camp.spares.append(hero.bag.pop_back())
    panel.open(hero, camp, 16, FULL)
    _click("equip")
    check(hero.weapon == "无相" and camp.spares[0].weapon == original.weapon and hero.wt == 6, "仓库原位替换")
    var sword := _fixture(1)
    var spare := {"weapon": "木剑", "kind": "sword", "mt": 2, "hit": 100, "wt": 2, "crit": 0,
        "min_range": 1, "max_range": 1, "durability": 15, "max_durability": 30}
    spare.merge(Q.Gear.EXTRA)
    sword.bag = [{"supply": "key"}, spare]
    panel.open(sword, camp, 5, {})
    _click("remove")
    check(sword.weapon == "木剑" and sword.wt == 5 and sword.bag[1].weapon == "晨誓", "换下初始武器")
    _click("equip")
    check(sword.weapon == "晨誓" and sword.wt == 7 and sword.bag[1].weapon == "木剑", "重新装备初始武器")
    var mixed := _fixture(18)
    mixed.allowed_kinds = ["magic", "staff"]
    panel.open(mixed, camp, 16, FULL)
    for key in ["start", "next", "finish1", "confirm", "claim", "equip"]:
        _click(key)
    check(mixed.weapon == "银铃祈杖" and mixed.kind == "staff" and mixed.has_all(FLAT), "平铺杖")
    _click("remove")
    check(mixed.kind == "magic" and mixed.staff.weapon == "治疗杖", "还原法器")
    var other := _fixture(16)
    other.bag = [Q.Gear.item(16, 0)]
    var dup := {"spares": [Q.Gear.item(16, 0)]}
    var snapshot := other.duplicate(true)
    check(not Q.execute(other, dup, 16, FULL, "claim").ok
        and not Q.execute(other, dup, 16, FULL, "equip").ok and other == snapshot, "冲突拒绝写入")
    other.bag.clear()
    dup.spares[0].bound = 1
    check(not Q.execute(other, dup, 16, FULL, "equip").ok, "禁止拿取异主武器")

    var next := R.make(1, Vector2i.ONE)
    next.gear_bonus = {"wt": 1}
    next.armor = "leather"
    Q.restore_slot(sword, next)
    check(next.wt == 5 and next.armor == "leather", "切关采用新防具重量")
    var letter := R.make(3, Vector2i.ZERO)
    var archive := {}
    panel.open(letter, archive, 13, {"dead_02": true})
    for key in ["start", "next", "finish0", "confirm"]:
        _click(key)
    check(Q.panel(letter, archive, 14, {}).letter and letter.personal.choice.contains("遗信"), "遗信纪事版本")
    var visitor := R.make(25, Vector2i.ZERO)
    var facts := FULL.duplicate(true)
    facts.merge({"coexist": true, "visitor_25": true, "published": true, "public_trial": true})
    panel.open(visitor, archive, 14, facts)
    _click("conditions")
    _click("dismiss")
    _click("start")
    check(not visitor.has("personal"), "和解前置任务锁")
