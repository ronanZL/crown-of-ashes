extends SceneTree

const Roster = preload("res://progression/roster.gd")


class Probe extends "res://remap/bindings.gd":
    var shown := {}

    func hint(action: String, controller: bool) -> String:
        var result := super.hint(action, controller)
        shown[action] = result
        return result


class Host extends Node:
    var hud := {"controls":"pad", "bindings":Probe.new()}

    func ready_for_input() -> bool:
        return true


var host := Host.new()
var failures := 0


func check(ok: bool, reason: String) -> void:
    if not ok:
        failures += 1
        push_error(reason)


func verify(panel: Control, tag: String, actions: Array) -> void:
    var probe: Probe = host.hud.bindings
    probe.shown.clear()
    panel.queue_redraw()
    await process_frame
    await process_frame
    for action: String in actions:
        check(probe.shown.get(action,"") != "", tag+" missing "+action)
    if host.hud.controls == "touch":
        check(probe.shown.is_empty(), "触控隐藏键帽")
    elif "accept" not in actions:
        check(not probe.shown.has("accept"), tag+" 不可用操作")
    elif host.hud.controls == "pad":
        check(probe.shown.get("accept") == probe.label(true,4), tag+" 未更新手柄")
    else:
        check(probe.shown.get("accept") == "F", tag+" 未更新键盘")
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
        var path := OS.get_environment("TEMP").path_join("m14-footer-"+tag+".png")
        check(root.get_texture().get_image().save_png(path) == OK, path)


func _initialize() -> void:
    run.call_deferred()


func run() -> void:
    root.add_child(host)
    var probe: Probe = host.hud.bindings
    probe.pad[4] = JOY_BUTTON_B
    probe.pad[5] = JOY_BUTTON_A
    probe.keys[4] = KEY_F
    var team := {1:Roster.make(1,Vector2i.ZERO), 3:Roster.make(3,Vector2i.ONE)}
    var camp := {}
    var hub := preload("res://camp/hub.gd").new()
    host.add_child(hub)
    hub.open(4,team,camp,{},Roster.make)
    await verify(hub,"hub",["up","down","accept","back"])
    host.hud.controls = "touch"
    await verify(hub,"touch",[])
    var click := InputEventMouseButton.new()
    click.button_index = MOUSE_BUTTON_LEFT
    click.pressed = true
    click.position = hub._touch_slot(1).get_center()
    var previous := hub.selected
    root.push_input(click,true)
    check(hub.selected == (previous+1)%hub.rows.size(),"触控下一项")
    click.position = hub._touch_slot(2).get_center()
    root.push_input(click,true)
    check(hub.page == "menu","触控返回")
    host.hud.controls = "keys"
    hub.collection.open(hub.ledger,1,false)
    await verify(hub.collection,"collection",["panel","prev","next","back","accept"])
    host.hud.controls = "pad"
    await verify(hub.collection,"collection-pad",["threat","prev","next","back","accept"])
    hub.collection._operate("accept")
    await verify(hub.collection,"purchase",["accept","back"])
    check(probe.shown.size() == 2, "确认购买时隐藏切页操作")
    hub.hide()
    host.hud.controls = "keys"
    var careers := preload("res://camp/career_panel.gd").new()
    host.add_child(careers)
    careers.open(team[3],camp,5)
    await verify(careers,"career",["up","down","back"])
    careers.hide()
    var personal := preload("res://personal/panel.gd").new()
    host.add_child(personal)
    personal.open(team[3],camp,6,{})
    await verify(personal,"personal",["back","accept"])
    personal.hide()
    var support := preload("res://skills/support_panel.gd").new()
    host.add_child(support)
    support.open(team[1],team,camp,4)
    await verify(support,"support",["left","right","prev","panel","accept","back"])
    host.hud.controls = "pad"
    await verify(support,"support-pad",["prev","next","accept","back"])
    support.modal = "花费 1 行动点一起散步？"
    support.pending = "walk"
    await verify(support,"support-modal",["accept","back"])
    check(probe.shown.size() == 2, "支援确认时隐藏换页操作")
    support.hide()
    var ending := preload("res://epilogue/panel.gd").new()
    host.add_child(ending)
    ending.open(team,{"clear_id":"footer"},{"route":"C"})
    await verify(ending,"ending",["threat","prev","next","accept","back"])
    host.hud.controls = "keys"
    await verify(ending,"ending-keys",["panel","left","right","accept","back"])
    ending.operate("cycle")
    await verify(ending,"cycle",["up","down","accept","back"])
    print("M14 footer failures=",failures)
    quit(int(failures > 0))
