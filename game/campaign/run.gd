extends RefCounted

const Orders = preload("res://campaign/orders.gd")
const Politics = preload("res://campaign/politics.gd")
const Magic = preload("res://spells/grimoire.gd")
const Optional = preload("res://content/optional/operations.gd")
const Finale = preload("res://content/finale/operations.gd")
const Council = preload("res://content/council/operations.gd")
const Ledger = preload("res://camp/ledger.gd")
const Bonds = preload("res://skills/bonds.gd")
const Quests = preload("res://personal/quests.gd")
const March = preload("res://content/march/operations.gd")
const Gear = preload("res://camp/gear.gd")
const Careers = preload("res://progression/careers.gd")
const Operations = preload("res://content/frontier/operations.gd")
const Arts = preload("res://skills/arts.gd")
const Roster = preload("res://progression/roster.gd")
const Chapters = preload("res://content/chapters.gd")
const Maps = preload("res://core/contracts/campaign_maps.gd")
const Memory = preload("res://memory/chronicle.gd")
const Growth = preload("res://progression/growth.gd")
const Company = preload("res://campaign/company.gd")
const Frontier = preload("res://core/contracts/frontier.gd")

func skill_chapter() -> int:
    return chapter if mission.is_empty() else mini(19,mission.cleared+1)


func prepare_arts(army: Array) -> void:
    for u: Dictionary in army:
        if u.team == 0:
            u.get_or_add("arts",{}).route = flags.get("route","")
    Magic.prepare(army,skill_chapter())


# 这一队列只供本次演出使用，不进入战役快照。
var capture_growth := false
var celebrations: Array = []
var mission: Dictionary = {}
var at_camp := false
var company := Company.new()
var chapter := -1
var data: Dictionary = {}
var flags: Dictionary = {}
var average := 0
var seed_value := 0
var initial: Dictionary = {}
var book := Memory.new()
var lines: Array = []
var line := 0
var opening := true
var slots: Dictionary = {}
var saving := false
var report := ""
var serial := 0
var story_moments: Array = []


func begin(index: int, previous: Array, rng: RandomNumberGenerator) -> Array:
    if index < 100:
        mission = {}
    if index == 0:
        story_moments = []
        company.reset()
    elif not at_camp:
        company.commit_party(chapter,previous)
    at_camp = false
    flags.erase("pair_forests")
    flags.erase("spell_field")
    flags.erase("site_rewards")
    flags.erase("personal_forest")
    chapter = index
    if chapter >= 11 and chapter <= 19:
        flags.roland_promise = Quests.completed(company.camp,2)
        flags.father_daughter_rank = Bonds.info(company.camp,2,3).get("rank","")
        flags.roland_rank = Bonds.info(company.camp,1,2).get("rank","")
        flags.roland_support_a = flags.roland_rank in ["A","A★","S"]
        flags.siblings_a = Bonds.info(company.camp,1,18).get("rank","") in ["A","A★","S"]
        flags.purge_stopped = flags.get("purges_stopped",false)
    data = scenario()
    if not mission.is_empty():
        mission.story = {}
        for key: String in ["title","location","brief","objective","lead","intro","outro"]:
            mission.story[key] = data[key]
    if chapter == 0:
        rng.randomize()
        seed_value = rng.seed
        flags = {}
    var army := Growth.carry([] if index in Frontier.SPECIAL else company.party(), data.army)
    preload("res://deployment/panel.gd").apply(self,army)
    for u: Dictionary in army:
        if index in Frontier.SPECIAL and u.team == 0:
            u.temporary = true
        u.acted = false
        if chapter in [0,1] and u.team==0:
            Orders.provision(u,company.members.get(u.id,{}))
        if chapter >= 2 and index not in Frontier.SPECIAL and u.team == 0:
            if company.members.has(u.id):
                Gear.carry(company.members[u.id],u)
            else:
                Gear.prepare(u)
            Gear.qualify(u)
    average = Growth.prepare(army)
    if chapter >= 2 and chapter in Frontier.SPECIAL:
        for u: Dictionary in army:
            if u.team == 0:
                Gear.prepare(u)
    if chapter >= 2 and chapter not in Frontier.SPECIAL:
        company.camp.get_or_add("inventory",{})
        Gear.loan(army,company.camp)
    if chapter >= 2:
        prepare_arts(army)
        Magic.reset_phase(army,0,1)
        if chapter == 18 and route()=="S":
            var zones := {}
            for y in data.rows.size():
                for x in data.rows[y].length():
                    zones[Vector2i(x,y)] = floori(y/6.0)
            flags.spell_field = {"zones":zones}
        bind_army(army)
        if contemporary():
            Quests.Battle.phase(army,0,2)
    if chapter not in Frontier.SPECIAL and mission.is_empty():
        Politics.Rules.prepare(chapter,army,flags)
    book.reset()
    initial = {}
    initial = snapshot(army,1,rng.state)
    if chapter >= 2:
        initial.enter = true
    return army


