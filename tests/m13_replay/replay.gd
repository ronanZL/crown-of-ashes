extends "../integration/frontier.gd"

const Gear = Match.Run.Gear
var problems: Array[String] = []
var used_potion := false


func capture(tag: String) -> void:
    if tag.begins_with("m13-replay-") and DisplayServer.get_name() != "headless":
        await super.capture(tag)
        print(ProjectSettings.globalize_path("user://trial-m2-" + tag + ".png"))


func expect(ok: bool, label: String) -> void:
    if not ok:
        problems.append("第%d章 %s %s" % [game.campaign.chapter,game.mode,label])


func same(before: Dictionary, label: String) -> void:
    var after := game.snapshot()
    if before != after:
        var keys := []
        for key: String in before:
            if before[key] != after.get(key):
                keys.append(key)
        expect(false,label + " 快照差异 " + str(keys))


func reload_slot(before: Dictionary, slot: String) -> void:
    button("save")
    button(slot)
    if failed:
        return
    boot()
    await process_frame
    button("load")
    button(slot)
    same(before,"重启读档 " + slot)


func rewind(before: Dictionary, label: String) -> void:
    if failed:
        return
    var book := game.campaign.book
    var budget := book.remaining
    check(book.can_undo(),label + " 缺少行动记录")
    button("undo")
    expect(book.remaining == budget - 1,label + " 回溯次数")
    same(before,label)


func test_palace() -> void:
    boot()
    await process_frame
    button("campaign")
    button("skip_lines")
    game.rng.seed = 47
    game.campaign.seed_value = 47
    var hero: Dictionary = game.army[0]
    var foe: Dictionary = game.army[3]
    foe.pos = Vector2i(7,4)
    foe.hp = 100
    foe.max_hp = 100
    hero.hp -= 5
    game.refresh()
    var before := game.snapshot()
    var step := Vector2i(7,3)
    tap(hero.pos)
    tap(step)
    for menu: String in ["bag","strike"]:
        button(menu)
        pad(JOY_BUTTON_B)
        expect(game.mode == "moved" and hero.pos == step,menu + " 返回保留预移动")
        same(before,menu + " 返回")
    button("strike")
    button("answer_w0")
    tap(foe.pos)
    check(game.mode == "preview","移动后选武预测")
    if failed:
        return
    var bronze := game.preview.duplicate(true)
    button("weapon_prev")
    expect(game.pending_weapon == -1 and bronze.attacker.damage != game.preview.attacker.damage,"换武重算伤害")
    button("weapon_next")
    expect(game.preview == bronze and game.hud.view.selected.weapon == "青铜剑","切回备用剑")
    same(before,"预览循环")
    await capture("m13-replay-preview")
    pad(JOY_BUTTON_B)
    expect(game.aiming and game.mode=="moved","预测返回瞄准")
    pad(JOY_BUTTON_B)
    expect(game.mode=="choice","瞄准返回武器")
    pad(JOY_BUTTON_B)
    expect(game.pending_weapon == -1 and game.mode == "moved","取消攻击还原选择")
    pad(JOY_BUTTON_B)
    pad(JOY_BUTTON_B)
    expect(not game.campaign.book.can_undo() and hero.pos == before.army[0].pos,"取消未写行动")
    same(before,"取消移动")
    tap(hero.pos)
    tap(step)
    tap(foe.pos)
    button("weapon_next")
    expect("menu" not in game.hud.active,"预测不显示回主菜单")
    game.request("menu")
    button("confirm")
    boot()
    await process_frame
    button("load")
    button("suspend")
    check(game.mode == "idle" and game.pending_weapon == -1 and not game.campaign.book.can_undo(),"中断读档不提交移动或换武")
    if failed:
        return
    same(before,"预测中断读档")
    hero = game.army[0]
    foe = game.army[3]
    tap(hero.pos)
    tap(step)
    tap(foe.pos)
    button("weapon_next")
    button("attack")
    expect(hero.weapon == "青铜剑" and hero.acted and hero.pos == step and hero.bag[0] == Gear.current(before.army[0]),"攻击提交武器")
    expect(100 - foe.hp == bronze.attacker.damage and hero.durability == before.army[0].bag[0].durability,"普攻伤害与耐久")
    await reload_slot(game.snapshot(),"manual_04")
    rewind(before,"读档回溯攻击")
    if failed:
        return
    hero = game.army[0]
    tap(hero.pos)
    button("weapons")
    button("answer_w0")
    tap(step)
    expect(game.mode == "moved" and hero.pos == step and not hero.acted,"即时换装不消耗行动")
    var equipped := game.snapshot()
    expect(equipped.army[0].pos == before.army[0].pos and hero.weapon == "青铜剑","只提交装备")
    button("strike")
    button("answer_w0")
    pad(JOY_BUTTON_B)
    pad(JOY_BUTTON_B)
    button("bag")
    button("answer_bag1")
    expect(hero.hp == hero.max_hp and hero.acted and hero.pos == step
        and hero.bag == [Gear.current(before.army[0])] and hero.weapon == "青铜剑","待选武器后用药")
    await reload_slot(game.snapshot(),"manual_05")
    rewind(equipped,"读档回溯用药")
    rewind(before,"继续回溯即时换装")
    expect(not game.campaign.book.can_undo(),"无多余记录")


