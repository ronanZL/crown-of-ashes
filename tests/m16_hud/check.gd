extends "../integration/campaign.gd"

const Card = preload("res://intel/forecast.gd")
const Probe = preload("../m15_forecast/check.gd").Probe


class BarProbe extends Probe:
    var width := 0.0

    func draw_rect(rect: Rect2, ink: Color) -> void:
        super.draw_rect(rect,ink)
        if ink==Card.Cards.RED and rect.size.y==6:
            width = rect.size.x


func shot(tag: String) -> void:
    if DisplayServer.get_name()!="headless":
        await RenderingServer.frame_post_draw
        var path := OS.get_environment("TEMP").path_join("m16-"+tag+".png")
        check(root.get_texture().get_image().save_png(path)==OK,path)


func layout(h: Variant) -> void:
    var v: Dictionary = h.view.duplicate(true)
    v.board_pos = Vector2.ZERO
    v.tile_size = 48.0
    v.units = [v.selected]
    v.moves = []
    v.attacks = [Vector2i(14,7)]
    v.markers = {Vector2i(10,7):"民居"}
    v.target = {"pos":Vector2i(14,7)}
    v.selected.pos = Vector2i(12,7)
    h.controls = "keys"
    h.refresh(v)
    var field = h.floating
    var small: Vector2 = h.buttons.wait.size
    var previous: Rect2 = field.menu
    for p: Vector2i in [v.target.pos,Vector2i(10,7),v.selected.pos]:
        check(not previous.grow(24).has_point(field.point(v,p)),"遮挡目标或地标")
    h.controls = "touch"
    h.refresh(v)
    check(h.buttons.wait.size.x>small.x and h.buttons.wait.size.y>small.y,"触控放大")
    for cell: Vector2i in [Vector2i(0,0),Vector2i(25,0),Vector2i(25,14),Vector2i(0,14)]:
        v.selected.pos = cell
        h.refresh(v)
        check(Rect2(0,0,1280,720).encloses(field.menu.grow(16)),"屏幕边界")
        check(field.menu!=previous and not field.menu.grow(24).has_point(field.point(v,cell)),"跟随角色")
        previous = field.menu
        check(field.menu.end.x+field.WEAPON_GAP+field.WEAPON_WIDTH<1280,"右侧预留武器列表空间")
        for key: String in h.active:
            check(previous.encloses(h.buttons[key].get_rect()),"命中区 "+key)


func forecast(h: Variant) -> void:
    var probe := BarProbe.new()
    probe.regular = h.regular
    probe.bold = h.bold
    var v: Dictionary = h.view.duplicate(true)
    var p: Dictionary = v.preview.attacker
    p.count = 2
    p.damage = 6
    p.follow_damage = 6
    v.previous_preview.attacker.count = 1
    v.previous_preview.attacker.damage = 5
    v.forecast_detail = false
    v.reduced = false
    v.loss_progress = 0.0
    probe.inspect(v,["6 × 2","+7","损血"])
    var full := probe.width
    v.loss_progress = 0.5
    probe.inspect(v,["6 × 2","+7"])
    var middle := probe.width
    v.reduced = true
    probe.inspect(v,["6 × 2","+7"])
    check(full>middle and middle>probe.width,"损血从当前生命开始，减少动态时直达预测值")
    check(probe.labels["+7"]==Card.GOOD,"双击总伤差量")
    p.follow_damage = 9
    v.preview.defender.count = 0
    v.preview.defender.remaining_hp = 0
    v.forecast_detail = true
    probe.inspect(v,["6 + 9","+10","无法反击","预计击杀","预测"])
    check(probe.failures==0,"预测文字、边界及只读")


func run() -> void:
    boot()
    await process_frame
    game.sound.active = false
    button("campaign")
    button("skip_lines")
    var h = game.hud
    var prince: Dictionary = game.army[0]
    var enemy: Dictionary = game.army[3]
    enemy.pos = Vector2i(7,4)
    game.ready_for_input("")
    tap(prince.pos)
    await shot("selected")
    layout(h)
    game.refresh()
    tap(Vector2i(7,3))
    h.controls = "touch"
    game.refresh()
    h.focus_action("strike")
    await shot("touch")
    tap(enemy.pos)
    check(game.mode=="preview","点击目标")
    if game.mode!="preview":
        quit(1)
        return
    h.controls = "keys"
    var area: Rect2 = h.floating.cards.forecast
    var attack: Rect2 = h.buttons.attack.get_rect()
    check(area.encloses(attack) and attack.position.x>area.get_center().x,"确认靠右")
    check("inspect" not in h.active and "cancel" not in h.active,"预测无冗余按钮")
    check(h.buttons.weapon_prev.get_rect().end.y<area.position.y+60 and h.buttons.weapon_next.text.contains("青铜剑"),"预测顶栏换装")
    h.floating.since = 1
    button("weapon_next")
    check(h.floating.since==0 and not game.previous_preview.is_empty(),"换装刷新")
    forecast(h)
    h.controls = "keys"
    h.floating.since = 1
    await shot("summary")
    var elapsed: float = h.floating.since
    var detail: Dictionary = h.view.duplicate()
    detail.forecast_detail = true
    h.refresh(detail)
    check(h.floating.since==elapsed and h.buttons.attack.get_rect()==attack,"展开不重播或移位")
    await shot("detail")
    pad(JOY_BUTTON_B)
    check(game.mode=="moved","取消返回")
    finish_suite("M16_HUD_OK")
