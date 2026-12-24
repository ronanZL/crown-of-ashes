extends "../m13_touch/check.gd"


func run() -> void:
    if "--mobile" not in OS.get_cmdline_user_args():
        push_error("请附加 -- --mobile")
        quit(1)
        return
    boot()
    await process_frame
    d = main.display
    await resize_window(Vector2i(1280,720))
    d.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
    hit("campaign")
    hit("skip_lines")
    game.enter_camp()
    await process_frame
    var hub := game.hub
    press(d.primary.transform*hub.SWITCH.get_center())
    check(hub.page=="grounds","触摸进入场景")
    if not failed:
        press(d.primary.transform*hub.location(6).get_center())
        check(hub.page=="walk","触摸营火")
        press(d.primary.transform*hub._touch_slot(2).get_center())
        check(hub.page=="grounds","触摸返回")
        press(d.primary.transform*hub.SWITCH.get_center())
        check(hub.page=="home","触摸传统列表")
    finish_suite("M16_TOUCH_OK")
