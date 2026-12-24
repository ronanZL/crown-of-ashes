extends "../integration/campaign.gd"

const Surface = preload("res://mobile/surface.gd")
const Display = preload("res://mobile/display.gd")
const EXT := {"external":Vector2i(1280,720),"external_safe":Rect2(24,12,1232,696)}
var d: Display


func press(p: Vector2, external: bool = false) -> void:
    for down: bool in [true,false]:
        var e := InputEventScreenTouch.new()
        e.position = p
        e.pressed = down
        if external:
            d.secondary_touch(e,d.generation)
        else:
            root.push_input(e,true)


func grid(cell: Vector2i, face: Surface = d.primary) -> void:
    var p := game.board.to_global(Vector2(cell)*32+Vector2(16,16))
    var local := p
    check(face.target(local)=="@map","地图格 "+str(cell))
    press(face.transform*local,face==d.secondary and d.layout=="external")


func hit(key: String, face: Surface = d.primary) -> void:
    if face.buttons.has(key):
        var r: Rect2 = face.buttons[key]
        var point := r.get_center()
        if key.begins_with("answer_"):
            point.x = r.end.x-12
        press(face.transform*point,face==d.secondary and d.layout=="external")
    elif face.page.has_area() and key in game.hud.active:
        var p: Vector2 = game.hud.buttons[key].get_rect().get_center()
        press(face.transform*p)
    else:
        check(false,"缺少指令 "+key)


func bounds(face: Surface) -> void:
    if face.role != "panel":
        check(face.page == Surface.FULL,"完整画布")
        return
    for key: String in game.hud.active:
        check(face.buttons.has(key),"缺失 "+key)
    for key: String in face.buttons:
        var r: Rect2 = face.buttons[key]
        check(Surface.FULL.encloses(r) and face.available.grow(0.1).encloses(face.transform*r),"越界 "+key)
        check(not r.intersects(face.map_box),"遮挡 "+key)
        for other: String in face.buttons:
            check(key==other or not r.intersects(face.buttons[other]),"重叠 "+key+other)
        for point: Vector2 in [r.position+Vector2.ONE,r.get_center(),r.end-Vector2.ONE]:
            check(face.target(point)==key,"命中 "+key)


func shot(tag: String, external: bool = false) -> void:
    if DisplayServer.get_name()=="headless":
        return
    await process_frame
    await process_frame
    await RenderingServer.frame_post_draw
    var texture := d.secondary_texture() if external else root.get_texture()
    var path := OS.get_environment("TEMP").path_join("coa_m13_touch_"+tag+".png")
    check(texture.get_image().save_png(path)==OK,"截图 "+tag)


func resize_window(pixels: Vector2i) -> void:
    # Windows 启动时的延迟尺寸通知可能覆盖第一次竖屏请求。
    var stable := 0
    for frame in 60:
        if root.size != pixels:
            root.size = pixels
            stable = 0
        await process_frame
        if root.size == pixels:
            stable += 1
            if stable >= 6:
                return
    check(false,"窗口尺寸未稳定 "+str(pixels))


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
    if game.mode!="idle":
        check(false,"序章")
        finish_suite("M13_TOUCH_OK")
        return
    game.rng.seed = 47
    var prince: Dictionary = game.army[0]
    var origin: Vector2i = prince.pos
    var enemy: Dictionary = game.army[3]
    enemy.pos = Vector2i(7,4)
    game.refresh()
    var saved := game.snapshot()
    await resize_window(Vector2i(540,960))
    check(d.layout=="single","竖屏")
    hit("handbook")
    bounds(d.primary)
    await shot("guide")
    hit("answer_guide_1")
    hit("answer_guide_1")
    hit("answer_next")
    await shot("entry")
    check("answer_close" in game.hud.active and not d.secondary.visible,"竖屏展开")
    d.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
    check("answer_guide_0" in game.hud.active,"系统返回本节")
    pad(JOY_BUTTON_B)
    hit("answer_return")
    check(game.mode=="idle" and saved==game.snapshot(),"手册退出")
    grid(origin)
    check(game.mode=="selected","触控选人")
    bounds(d.primary)
    await shot("portrait")
    grid(Vector2i(7,3))
    check(game.mode=="moved","移动")
    d.set_layout(true)
    bounds(d.primary)
    await shot("forced")
    pad(JOY_BUTTON_X)
    check(game.status_screen.visible and game.status_screen.page==0,"查看能力")
    await shot("stats")
    pad(JOY_BUTTON_B)
    check(game.mode=="moved" and prince.pos==Vector2i(7,3),"角色返回")
    d.set_layout(false)
    await resize_window(Vector2i(1280,720))
    bounds(d.primary)
    await shot("moved")
    if "handbook" in game.hud.active:
        hit("handbook")
    else:
        game.hud.choose("handbook")
    hit("answer_guide_4")
    bounds(d.primary)
    hit("answer_guide_6")
    hit("answer_close")
    check(game.mode=="moved" and prince.pos==Vector2i(7,3),"移动中翻阅手册")
    pad(JOY_BUTTON_B)
    hit("weapons")
    bounds(d.primary)
    await shot("equip")
    hit("answer_w0")
    check(prince.weapon=="青铜剑" and not prince.acted,"移动前换装")
    grid(Vector2i(7,3))
    d.configure(EXT)
    bounds(d.secondary)
    await shot("external",true)
    hit("strike",d.secondary)
    bounds(d.secondary)
    await shot("strike",true)
    hit("answer_w0",d.secondary)
    check(game.pending_weapon==0 and prince.weapon=="青铜剑","攻击选武器")
    grid(enemy.pos)
    check(game.mode=="preview" and game.hud.view.selected.weapon=="晨誓","攻击预测")
    if game.mode!="preview":
        finish_suite("M13_TOUCH_OK")
        return
    var damage: int = game.preview.attacker.damage
    hit("weapon_next",d.secondary)
    check(game.pending_weapon==-1 and game.preview.attacker.damage!=damage,"触控比较")
    pad(JOY_BUTTON_DPAD_LEFT)
    check(game.pending_weapon==0,"手柄接管")
    await shot("compare",true)
    d.set_layout(false,true)
    bounds(d.primary)
    hit("weapon_prev")
    check(not d.nav.active and game.pending_weapon==-1,"恢复触控")
    d.configure()
    d.set_layout(false,false,true)
    check(d.layout=="fold","上下分区")
    bounds(d.secondary)
    await shot("fold")
    hit("weapon_next",d.secondary)
    pad(JOY_BUTTON_B)
    check(game.aiming,"预测退回目标")
    pad(JOY_BUTTON_B)
    check(game.mode=="choice","退回武器列表")
    pad(JOY_BUTTON_B)
    check(game.mode=="moved" and prince.weapon=="青铜剑" and game.pending_weapon==-1,"预测取消")
    bounds(d.secondary)
    pad(JOY_BUTTON_X)
    hit("@right",d.secondary)
    check(game.status_screen.page==1,"下屏翻页")
    d.set_layout(true)
    check(game.mode=="status" and not d.secondary.visible,"模态单屏")
    d.set_layout(false,false,true)
    hit("@back",d.secondary)
    pad(JOY_BUTTON_B)
    check(prince.pos==origin and not prince.acted,"撤销移动")
    finish_suite("M13_TOUCH_OK")
