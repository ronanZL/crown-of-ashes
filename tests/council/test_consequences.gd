extends SceneTree

const Rules := preload("res://content/council/consequences.gd")
const Council := preload("res://content/council/operations.gd")
const Trial := preload("res://core/contracts/trial.gd")
const Company := preload("res://campaign/company.gd")

var company := Company.new()
var flags := {}
var context := {}
var stage := 11
var checks := 0
var errors := 0


func _initialize() -> void:
    _losses()
    _missing()
    _coexist()
    _alternative()
    _departures()
    _princess()
    print("Consequences checks=%d errors=%d" % [checks,errors])
    quit(int(errors > 0))


func _check(value: bool, reason: String) -> void:
    checks += 1
    if not value:
        errors += 1
        push_error(reason)


func _make(id: int, pos: Vector2i) -> Dictionary:
    var u: Dictionary = Trial.roster()[0]
    u.id = id
    u.name = {2:"罗兰",3:"艾琳娜",21:"薇洛妮卡",24:"阿尔文",25:"卡西乌斯"}.get(id,"同伴%d" % id)
    u.pos = pos
    u.mag = 1
    u.level = 18
    u.arts = {"selected":["old"]}
    return u


func _reset(ids: Array = [1,2,3]) -> void:
    flags = {}
    stage = 11
    context = {}
    company.reset()
    company.camp = {"order":ids.duplicate(),"inventory":{"药":1}}
    for id: int in ids:
        company.members[id] = _make(id,Vector2i.ZERO)
        flags["joined_%02d" % id] = true


func _save_load() -> void:
    var snapshot: Dictionary = bytes_to_var(var_to_bytes({"flags":flags,"company":company.snapshot()}))
    company.restore(snapshot.company)
    flags = snapshot.flags


func _settle(ch: int, losses: Array = [], opts: Dictionary = {}) -> Dictionary:
    var army := company.party()
    for u: Dictionary in army:
        if u.id in losses:
            u.hp = 0
    return Rules.settle(ch,army,company.members,company.camp,flags,opts)


func _options() -> Dictionary:
    var list := Rules.actions(stage,company.members,company.camp,flags,context)
    var result := {}
    for item: Dictionary in list:
        _check(not result.has(item.id) and item.has("reason") and item.has("impact") and item.has("confirm"),"操作协议")
        result[item.id] = item
    return result


func _do(key: String, confirm: bool = false) -> Dictionary:
    return Rules.execute(key,stage,company.members,company.camp,flags,_make,context,confirm)


func _issue(order: String, token: String, executed: bool = true, confirm: bool = true) -> Dictionary:
    return Rules.issue(order,token,company.members,company.camp,flags,executed,confirm)


func _losses() -> void:
    _reset()
    var before := company.snapshot()
    _check(not _settle(1,[1]).applied and company.snapshot() == before,"领队战败不结算")
    _check(not _settle(1,[2],{"result":"defeat"}).applied,"失败无损")
    _check(_settle(1,[2]).retreated == [2] and company.members.has(2),"普通默认休闲")
    _save_load()
    _check(not _settle(1,[2],{"death_mode":"classic"}).applied,"重入不改模式")
    _check(_settle(2,[3],{"difficulty":"hard","death_mode":"casual"}).retreated == [3],"难度独立")
    _reset()
    flags.death_mode = "injury"
    _check(_settle(1,[2]).wounded == [2] and not Rules.can_deploy(2,flags),"首次休养")
    for special in [3,7,10,15]:
        _check(not _settle(special,[2]).applied,"历史不推进")
    _check(not _settle(2,[],{"training":true}).applied and company.camp.wounds[2].remaining == 1,"训练不推进")
    _check(_settle(2).ready == [2] and Rules.can_deploy(2,flags),"休一战复出")
    _settle(4,[2])
    _check(company.camp.wounds[2].remaining == 2,"三战内再伤")
    _settle(5)
    _save_load()
    _settle(5)
    _check(not Rules.can_deploy(2,flags),"同场不重复推进")
    _settle(6)
    _check(Rules.can_deploy(2,flags) and flags.recovering_02,"重伤复出")
    var allies := Council.chapter(11,company.party(),flags,_make).army as Array
    Rules.prepare(11,allies,flags)
    _check(allies[1].str == 4 and allies[1].mag == 0 and company.members[2].str == 6,"临时力魔扣减与下限")
    allies[1].str += 1
    company.commit_party(11,allies)
    Rules.settle(11,allies,company.members,company.camp,flags)
    _check(company.members[2].str == 7 and company.members[2].mag == 1 and not flags.has("recovering_02"),"保留成长，去除扣减")
    _settle(12,[2])
    _check(company.camp.wounds[2].remaining == 1,"超出三战窗口")
    _reset()
    company.members[2].bag = [{"uid":10,"name":"盾","durability":9},{"uid":11,"unique":true},"药"]
    company.members[2].equipment = {"shield":{"uid":10,"name":"盾","durability":9}}
    company.members[2].mount = "白马"
    company.members[2].runes = [{"uid":12,"detachable":false}]
    var info := {"death_mode":"classic","bonds":{2:{1:"A★",3:"S"}},"family":{2:[1]},"location":"废堡"}
    var summary := _settle(6,[2],info)
    _check(summary.dead == [2] and not company.members.has(2) and flags.dead_02,"经典阵亡")
    _check(company.camp.inventory == {"药":2,"白马":1} and company.camp.returned_items.size() == 1,"普通物品和实例只回收一次")
    _check(company.camp.departures[2].unit.bag.size() == 1 and company.camp.departures[2].unit.runes.size() == 1,"唯一装备和不可拆符文封存")
    _check(company.camp.memorial[2].speaker == 3 and flags.widowed_03 and flags.support_off_02,"悼念与支援停用")
    _save_load()
    _check(_do("mourn:2").ok and not _do("mourn:2").ok and not _do("return:2").ok,"悼念免费一次，永久死亡")
    _reset()
    flags.dead_02 = true
    flags.roland_sacrifice = true
    _check(_settle(13,[2]).dead == [2],"确认剧情牺牲覆盖休闲")
    _reset([1,2,18])
    flags.left_18 = true
    flags.left_02 = true
    flags.roland_departure = "retire"
    _check(_settle(16).left.size() == 2 and not flags.has("hostile_02") and flags.hostile_18,"议会后果分类")


