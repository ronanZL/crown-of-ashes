extends "../integration/campaign.gd"

const Display = preload("res://mobile/display.gd")
const EXT := {"external":Vector2i(1280,720)}
var display: Display


func lower(key: String) -> void:
    var face := display.secondary
    check(face.buttons.has(key),"下屏按钮 "+key)
    if failed:
        return
    var token := display.generation
    var point: Vector2 = face.transform*face.buttons[key].get_center()
    for down: bool in [true,false]:
        var event := InputEventScreenTouch.new()
        event.position = point
        event.pressed = down
        display.secondary_touch(event,token)


func capture(label: String) -> void:
    if DisplayServer.get_name() == "headless":
        return
    await process_frame
    await process_frame
    await RenderingServer.frame_post_draw
    var path := OS.get_environment("TEMP").path_join("coa_screen_"+label+".png")
    check(display.secondary_texture().get_image().save_png(path)==OK,label)


func run() -> void:
    boot()
    await process_frame
    display = main.display
    if not display:
        display = Display.new()
        main.add_child(display)
        display.attach(game)
    display.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
    display.configure(EXT)
    check(display.layout=="single" and display.secondary_texture()==null,"默认单屏")
    display.preferences(false,false,true,true,2)
    check(display.layout=="fold","独立模拟")
    display.configure()
    display.preferences(true,false,true,false,1)
    check(display.layout=="single","无硬件")
    display.configure(EXT)
    display.preferences(true,false,false,false,0)
    lower("campaign")
    check(game.mode=="menu" and display.primary.role=="all","下屏禁触")
    display.preferences(true,false,true,false,1)
    await capture("menu")
    lower("campaign")
    check(game.mode=="dialogue","进入对白")
    await capture("dialogue")
    lower("skip_lines")
    check(game.mode=="idle","跳过对白")
    game.campaign.chapter = 4
    game.campaign.initial = game.snapshot()
    game.campaign.settle(game.army)
    game.enter_camp()
    display.configure(EXT)
    await capture("camp")
    lower("@row0")
    check(game.hub.page=="world","行路图")
    await capture("world")
    lower("@down")
    var index: int = game.hub.selected
    display.configure()
    check(index==1 and game.hub.selected==index and game.hub.page=="world","断开保留据点位置")
    finish_suite("M14_SCREEN_OK")
