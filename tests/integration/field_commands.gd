extends "frontier.gd"

const Bonds = Match.PairCommand.Bonds
var differences: Array[String] = []


func run() -> void:
    boot()
    await process_frame
    test_camp()
    for scenario: Callable in [test_duo, test_attack, test_cancel, test_magic]:
        if failed:
            break
        boot()
        await process_frame
        game.begin_chapter(0)
        game.rng.seed = 325
        game.campaign.seed_value = 325
        game.begin_chapter(1)
        game.begin_chapter(5)
        button("skip_lines")
        scenario.call()
    for note: String in differences:
        push_error(note)
        failed = true
    finish_suite("FIELD_COMMANDS_OK")


# 快照差异在最后统一报错，确保取消时的差异不会阻断后续收费和回溯检查。
func compare_state(before: Dictionary, label: String) -> void:
    var after := game.snapshot()
    if before != after:
        var keys := []
        for key: String in before:
            if not after.has(key) or before[key] != after[key]:
                keys.append(key)
        differences.append("%s 快照不一致 %s，当前标记 %s" % [label, keys, after.flags])


func undo_once(before: Dictionary, budget: int, label: String) -> void:
    if failed:
        return
    var book := game.campaign.book
    check(game.mode == "idle" and book.can_undo() and book.remaining == budget, label + " 行动记录")
    button("undo")
    check(game.mode == "idle" and not book.can_undo() and book.remaining == budget - 1, label + " 单次回溯")
    compare_state(before, label)


func test_attack() -> void:
    var cleric: Dictionary = game.army[1]
    var target: Dictionary = game.army[4]
    var budget := game.campaign.book.remaining
    tap(cleric.pos)
    button("bag")
    button("answer_magic")
    button("answer_radiance")
    var grimoire: Dictionary = cleric.battle.grimoire
    check(game.mode == "selected" and grimoire.active == "radiance" and grimoire.uses.radiance == 12
        and not game.campaign.book.can_undo(), "切换光矢不消耗行动或次数")
    var before := game.snapshot()
    tap(Vector2i(5,5))
    tap(target.pos)
    check(game.mode == "preview" and game.preview.attacker.count == 2 and game.snapshot() == before, "光矢预测不收费")
    button("attack")
    check(cleric.acted and target.hp == 0 and grimoire.uses.radiance == 10 and cleric.staff.durability == 25, "光矢两击扣两次")
    undo_once(before, budget, "光矢")


func prepare_heal() -> Dictionary:
    var prince: Dictionary = game.army[0]
    var cleric: Dictionary = game.army[1]
    prince.hp -= 12
    game.refresh()
    var before := game.snapshot()
    tap(cleric.pos)
    button("bag")
    button("answer_magic")
    button("answer_mend")
    button("answer_cell_2_7")
    check(game.prompt.contains("祈愈") and game.message.contains("8 → 20")
        and game.choices[0].impact.contains("法术次数 8 → 7"), "祈愈预测")
    return before


func test_cancel() -> void:
    var before := prepare_heal()
    for i in 3:
        button("answer_return")
    check(game.mode == "selected" and not game.campaign.book.can_undo(), "取消施放")
    compare_state(before, "取消祈愈")


func test_magic() -> void:
    var budget := game.campaign.book.remaining
    var before := prepare_heal()
    var prince: Dictionary = game.army[0]
    var cleric: Dictionary = game.army[1]
    button("answer_confirm")
    check(prince.hp == prince.max_hp and cleric.acted and cleric.battle.grimoire.uses.mend == 7
        and cleric.staff.durability == 25, "祈愈只耗一次法术")
    undo_once(before, budget, "祈愈")
    if failed:
        return
    before = game.snapshot()
    tap(game.army[1].pos)
    tap(Vector2i(3,7))
    check(game.mode == "moved", "治疗杖预移动")
    button("bag")
    button("answer_magic")
    button("answer_heal_staff")
    button("answer_cell_2_7")
    check(game.choices[0].impact.contains("杖耐久 25 → 24"), "杖费用预测")
    button("answer_confirm")
    check(game.army[0].hp == game.army[0].max_hp and game.army[1].acted and game.army[1].staff.durability == 24
        and game.army[1].battle.grimoire.uses.mend == 8, "治疗杖只耗一点耐久")
    undo_once(before, budget - 1, "移动后用杖")