func _missing() -> void:
    _reset()
    company.members[3].xp = 83
    _check(_settle(11,[],{"missing":[3]}).missing == [3],"失联")
    _check(not company.camp.has("memorial") and not _do("locate:3").ok,"失联不立碑")
    _save_load()
    context.found = [3]
    _check(_do("locate:3").ok and _do("return:3").ok,"搜救与面谈")
    _check(company.members[3].xp == 83 and company.members[3].arts.selected == ["old"] and not _do("return:3").ok,"原状态归队且不重复")


func _proof() -> void:
    flags.merge({"village_saved":true,"aid_order":true,"captives_housed":true,"marshal_fate":"trial",
        "capital_inquiry":true,"witnesses_safe":true,"archive_safe":true,"publication":"public"},true)
    stage = 13
    context.tasks = [24,25]


func _coexist() -> void:
    _reset()
    flags.reputation = 65
    _check(_do("distinguish").ok and not _do("distinguish").ok,"复仇军支线一次")
    _proof()
    var before := company.snapshot()
    var prior := flags.duplicate(true)
    for key: String in ["village_saved","aid_order","captives_housed","capital_inquiry","witnesses_safe","archive_safe","publication"]:
        flags.erase(key)
        _check(not _do("hearing").ok,key+" 是硬条件")
        flags[key] = prior[key]
    _check(company.snapshot() == before,"查询无副作用")
    context.tasks = [25,24]
    _check(not _do("hearing").ok,"个人任务顺序")
    context.tasks = [24,25]
    flags.reputation = 64
    _check(not _do("hearing").ok,"高信望门槛")
    flags.reputation = 65
    _check(not _do("appoint",true).ok and _do("hearing").ok,"听证不可省略")
    _check(_do("appoint").confirm and not company.members.has(25),"展示代价")
    _save_load()
    _check(_do("appoint",true).ok and flags.coexist and flags.reputation == 60,"追责后共存")
    _check(not Rules.can_deploy(24,flags,[25]) and not Rules.can_deploy(25,flags,[24]),"同营禁同队")
    var team: Array = Council.chapter(14,company.party(),flags,_make).army
    _check(not team.any(func(u: Dictionary) -> bool: return u.id == 25),"自动部署限一人")
    _check(not _do("escort").ok,"未护送")
    context.escort_complete = true
    _check(_do("escort").ok and Rules.can_deploy(24,flags,[25]),"共同护送解锁共战")
    _check(_issue("break_trial","vow").ok and flags.hostile_24 and not flags.coexist,"破坏承诺")


