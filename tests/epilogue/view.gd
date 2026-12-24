extends SceneTree

const ReviewPanel = preload("res://epilogue/panel.gd")
const Tales = preload("res://epilogue/tales.gd")
var panel := ReviewPanel.new()
var checks := 0
var failures := 0
var closes := 0
var cycles := []
var team := {}
var camp := {"clear_id":"preview","ending_pairs":[{"a":1,"b":3,"rank":"S","path":"romance"},
    {"a":2,"b":3,"rank":"A★","path":"family"},{"a":24,"b":25,"rank":"A★","path":"special"}]}


func test(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error(label)


func key(code: Key) -> void:
    var event := InputEventKey.new()
    event.keycode = code
    event.pressed = true
    root.push_input(event,true)
    event.pressed = false
    root.push_input(event,true)


func pad(button: JoyButton) -> void:
    var event := InputEventJoypadButton.new()
    event.button_index = button
    event.pressed = true
    root.push_input(event,true)
    event.pressed = false
    root.push_input(event,true)


func click(pos: Vector2, button: MouseButton=MOUSE_BUTTON_LEFT) -> void:
    var event := InputEventMouseButton.new()
    event.position = pos
    event.button_index = button
    event.pressed = true
    root.push_input(event,true)
    event.pressed = false
    root.push_input(event,true)


func snap(name: String) -> void:
    await process_frame
    if DisplayServer.get_name()!="headless":
        await RenderingServer.frame_post_draw
        var shot := root.get_texture().get_image()
        test(shot.get_size()==Vector2i(1280,720),"size")
        test(shot.save_png("../tests/epilogue/"+name+".png")==OK,"png")


func _initialize() -> void:
    run.call_deferred()


func run() -> void:
    root.add_child(panel)
    panel.closed.connect(func() -> void: closes+=1)
    panel.new_cycle.connect(func(payload: Dictionary) -> void: cycles.append(payload))
    for id in range(1,35):
        if id!=23:
            team[id] = {"id":id,"role":"圣骑士","level":30,"personal_done":true,"kills":12,"joined_chapter":1}
    for route: String in ["A","B","C","S"]:
        panel.open(team,camp,{"route":route,"roland_sacrificed":true,"injured_07":true,"lisette_fate":"exile","route_9":"A","reputation":65,"optional_done_102":true})
        test(panel.selected==0 and panel.pages[0].route==route,"route")
        await snap(route)
        for page: Dictionary in panel.pages:
            var lines := panel.body_lines(page.text)
            test(lines.size()<=8,"vertical "+page.title)
            for line: String in lines:
                test(panel.font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x<=796,"width")
    key(KEY_ENTER)
    test(panel.selected==1 and panel.pages[1].title=="军团战报","keyboard")
    await snap("summary")
    key(KEY_ENTER)
    pad(JOY_BUTTON_RIGHT_SHOULDER)
    test(panel.pages[panel.selected].group=="相守","category")
    await snap("letter")
    pad(JOY_BUTTON_DPAD_DOWN)
    test(panel.pages[panel.selected].group=="羁绊","direction")
    var motion := InputEventJoypadMotion.new()
    motion.axis = JOY_AXIS_LEFT_Y
    motion.axis_value = 0.9
    root.push_input(motion,true)
    test(panel.pages[panel.selected].group=="行迹","stick")
    motion.axis_value = 0
    root.push_input(motion,true)
    click(panel.slot(0).get_center())
    test(panel.selected==0,"mouse")
    click(Vector2(800,500),MOUSE_BUTTON_WHEEL_UP)
    test(panel.selected==panel.pages.size()-1,"wheel wrap")
    await snap("memorial")
    click(panel.button(0).get_center())
    test(panel.menu==0,"menu")
    pad(JOY_BUTTON_A)
    key(KEY_DOWN)
    key(KEY_ENTER)
    await snap("cycle")
    key(KEY_DOWN)
    pad(JOY_BUTTON_A)
    test(panel.confirm and cycles.is_empty(),"confirm only")
    pad(JOY_BUTTON_B)
    test(not panel.confirm and panel.menu==2,"cancel")
    key(KEY_ENTER)
    click(panel.option(1).get_center())
    test(not panel.visible and cycles.size()==1 and cycles[0].legacy.points==0 and cycles[0].bonuses.xp_percent==125,"emit once")
    key(KEY_ESCAPE)
    pad(JOY_BUTTON_B)
    click(panel.button(1).get_center())
    test(cycles.size()==1 and closes==0,"hidden")
    camp.legacy = cycles[0].legacy
    panel.open(team,camp,{"route":"S","roland_sacrificed":true,"injured_07":true,"lisette_fate":"exile","route_9":"A","reputation":65,"optional_done_102":true})
    test(panel.pages.size()==panel.book.entries.size()+1 and panel.legacy.points==0,"reload no duplication")
    key(KEY_TAB)
    pad(JOY_BUTTON_A)
    test(panel.choices.is_empty() and panel.note!="","insufficient")
    key(KEY_ESCAPE)
    pad(JOY_BUTTON_B)
    test(closes==1 and not panel.visible,"close")
    camp.clear_id = "next"
    panel.open({1:{}},camp,{"route":"C"})
    key(KEY_UP)
    test(panel.pages[panel.selected].group=="旧卷","archive")
    click(panel.button(1).get_center())
    test(closes==2,"mouse close")
    print("epilogue view ",checks," checks, failures ",failures)
    quit(int(failures>0))