func test_duo() -> void:
    var a: Dictionary = game.army[0]
    var b: Dictionary = game.army[3]
    var target: Dictionary = game.army[4]
    var ledger := game.campaign.company.camp
    # 双方均可触及掌钥人，目标能承受两击，避免击杀触发剧情。
    a.pos = Vector2i(5,5)
    b.pos = Vector2i(8,5)
    target.max_hp = 150
    target.hp = 150
    for i in 11:
        Bonds.award(ledger,1,3,"story",str(i),20)
    for i in range(Bonds.info(ledger,1,3).level,3):
        Bonds.choose(ledger,1,3,"read")
    Bonds.bind(ledger,game.army)
    game.refresh()
    var before := game.snapshot()
    var budget := game.campaign.book.remaining
    tap(a.pos)
    tap(Vector2i(6,5))
    check(game.mode == "moved", "双人预移动")
    button("bag")
    button("answer_duo")
    button("answer_1-3")
    button("answer_101")
    button("answer_next")
    check(game.prompt.contains("全中无暴击预测") and game.message.contains(b.name), "伙伴联击预测")
    for i in 3:
        button("answer_return")
    check(game.mode == "moved" and not game.campaign.book.can_undo(), "取消联击恢复预移动")
    compare_state(before, "取消联击")
    button("bag")
    button("answer_duo")
    button("answer_1-3")
    button("answer_101")
    button("answer_confirm")
    check(a.acted and b.battle.assisted and not b.acted and target.hp < 150, "联击行动与伤害")
    check(a.durability == before.army[0].durability - 2 and b.durability == before.army[3].durability - 2,
        "双方各付两点耐久")
    check("1-3" in a.battle.duos and "1-3" in b.battle.duos, "组合次数")
    undo_once(before, budget, "双人战技")


func open_skills(id: int) -> void:
    camp("party")
    var hub := game.hub
    for i in hub.rows.size():
        if hub.rows[i].key == "unit" and hub.rows[i].arg == id:
            for j in posmod(i - hub.selected, hub.rows.size()):
                pad(JOY_BUTTON_DPAD_DOWN)
            pad(JOY_BUTTON_A)
            camp("skills")
            check(game.mode == "skills" and game.skill_unit.id == id, "整备成员 %d" % id)
            return
    check(false, "缺少成员 %d" % id)


func test_camp() -> void:
    var campaign := game.campaign
    campaign.chapter = 11
    var party := []
    for id: int in [1,7,8]:
        var u := campaign.make_unit(id,Vector2i.ZERO)
        if id in [7,8]:
            u.proficiency.reason = 80
        if id == 7:
            u.level = 15
        party.append(u)
    campaign.company.commit_party(11,party)
    campaign.settle([])
    var ledger := campaign.company.camp
    game.enter_camp()
    ledger.gold = 900
    ledger.inventory.reason_text = 1
    game.hub.refresh()
    var before := game.snapshot()
    camp("hearing")
    check(game.mode == "choice" and game.prompt == "军团听证", "听证入口")
    button("answer_reprisal")
    check(game.prompt == "确认命令", "不可逆命令确认")
    button("answer_return")
    check(game.prompt == "军团听证", "撤回命令")
    button("answer_return")
    check(game.mode == "camp" and game.hub.page == "home" and not game.hud.visible, "听证返回")
    compare_state(before, "撤回听证")
    open_skills(7)
    if failed:
        return
    var mage := game.skill_unit
    button("study")
    button("answer_arc")
    button("answer_return")
    check(ledger.gold == 900 and ledger.inventory.reason_text == 1 and "arc" not in mage.get("spells",[]), "取消学习")
    button("answer_arc")
    button("answer_gold")
    check(game.mode == "skills" and "arc" in mage.get("spells",[]) and ledger.gold == 450
        and ledger.inventory.reason_text == 1, "诺埃尔折扣学费")
    button("study")
    button("answer_arc")
    check(game.message.contains("已经习得") and ledger.gold == 450 and ledger.inventory.reason_text == 1, "禁止重复学习")
    button("answer_return")
    var equipped: Array = mage.arts.equipped.duplicate()
    button("presets")
    button("answer_save2")
    check(mage.arts.get("presets",{}).get("2") == equipped and "flare" in equipped, "保存第二套预设")
    button("equip_flare")
    check("flare" not in mage.arts.equipped, "卸下战技")
    button("presets")
    button("answer_load2")
    check(game.mode == "skills" and mage.arts.equipped == equipped, "恢复预设")
    button("close_skills")
    pad(JOY_BUTTON_B)
    pad(JOY_BUTTON_B)
    open_skills(8)
    button("study")
    button("answer_arc")
    button("answer_gold")
    check(game.message.contains("学习失败") and ledger.gold == 450 and ledger.inventory.reason_text == 1
        and "arc" not in game.skill_unit.get("spells",[]), "学费不足不扣款")
    button("answer_arc")
    button("answer_book")
    check(game.mode == "skills" and ledger.gold == 450 and ledger.inventory.reason_text == 0
        and "arc" in game.skill_unit.get("spells",[]), "训练书付款")
