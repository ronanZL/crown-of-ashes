extends RefCounted

const Operations = preload("res://content/frontier/operations.gd")
const Arts = preload("res://skills/arts.gd")
const Roster = preload("res://progression/roster.gd")
const Chapters = preload("res://content/chapters.gd")
const Maps = preload("res://core/contracts/campaign_maps.gd")
const Memory = preload("res://memory/chronicle.gd")
const Growth = preload("res://progression/growth.gd")
const Company = preload("res://campaign/company.gd")
const Frontier = preload("res://core/contracts/frontier.gd")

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


func begin(index: int, previous: Array, rng: RandomNumberGenerator) -> Array:
    if index == 0:
        company.reset()
    elif not at_camp:
        company.commit_party(chapter,previous)
    at_camp = false
    chapter = index
    data = scenario()
    if chapter == 0:
        rng.randomize()
        seed_value = rng.seed
        flags = {}
    var army := Growth.carry([] if index in Frontier.SPECIAL else company.party(), data.army)
    for u: Dictionary in army:
        if index in Frontier.SPECIAL and u.team == 0:
            u.temporary = true
        u.acted = false
    average = Growth.prepare(army)
    if chapter >= 2:
        Arts.prepare(army,chapter)
        Arts.reset_phase(army,0)
    book.reset()
    initial = {}
    initial = snapshot(army,1,rng.state)
    if chapter >= 2:
        initial.enter = true
    return army


func scenario() -> Dictionary:
    if chapter < 2:
        return Chapters.chapter(chapter)
    return Operations.chapter(chapter,company.party(),flags,make_unit)


func make_unit(id: int, pos: Vector2i) -> Dictionary:
    var unit := Roster.make(id,pos)
    if id == 7 and chapter >= 3:
        while unit.level < 3:
            unit.level += 1
            Growth._grow(unit,seed_value,{})
    return unit


func settle(army: Array) -> void:
    company.commit_party(chapter,army)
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
    if not initial.is_empty():
        saved.initial = initial
    return saved


func apply(saved: Dictionary, rng: RandomNumberGenerator) -> void:
    chapter = saved.chapter
    at_camp = saved.get("at_camp",false)
    initial = saved.get("initial",saved).duplicate(true)
    flags = saved.flags.duplicate(true)
    company.restore(saved.get("company",{}))
    # 重新生成说明与地形，保留存档中的招募和分歧原值。
    data = Chapters.chapter(chapter) if chapter < 2 else Operations.chapter(chapter,company.party(),flags.duplicate(true),make_unit)
    average = saved.average
    seed_value = saved.seed_value
    rng.seed = seed_value
    rng.state = saved.rng_state
    report = ""


func markers() -> Dictionary:
    if chapter >= 2:
        return Operations.markers(chapter,flags)
    var labels: Dictionary = data.get("markers",{}).duplicate()
    if flags.get("civilian_saved",false) and chapter == 0:
        labels.erase(Maps.CIVILIAN)
    if flags.get("bruno_recruited",false):
        labels.erase(Maps.FORGE)
    if flags.get("lia_recruited",false):
        labels.erase(Maps.HUT)
    return labels


func grant(a: Dictionary, d: Dictionary, events: Array) -> void:
    var ally := a if a.team == 0 else d
    var foe := d if a.team == 0 else a
    var damage := 0
    for event: Dictionary in events:
        if event.source == ally.id:
            damage += event.damage
    var lethal: bool = foe.hp <= 0 and not events.is_empty() and events.back().source == ally.id
    var result := Growth.award(ally,foe,damage,lethal,average,seed_value)
    if result.gain > 0:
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