func contemporary() -> bool:
    return chapter >= 2 and chapter not in Frontier.SPECIAL


func bind_army(army: Array) -> void:
    if not contemporary():
        return
    var deployed := {}
    for u: Dictionary in army:
        if u.team == 0 and u.id <= 34 and not u.get("temporary",false):
            deployed[u.id] = u
            if u.id in [2,3] and u.get("personal",{}).get("awakened",false):
                u.arts.awakened = true
    Bonds.prepare(company.camp,deployed,mission.get("cleared",chapter))
    var token: String = mission.get("token","chapter-%d" % chapter)
    Quests.Battle.begin(army,token)
    Bonds.begin(company.camp,token)
    Bonds.bind(company.camp,army)


func facts() -> Dictionary:
    var values := flags.duplicate(true)
    var aliases := {"orders":"gareth_order","survivors":"gareth_list","intervention":"gareth_pact",
        "elm":"gareth_investigated","council_route":"route"}
    for key: String in aliases:
        var source: String = aliases[key]
        if flags.has(source):
            values[key] = flags[source]
    return values


func prepare_members() -> void:
    var camp := company.camp
    Bonds.prepare(camp,company.members,chapter)
    for activity: String in camp.get("activities",{}):
        var pair := activity.right(5).split("_")
        if pair.size() == 2:
            var source := "train" if activity.begins_with("train") else "meal"
            Bonds.award(camp,pair[0].to_int(),pair[1].to_int(),source,"%d-%s" % [camp.cycle,activity])
    for notice: Dictionary in Quests.sync_party(company.members,camp,chapter,facts()):
        camp.journal.append(notice.text)


func mission_options() -> Array:
    return Optional.offers(chapter,company.party(),flags)


func plan_mission(offer: Dictionary, base: Dictionary) -> void:
    var camp := company.camp
    var count: int = camp.get("bounties",0)
    var bounty: bool = offer.id>=111 and not offer.once
    mission = {"base":base,"cleared":chapter,"cycle":camp.cycle,"bounty":bounty,
        "rate":(100 if count==0 else (50 if count==1 else 0)) if bounty else 100,
        "token":"side-%d-%d-%d" % [camp.cycle,offer.id,count]}
    flags.optional_cleared = chapter
    for pair: Array in [["core_power","power_core"],["core_logic","calculation_core"],["core_memory","memory_core"]]:
        if flags.get(pair[1],false):
            flags[pair[0]] = true


func mission_exit(army: Array, state: int, won: bool) -> Dictionary:
    var base: Dictionary = mission.base.duplicate(true)
    if won and mission.rate > 0:
        for u: Dictionary in army:
            if u.team == 0:
                Gear.finish(u,company.camp)
        company.commit_party(chapter,army)
        flags.erase("optional_cleared")
        flags.erase("optional_run")
        flags.erase("spell_field")
        flags.erase("pair_forests")
        flags.erase("site_rewards")
        flags.erase("personal_forest")
        var camp := company.camp
        var ledger := Ledger.new()
        ledger.start(mission.cleared,company.members,camp,flags,make_unit)
        if mission.bounty:
            ledger.bounty(mission.token,mission.cycle)
        camp.journal.append("完成　" + data.title)
        base.company = company.snapshot()
        base.flags = flags.duplicate(true)
        base.rng_state = state
    book.reset()
    return base


