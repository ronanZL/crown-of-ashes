extends "campaign.gd"

func run() -> void:
    boot()
    await process_frame
    button("campaign")
    button("skip_lines")
    var prince: Dictionary = game.army[0]
    check(prince.bag.size()==2,"序章背包")
    game.rng.seed = 47
    game.campaign.seed_value = 47
    var saved := game.snapshot()
    button("handbook")
    button("answer_guide_1")
    button("answer_guide_0")
    button("answer_close")
    check(game.mode=="idle" and game.snapshot()==saved,"手册关闭")
    tap(prince.pos)
    check("weapons" in game.hud.active and "inspect" in game.hud.active and "bag" not in game.hud.active and "art" not in game.hud.active and "strike" not in game.hud.active,"序章指令及满血隐藏")
    for tick in 14:
        await process_frame
    game.hover(Vector2i(7,6))
    await capture("m13-ready")
    button("inspect")
    check(game.status_screen.visible and game.status_screen.page==0,"查看能力")
    pad(JOY_BUTTON_B)
    check(game.mode=="selected" and game.snapshot()==saved,"查看角色未修改战局")
    button("weapons")
    await capture("m13-loadout")
    button("answer_w0")
    check(prince.weapon=="青铜剑" and not prince.acted,"换装不耗行动")
    pad(JOY_BUTTON_B)
    button("undo")
    check(game.snapshot()==saved,"换装回溯")
    prince = game.army[0]
    var wheel := InputEventMouseButton.new()
    wheel.position = game.board.to_global(Vector2(prince.pos)*32+Vector2(16,16))
    wheel.button_index = MOUSE_BUTTON_WHEEL_UP
    wheel.pressed = true
    root.push_input(wheel,true)
    check(game.board.scale==Vector2(2,2),"整数放大")
    tap(prince.pos)
    check(game.selected==prince,"缩放后仍能选人")
    root.push_input(wheel,true)
    game.pan_to(Vector2(game.board.position.x,0))
    var start_y: float = game.board.position.y
    game.instant = false
    game.press(Vector2i(7,6))
    for tick in 100:
        if game.mode!="busy":
            break
        await process_frame
    game.instant = true
    check(game.mode=="moved" and game.board.position.y<start_y,"放大地图跟随行进")
    check(game.hud.view.board_pos==game.board.global_position,"地标随镜头移动")
    pad(JOY_BUTTON_B)
    check(game.BOUNDS.has_point(game.board.to_global(Vector2(prince.pos)*32+Vector2(16,16))),"撤销后镜头回到原单位")
    game.focus_cell(Vector2i(7,11))
    check(game.BOUNDS.has_point(game.board.to_global(Vector2(7,11)*32+Vector2(16,16))),"镜头跟随")
    game.zoom_map(-1,Vector2(437,360))
    game.zoom_map(-1,Vector2(437,360))
    pad(JOY_BUTTON_B)
    move(1,Maps.CIVILIAN)
    move(0,Vector2i(7,6))
    move(2,Vector2i(7,7))
    move(1,Vector2i(6,8),Vector2i(7,8))
    prince = game.army[0]
    tap(prince.pos)
    await capture("m13-palace")
    pad(JOY_BUTTON_B)
    game.begin_chapter(0)
    button("skip_lines")
    prince = game.army[0]
    var enemy: Dictionary = game.army[3]
    enemy.pos = Vector2i(7,4)
    prince.hp -= 5
    game.refresh()
    saved = game.snapshot()
    tap(prince.pos)
    game.hover(Vector2i(7,3))
    check(enemy.pos in game.hud.view.projected_targets and game.snapshot()==saved,"预移动标示射程，不消耗行动或随机数")
    tap(Vector2i(7,3))
    check(game.mode=="moved","预移动")
    await capture("m13-moved")
    button("strike")
    button("answer_w0")
    check(prince.weapon=="晨誓" and game.pending_weapon==0,"选择备用武器不写背包")
    tap(enemy.pos)
    check(game.mode=="preview" and game.hud.view.selected.weapon=="青铜剑","预览备用武器")
    var damage: int = game.preview.attacker.damage
    pad(JOY_BUTTON_DPAD_LEFT)
    check(game.pending_weapon==-1 and game.preview.attacker.damage!=damage,"预测换武重算")
    pad(JOY_BUTTON_DPAD_RIGHT)
    check(game.pending_weapon==0 and game.snapshot()==saved,"换回不改快照")
    await capture("m13-preview")
    pad(JOY_BUTTON_B)
    check(game.mode=="moved" and game.aiming and game.snapshot()==saved,"取消预测")
    pad(JOY_BUTTON_B)
    pad(JOY_BUTTON_B)
    check(not game.aiming and game.pending_weapon==-1,"退出选武")
    tap(enemy.pos)
    button("weapon_next")
    button("attack")
    check(prince.weapon=="青铜剑" and prince.acted,"攻击提交装备")
    button("undo")
    check(game.snapshot()==saved,"攻击回溯")
    prince = game.army[0]
    tap(prince.pos)
    button("bag")
    button("answer_bag1")
    check(prince.acted and prince.hp==prince.max_hp and prince.bag.size()==1,"药品只用一次")
    button("undo")
    check(game.snapshot()==saved,"用药回溯")
    finish_suite("ORDERS_OK")