# 沿用主线通关输入，只把第一章王子在村口的待机换成换装、用药。
func move(index: int, cell: Vector2i, target := Match.NONE) -> void:
    if failed or game.campaign.chapter != 1 or used_potion or index != 0 or cell != Maps.HOME:
        super.move(index,cell,target)
        return
    used_potion = true
    var hero: Dictionary = game.army[0]
    hero.hp -= 5
    game.refresh()
    tap(hero.pos)
    button("weapons")
    button("answer_w0")
    tap(cell)
    button("bag")
    button("answer_bag1")
    expect(hero.acted and hero.hp == hero.max_hp and hero.weapon == "青铜剑"
        and hero.bag.size() == 1 and hero.bag[0].weapon == "晨誓","第一章换装用药")


func kit(u: Dictionary) -> Array:
    # 营地会校正专武属性、绑定与售价，按实物顺序和耐久比对。
    var result := []
    for item: Dictionary in [u] + u.bag:
        result.append([item.weapon,item.durability] if item.has("weapon") else item.supply)
    return result


func route() -> void:
    await through_village()
    if failed:
        return
    check(used_potion,"已走村口用药分支")
    var cargo := {}
    for u: Dictionary in game.army:
        if u.team == 0 and u.get("kit_issued",false):
            cargo[u.id] = kit(u)
    button("progress")
    if failed:
        return
    for id: int in cargo:
        expect(kit(game.campaign.company.members[id]) == cargo[id],"营地物品 %d" % id)
    camp("save")
    button("manual_02")
    boot()
    await process_frame
    button("load")
    button("manual_02")
    if failed:
        return
    for id: int in cargo:
        expect(kit(game.campaign.company.members[id]) == cargo[id],"营地读档物品 %d" % id)
    depart(2)
    if failed:
        return
    var deployed := 0
    for u: Dictionary in game.army:
        if u.id in cargo:
            deployed += 1
            expect(kit(u) == cargo[u.id],"出击物品 %d" % u.id)
    expect(deployed == 5 and cargo.size() == 5 and kit(game.army[0]) == cargo[1],"五名旧队员与王子随身物品")
    await test_arts()


func test_arts() -> void:
    var hero: Dictionary = game.army[0]
    var foe: Dictionary = game.army[6]
    foe.pos = Vector2i(8,4)
    foe.max_hp = 100
    foe.hp = 100
    game.rng.seed = 47
    game.refresh()
    var before := game.snapshot()
    tap(hero.pos)
    tap(Vector2i(7,4))
    check(game.mode == "moved","第二章预移动")
    button("strike")
    button("answer_w0")
    pad(JOY_BUTTON_B)
    pad(JOY_BUTTON_B)
    button("art")
    expect(game.pending_weapon == -1 and game.art_id == "aim","切战技清除未提交换武")
    tap(foe.pos)
    check(game.mode == "preview","精准斩预览")
    if failed:
        return
    expect("weapon_next" not in game.hud.active and game.hud.view.selected.weapon == "青铜剑","战技预览锁定武器")
    same(before,"战技预览")
    pad(JOY_BUTTON_B)
    pad(JOY_BUTTON_B)
    button("weapons")
    button("answer_w0")
    expect(game.art_id == "" and hero.weapon == "晨誓" and not hero.acted,"换武清除战技")
    tap(Vector2i(7,4))
    var equipped := game.snapshot()
    button("art")
    tap(foe.pos)
    check(game.mode == "preview" and game.art_id == "aim","晨誓精准斩")
    if failed:
        return
    var damage: int = game.preview.attacker.damage
    await capture("m13-replay-aim")
    button("attack")
    expect(damage > 0 and game.mode == "idle","战技结算")
    expect(hero.acted and hero.weapon == "晨誓" and hero.durability == equipped.army[0].durability - 2
        and hero.bag == equipped.army[0].bag and 100 - foe.hp == damage,"精准斩只扣当前武器两点耐久且伤害符合预测")
    await reload_slot(game.snapshot(),"manual_06")
    rewind(equipped,"回溯战技")
    rewind(before,"回溯换武")
    if failed:
        return
    hero = game.army[0]
    # docs/equipment.md 允许零耐久普攻，禁用需要耐久的战技。
    hero.bag[0].durability = 0
    game.refresh()
    before = game.snapshot()
    tap(hero.pos)
    tap(Vector2i(7,4))
    button("strike")
    button("answer_w0")
    await capture("m13-replay-empty")
    expect(game.pending_weapon == 0,"零耐久仍允许选择普通攻击 " + game.message)
    if game.pending_weapon >= 0:
        pad(JOY_BUTTON_B)
        pad(JOY_BUTTON_B)
    tap(foe.pos)
    button("weapon_next")
    expect(game.pending_weapon == 0,"零耐久仍允许预测换武 " + game.message)
    pad(JOY_BUTTON_B)
    same(before,"零耐久取消预测")
    pad(JOY_BUTTON_B)
    button("weapons")
    button("answer_w0")
    expect(hero.weapon == "晨誓" and hero.durability == 0,"零耐久行囊换武")
    tap(Vector2i(7,4))
    expect("art" not in game.hud.active,"零耐久不显示无法发动的战技")
    expect(game.art_id == "","零耐久禁用战技")
    tap(foe.pos)
    check(game.mode == "preview","零耐久普通攻击预测")
    button("attack")
    expect(hero.acted and hero.durability == 0 and game.army[6].hp < 100,"零耐久仍可普攻")


func run() -> void:
    await route()
    if not failed:
        await test_palace()
    for note: String in problems:
        push_error(note)
        failed = true
    finish_suite("M13_REPLAY_OK")