func operations() -> Script:
    if chapter >= 100:
        return Optional
    if chapter >= 17:
        return Finale
    if chapter >= 11:
        return Council
    return March if chapter >= 5 else Operations


func route() -> String:
    return flags.get("route","") if chapter >= 17 else flags.get("route9","")


func deployment() -> Array:
    var ids := []
    var result := []
    for unit: Dictionary in company.party():
        var joint: bool = chapter==108 and flags.get("hearing_passed",false)
        if Politics.Rules.can_deploy(unit.id,flags,[] if joint else ids):
            ids.append(unit.id)
            result.append(unit)
    return result


func scenario(restoring := false) -> Dictionary:
    if chapter < 2:
        return Chapters.chapter(chapter)
    if restoring and not mission.is_empty():
        var saved: Dictionary = mission.story.duplicate(true)
        saved.rows = Optional.rows(chapter,flags)
        return saved
    return operations().chapter(chapter,deployment(),flags.duplicate(true) if restoring else flags,make_unit)


func make_unit(id: int, pos: Vector2i) -> Dictionary:
    var unit := Roster.make(id,pos)
    if id == 7 and chapter >= 3:
        while unit.level < 3:
            unit.level += 1
            Growth._grow(unit,seed_value,{})
    if chapter >= 2:
        Careers.prepare(unit)
        Gear.prepare(unit)
        Gear.qualify(unit)
    return unit


func settle(army: Array) -> void:
    if at_camp:
        return
    if chapter >= 2 and chapter not in Frontier.SPECIAL:
        for u: Dictionary in army:
            if u.team == 0:
                Gear.finish(u,company.camp)
    if flags.has("route9"):
        flags.route_9 = flags.route9
    if chapter == 9 and flags.has("march_reward") and not flags.get("march_paid",false):
        var reward: Dictionary = flags.march_reward
        var camp := company.camp
        camp.gold = camp.get("gold",1500)+reward.get("gold",0)
        camp.ore = camp.get("ore",0)+reward.get("ore",0)
        camp.magic_material = camp.get("magic_material",0)+reward.get("magic_material",0)
        if reward.has("heavy_weapon"):
            var stock: Dictionary = camp.get_or_add("inventory",{})
            stock.steel_axe = stock.get("steel_axe",0)+1
        flags.march_paid = true
    company.commit_party(chapter,army)
    if chapter not in Frontier.SPECIAL:
        var losses := Politics.settle(self,army)
        if losses.get("applied",false):
            for lost: int in losses.get("dead",[]):
                for friend: Dictionary in army:
                    if friend.team!=0 or friend.hp<=0 or friend.get("temporary",false):
                        continue
                    var farewell := preload("res://direction/relations.gd").lines("death",lost,friend.id,flags)
                    if not farewell.is_empty():
                        company.camp.journal.append("悼念　%s　%s"%[farewell[0].speaker,farewell[0].text])
                        break
    company.camp.seed_value = seed_value
    company.camp.deployed = []
    if chapter not in Frontier.SPECIAL:
        for u: Dictionary in army:
            if u.team == 0 and company.members.has(u.id):
                company.camp.deployed.append(u.id)
    at_camp = true
    book.reset()


func snapshot(army: Array, turn: int, state: int) -> Dictionary:
    var saved := {"chapter":chapter, "turn":turn, "rng_state":state, "army":army.duplicate(true),
        "flags":flags.duplicate(true), "seed_value":seed_value, "average":average,
        "company":company.snapshot(), "at_camp":at_camp}
    if not story_moments.is_empty():
        saved.story_moments = story_moments.duplicate()
    if not mission.is_empty():
        saved.mission = mission.duplicate(true)
    if not initial.is_empty():
        saved.initial = initial
    return saved


