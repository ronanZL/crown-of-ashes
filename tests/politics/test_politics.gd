extends SceneTree

const Run = preload("res://campaign/run.gd")
const Politics = preload("res://campaign/politics.gd")
const Rules = Politics.Rules
const Gear = Run.Gear
const Bonds = Run.Bonds
var checks := 0
var failed := 0


func check(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failed += 1
        push_error(label)


func sample(chapter: int, ids: Array) -> Run:
    var run := Run.new()
    run.chapter = chapter
    run.data = {"location":"王都档案区"}
    for id: int in ids:
        run.company.members[id] = run.make_unit(id,Vector2i.ZERO)
    var ledger := Run.Ledger.new()
    ledger.start(chapter-1,run.company.members,run.company.camp,run.flags,run.make_unit)
    run.prepare_members()
    return run


func act(run: Run, id: String, confirm := false) -> void:
    var result := Politics.execute(run,id,confirm)
    check(result.has_all(["ok","message","confirm"]) and result.ok,id+" "+str(result))


func battle(run: Run, index: int, fallen := 0) -> Dictionary:
    run.chapter = index
    var army := run.company.party()
    for u: Dictionary in army:
        if u.id == fallen:
            u.hp = 0
        Gear.finish(u,run.company.camp)
    run.company.commit_party(index,army)
    return Politics.settle(run,army)


func losses() -> void:
    var run := sample(11,[1,2,3])
    var camp := run.company.camp
    run.flags.death_mode = "classic"
    check(battle(run,11,2).dead == [2],"经典阵亡")
    check(camp.settled == 10 and camp.council_settled[11].dead == [2],"军饷和战损隔离")
    check(camp.memorial[2].speaker == 3 and camp.memorial[2].location == "王都档案区","亲属留言")
    check(Bonds.state(camp,2) == "dead" and not Bonds.info(camp,2,3).active,"停用支援")
    act(run,"mourn:2")
    check(not Politics.execute(run,"mourn:2",true).ok and Bonds.info(camp,2,3).memorial != "","一次悼念")
    var ledger := Run.Ledger.new()
    ledger.start(11,run.company.members,camp,run.flags,run.make_unit)
    check(camp.settled == 11 and not Politics.settle(run,[]).applied,"军饷结算后重入")
    run = sample(4,[1,4])
    run.flags.death_mode = "injury"
    camp = run.company.camp
    check(battle(run,4,4).wounded == [4] and Bonds.state(camp,4) == "rest","首次负伤")
    check(battle(run,5).ready == [4],"首次复出")
    check(battle(run,6,4).wounded == [4] and camp.wounds[4].remaining == 2,"再伤")
    check(not battle(run,7).applied and not battle(run,108).applied and camp.wounds[4].remaining == 2,"历史及支线")
    battle(run,8)
    check(battle(run,9).ready == [4] and Bonds.state(camp,4) == "here","重伤复出")
    var army := run.company.party()
    var unit: Dictionary = army[1]
    var strength: int = unit.str
    unit.mag = 1
    Rules.prepare(11,army,run.flags)
    check(unit.str == strength-2 and unit.mag == 0,"复出减益")
    unit.str += 1
    run.chapter = 11
    run.company.commit_party(11,army)
    Politics.settle(run,army)
    unit = run.company.members[4]
    check(unit.str == strength+1 and unit.mag == 1 and not unit.has("battle"),"保留战中成长")
    check(battle(sample(4,[1,4]),4,4).retreated == [4],"休闲撤退")


func inventory() -> void:
    var run := sample(12,[1,22])
    var camp := run.company.camp
    var u: Dictionary = run.company.members[22]
    var strength: int = u.str
    var base_def: int = u.def
    u.mount = "horse"
    u.armor = "leather"
    u.accessory = "ring"
    Gear.apply(u)
    var w := Gear.build("steel_axe",["钢斧",800,1,"axe",0,30,12,90,8,0,1,1])
    w.forge = 2
    w.durability = 7
    u.bag = [w.duplicate(),{"supply":"potion"},{"supply":"kit","loan":true}]
    w.rune = "edge"
    w.mt += 1
    Gear.wield(u,w)
    var before := run.company.snapshot()
    var choice := Politics.execute(run,"reprisal",false)
    check(choice.confirm and choice.message.contains(u.name) and before == run.company.snapshot(),"确认前只读")
    act(run,"reprisal",true)
    check(not run.company.members.has(22) and Bonds.state(camp,22) == "away","暂离冻结")
    for key: String in ["horse","leather","ring","edge","potion"]:
        check(camp.inventory.get(key,0) == 1,"回收 "+key)
    check(camp.inventory.get("kit",0) == 0 and camp.spares.size() == 2,"借品丢弃")
    check(camp.spares[0].mt == 12 and camp.spares[0].durability == 7 and camp.spares[0].forge == 2,"实例完整")
    check(not Politics.execute(run,"remedy:22",true).ok,"缺少补救")
    run.flags.optional_done_107 = true
    run.flags.north_rescues = 2
    act(run,"remedy:22")
    act(run,"return:22")
    u = run.company.members[22]
    check(u.str == strength and u.def == base_def and u.mount == "" and u.weapon == "","归队无装备残值")
    check(Bonds.state(camp,22) == "here" and not Politics.execute(run,"return:22",true).ok,"不重发")


func trial() -> Run:
    var run := sample(13,[1,2,3])
    run.flags = {"archive_safe":true,"witnesses_safe":true,"publication":"public","village_saved":true,
        "marshal_fate":"trial","reputation":65,"veronica_score":5,"veronica_talk":true}
    for id: String in ["princess","distinguish","copy_aid","inquiry","house"]:
        act(run,id)
    return run


func hearing() -> void:
    var run := sample(13,[1])
    run.flags.capital_inquiry = true
    act(run,"quest:24:start")
    act(run,"quest:24:finish0")
    check(not run.company.members.has(24) and Bonds.state(run.company.camp,24) == "","阿尔文访客")
    act(run,"distinguish")
    check(run.company.members[24].personal.rewarded,"访客正式加入")
    run = trial()
    var camp := run.company.camp
    for row: Dictionary in Politics.offers(run):
        check(row.has_all(["id","text","impact","reason"]),"选项结构")
    for id: String in ["quest:24:start","quest:24:finish1","quest:25:start","quest:25:finish0"]:
        act(run,id)
    check(camp.council_tasks == [24,25] and Bonds.state(camp,25) == "" and not run.company.members.has(25),"访客无正式编制")
    check(not Politics.execute(run,"appoint",true).ok,"先听证")
    act(run,"hearing")
    check(Politics.execute(run,"appoint",false).confirm and run.flags.reputation == 65,"政治代价")
    act(run,"appoint",true)
    check(run.flags.reputation == 60 and run.company.members[25].personal.awakened,"正式招募发奖励")
    check(not Rules.can_deploy(25,run.flags,[24]) and not Politics.execute(run,"escort",true).ok,"同营禁同队")
    run.flags.optional_cleared = 13
    run.flags.optional_done_108 = true
    var army: Array = Run.Optional.chapter(108,run.company.party(),run.flags,run.make_unit).army
    Run.Optional.event(108,"enter",{},army,run.flags,1,run.make_unit)
    for u: Dictionary in army:
        if u.id == 102:
            u.hp = 0
    for turn in range(1,8):
        army[0].pos = Vector2i(run.flags.optional_run.cart,7)
        Run.Optional.event(108,"round",{},army,run.flags,turn,run.make_unit)
    Politics.sync(run)
    check(Rules.can_deploy(25,run.flags,[24]) and camp.relationships.events.get("reconciled",false),"实际护送通关")
    check(Bonds.info(camp,24,25).level == 0,"不赠终段支援")
    act(run,"order:break_trial",true)
    check(not run.company.members.has(24) and not run.flags.joint_escort and run.flags.hostile_24,"违约反叛")
    run = trial()
    act(run,"quest:25:start")
    check(Politics.execute(run,"quest:25:finish0",false).confirm,"倒序警告")
    act(run,"quest:25:finish0",true)
    act(run,"quest:24:start")
    act(run,"quest:24:finish1")
    check(not Politics.execute(run,"hearing",true).ok and run.company.camp.council_tasks == [25,24],"倒序不能共存")
    act(run,"replace",true)
    check(not run.company.members.has(24) and run.company.members.has(25),"单独任命")


func departures() -> void:
    var run := sample(16,[1,2,18])
    var camp := run.company.camp
    var ally: Dictionary = run.company.members[18]
    ally.bag.append(Run.Quests.Gear.item(18,1))
    run.flags = {"left_18":true,"left_02":true,"roland_departure":"retire"}
    var army: Array = [run.company.members[1].duplicate(true)]
    run.company.commit_party(16,army)
    var result := Politics.settle(run,army)
    check(result.left.size() == 2 and camp.get("battle_count",0) == 0,"表决离队不推进战损")
    check(camp.departures[18].kind == "rebel" and camp.departures[2].kind == "permanent","反叛与隐退")
    check(camp.departures[18].unit.bag[0].bound == 18 and camp.spares.size() == 1,"专武保留")
    check(not Politics.execute(run,"return:18",true).ok,"反叛不可直接归队")
    run = sample(12,[1,21])
    run.flags.optional_done_107 = true
    run.flags.north_rescues = 2
    act(run,"reprisal",true)
    check(not Politics.execute(run,"remedy:21",true).ok,"早先疏散不抵消新报复")
    run = sample(13,[1,2,3])
    run.flags.missing = [3]
    check(battle(run,13).missing == [3] and Bonds.state(run.company.camp,3) == "lost","失联")
    run.flags.found = [3]
    act(run,"locate:3")
    act(run,"return:3")
    check(Bonds.state(run.company.camp,3) == "here","寻回")
    check(battle(run,14).missing.is_empty(),"失联与搜救证据只消费一次")
    run = sample(13,[1,2])
    run.flags.dead_02 = true
    run.flags.roland_sacrifice = true
    check(battle(run,13).dead == [2] and run.company.camp.departures[2].reason == "剧情牺牲","剧情死亡")
    run = sample(4,[1,2])
    var before := run.company.snapshot()
    run.flags.result_4 = "defeat"
    check(not Politics.settle(run,run.company.party()).applied and before == run.company.snapshot(),"败战不结算")


func _initialize() -> void:
    var run := Run.new()
    var army := run.begin(0,[],RandomNumberGenerator.new())
    run.settle(army)
    check(run.company.camp.council_settled.has(0) and run.company.camp.battle_count==1,"序章实际出击数据")
    check(not Politics.settle(run,army).applied and run.company.camp.battle_count==1,"序章禁止重复结算")
    losses()
    inventory()
    hearing()
    departures()
    print("politics ", "PASS" if failed == 0 else "FAIL", " ", checks)
    quit(int(failed != 0))