func _alternative() -> void:
    for key: String in ["replace","coerce","hold","release"]:
        _reset()
        flags.reputation = 45
        _check(not _do("redirect").ok,"劝阻需要信望")
        _check(_do("reprisal",true).ok and flags.reputation == 30,"无差别报复")
        _proof()
        flags.reputation = 100
        _check(not _do("hearing").ok and _do("delay").ok,"报复永久关闭共存")
        _check(_do(key,true).ok,"决裂方案 "+key)
        _check(company.members.has(24) != company.members.has(25),"决裂互斥")
        _check(flags.get("hostile_24",false) == (key == "coerce"),"强压反叛")
    _reset()
    _do("ignore")
    stage = 12
    _check(not _do("distinguish").ok,"暂别")
    stage = 13
    _check(_do("distinguish").ok,"王都再遇")
    _reset()
    _proof()
    flags.marshal_fate = "exchange"
    _check(not _do("hearing").ok and _do("contact").ok,"换撤军再接触")
    flags.erase("aid_order")
    flags.erase("capital_inquiry")
    flags.erase("captives_housed")
    _check(_do("copy_aid").ok and _do("inquiry").ok and _do("house").ok,"公共补证")
    stage = 15
    _check(not _do("hearing").ok,"任命过期")
    context.ranks = {25:"B"}
    _check(_do("hearing").ok and _do("appoint",true).ok and not flags.coexist,"单独任命延期")
    _reset()
    _proof()
    flags.dead_25 = true
    _check(not _do("hearing").ok,"处决永久关闭")
    for fate: String in ["investigate","exchange"]:
        _reset([1,24])
        _proof()
        flags.reputation = 100
        flags.revenge_choice = "distinguish"
        flags.marshal_fate = fate
        flags.marshal_contact = true
        _check(not _do("hearing").ok and not _do("appoint",true).ok,"非公审不能共存")
    _reset([1,24])
    _proof()
    flags.reputation = 100
    flags.revenge_choice = "distinguish"
    _settle(13,[],{"missing":[24]})
    _check(not _do("hearing").ok,"失联不能绕过共存门槛")
    context.found = [24]
    _do("locate:24")
    _check(not _do("hearing").ok and _do("return:24").ok,"面谈后恢复公审")
    _reset()
    _proof()
    flags.route = "B"
    stage = 16
    _check(_do("military",true).ok and flags.military_appointment,"霸权征调")
    _check(_issue("dismiss_marshal","end").ok and not company.members.has(25) and not _do("military",true).ok,"撤职不可重发任命")


func _departures() -> void:
    _reset([1,16])
    context.ranks = {16:"A"}
    _check(_issue("confiscate","a",false,false).confirm and not company.camp.has("orders"),"命令预览")
    _issue("confiscate","a",false)
    _issue("confiscate","b",false)
    _check(not Rules.can_deploy(16,flags),"反复命令拒绝出战")
    _check(not _issue("confiscate","b").ok,"同一令牌幂等")
    _issue("confiscate","c")
    _check(not company.members.has(16) and _do("talk:16").ok and not _do("talk:16").ok,"亲友代劝一次")
    _settle(11)
    _settle(12)
    _settle(13)
    stage = 13
    _check(not _do("remedy:16").ok,"谈话不代替补救")
    context.remedies = ["repay"]
    _check(_do("remedy:16").ok and _do("return:16").ok and Rules.can_deploy(16,flags),"延期归队")
    _reset()
    _issue("hunt_father","h")
    var enemy := Rules.enemy_copy(3,Trial.roster()[4],company.camp)
    _check(enemy.id == 102 and enemy.level == 18 and enemy.battle.former_member == 3,"敌军使用原培养")
    enemy.arts.selected.clear()
    for ch in [14,16,17,18]:
        _settle(ch)
    stage = 18
    context.remedies = ["disarm"]
    _check(not _do("remedy:3").ok,"超期")
    context.rescue18 = {3:{"talk":true,"exit":true,"released":true}}
    _check(_do("remedy:3").ok and _do("return:3").ok and company.members[3].arts.selected == ["old"],"十八章放行补救")
    _reset([1,21,22,30])
    _issue("massacre","city")
    _check(company.members.size() == 1 and flags.hostile_21 and flags.massacre and not _do("return:21").ok,"守城永久决裂")
    _reset([1,10,13,19,20])
    _issue("draft_children","draft")
    _check(company.members.keys() == [1],"强征儿童导致出走")
    context.remedies = ["cancel"]
    for id in [10,13,19,20]:
        _check(_do("remedy:%d" % id).ok and _do("return:%d" % id).ok,"撤令后按人面谈")
    _reset([1,23])
    _issue("lethal_purge","purge")
    context.remedies = ["public_hearing"]
    _check(not _do("remedy:23").ok,"致死清洗不可挽回")


func _princess() -> void:
    _reset()
    stage = 12
    flags.merge({"veronica_score":5,"village_saved":true,"veronica_talk":true,"marshal_fate":"execute"})
    _check(not _do("princess").ok,"处决后附加条件")
    flags.captives_housed = true
    flags.no_reprisals = true
    _check(_do("princess").ok and not _do("princess").ok,"皇女入队一次")
    _issue("reprisal","evac")
    context.remedies = ["evacuate"]
    _check(_do("remedy:21").ok and _do("return:21").ok,"保护疏散挽回皇女")