func apply(saved: Dictionary, rng: RandomNumberGenerator) -> void:
    chapter = saved.chapter
    story_moments = saved.get("story_moments",[]).duplicate()
    mission = saved.get("mission",{}).duplicate(true)
    at_camp = saved.get("at_camp",false)
    initial = saved.get("initial",saved).duplicate(true)
    flags = saved.flags.duplicate(true)
    company.restore(saved.get("company",{}))
    # 重新生成说明与地形，保留存档中的招募和分歧原值。
    seed_value = saved.seed_value
    data = scenario(true)
    average = saved.average
    rng.seed = seed_value
    rng.state = saved.rng_state
    report = ""


func markers() -> Dictionary:
    if chapter >= 2:
        return operations().markers(chapter,flags)
    var labels: Dictionary = data.get("markers",{}).duplicate()
    if flags.get("civilian_saved",false) and chapter == 0:
        labels.erase(Maps.CIVILIAN)
    if flags.get("bruno_recruited",false):
        labels.erase(Maps.FORGE)
    if flags.get("lia_recruited",false):
        labels.erase(Maps.HUT)
    return labels


func grant_objective(u: Dictionary, points: int) -> String:
    var rate := roundi(mission.get("rate",100)*company.camp.get("xp_percent",100)/100.0)
    var before := u.duplicate(true) if capture_growth else {}
    var result := Growth.objective(u,points,average,seed_value,rate)
    if result.gain==0:
        return ""
    if capture_growth:
        celebrations.append([before,u.duplicate(true)])
    return "　%s 经验 +%d" % [u.name,result.gain] + ("　升至 Lv.%d"%u.level if result.levels else "")


func grant(a: Dictionary, d: Dictionary, events: Array) -> void:
    var ally := a if a.team == 0 else d
    var foe := d if a.team == 0 else a
    var damage := 0
    for event: Dictionary in events:
        if event.source == ally.id:
            damage += event.damage
    var lethal: bool = foe.hp <= 0 and not events.is_empty() and events.back().source == ally.id
    if damage > 0 and ally.hp > 0 and chapter >= 2:
        var points := 2 + int(lethal) + int(ally.id == d.id)
        var strikes := 0
        for event: Dictionary in events:
            if event.source == ally.id:
                if event.damage > 0 and strikes > 0 and events[0].get("payer",-1) != ally.id:
                    points += 1
                strikes += 1
        if events[0].get("payer",-1) == ally.id:
            points += 1
        Careers.train(ally,ally.kind,points)
    var rate := roundi(mission.get("rate",100)*company.camp.get("xp_percent",100)/100.0)
    var before := ally.duplicate(true) if capture_growth else {}
    var result := Growth.award(ally,foe,damage,lethal,average,seed_value,rate)
    if result.gain > 0:
        if capture_growth:
            celebrations.append([before,ally.duplicate(true)])
        report = "%s  经验 +%d" % [ally.name,result.gain]
        if result.levels:
            report += "  升至 Lv.%d" % ally.level
            var names := {"max_hp":"生命","str":"力","mag":"魔","skl":"技","spd":"速","luck":"运","def":"防","res":"抗"}
            for stat: String in result.changes:
                report += " %s+%d" % [names.get(stat,stat),result.changes[stat]]


func autosave() -> String:
    var slot := book.next_auto()
    var error := book.save_slot(slot,initial)
    return "已保存章前进度" if error == OK else book.last_error


func inspect_slots(write: bool) -> void:
    saving = write
    slots = {}
    for slot: String in Memory.SLOTS:
        if write and not slot.begins_with("manual"):
            continue
        var title := "手动 " + slot.right(2)
        if slot.begins_with("auto"):
            title = "章前 0" + slot.right(1)
        elif slot == "suspend":
            title = "中断存档"
        slots[slot] = title + "    " + book.summary(slot)
