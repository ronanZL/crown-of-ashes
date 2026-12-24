extends SceneTree

const Commands = preload("res://spells/commands.gd")
const G = Commands.G
const Roster = G.Book.Gear.Careers.Roster
var failures := 0
var checks := 0


class Session:
    extends RefCounted

    var mode := "selected"
    var selected: Dictionary
    var skill_unit: Dictionary
    var message := "原来的提示"
    var art_id := "flare"
    var rows := ["........","........","........","........"]
    var campaign := {"chapter":15,"flags":{},"report":"","company":{"camp":{"gold":600,"inventory":{"reason_text":1}}}}
    var army := []
    var answers := []
    var calls := []
    var order := []
    var snapshot := {}
    var tree: SceneTree
    var invalidate := false
    var change_uses := false

    func ask(title: String,body: String,options: Array) -> String:
        mode = "choice"
        calls.append([title,body,options])
        await tree.process_frame
        mode = "busy"
        if answers.is_empty():
            order.append("unexpected")
            return "return"
        var id: String = answers.pop_front()
        for row: Dictionary in options:
            if row.id==id:
                if id=="confirm" and invalidate:
                    selected.acted = true
                if id=="confirm" and change_uses:
                    selected.battle.grimoire.uses.mend -= 1
                return id
        push_error("no answer %s at %s: %s" % [id,title,options])
        order.append("missing")
        answers.clear()
        return "return"

    func refresh() -> void:
        order.append("refresh")

    func record_action() -> void:
        order.append("record")
        snapshot = {"army":army.duplicate(true),"flags":campaign.flags.duplicate(true)}

    func update_terrain() -> void:
        order.append("terrain")
        rows = G.terrain(rows,campaign.flags.get("spell_field",{}))

    func update_range() -> void:
        order.append("range")

    func finish_unit() -> void:
        order.append("finish")
        await tree.process_frame
        mode = "idle"


func check(ok: bool,label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error(label)


func make(uid: int,answers: Array,mode: String="selected") -> Session:
    var s := Session.new()
    s.tree = self
    s.mode = mode
    s.answers = answers
    var u := Roster.make(uid,Vector2i.ZERO)
    u.level = 35
    u.proficiency = {"reason":400,"staff":250,"light":250}
    if uid==7:
        u.role = "大贤者"
    s.selected = u
    s.army = [u,Roster.make(2,Vector2i.RIGHT)]
    if mode=="skills":
        s.skill_unit = u
    else:
        G.prepare(s.army,15)
    return s


func verify(s: Session) -> void:
    check(s.answers.is_empty() and "unexpected" not in s.order and "missing" not in s.order,"answer flow")
    for call: Array in s.calls:
        var options: Array = call[2]
        check(options.size()<=9 and options.back().id=="return","nine including return")
        var seen := []
        for row: Dictionary in options:
            check(row.id not in seen and row.text!="" and row.impact is String,"option contract")
            seen.append(row.id)


func attacks() -> void:
    var s := make(7,["next","prev","fire"],"moved")
    await Commands.choose(s)
    verify(s)
    check(s.mode=="moved" and G.Book.active(s.selected)=="fire" and s.art_id=="","select")
    check(s.order==["range","refresh"] and not s.selected.acted and s.selected.battle.grimoire.uses.fire==17,"free")
    s = make(7,["next","next","prev","return"])
    var before := s.army.duplicate(true)
    await Commands.choose(s)
    verify(s)
    check(s.mode=="selected" and s.message=="原来的提示" and s.army==before and s.art_id=="flare","cancel")
    s = make(7,["fire","return"])
    s.selected.battle.grimoire.uses.fire = 0
    await Commands.choose(s)
    verify(s)
    check(s.calls[1][1].contains("次数不足") and s.order==["refresh"],"blocked")
    s = make(2,[])
    await Commands.choose(s)
    verify(s)
    check(s.message.contains("没有") and s.mode=="selected","no spells")


func support() -> void:
    var s := make(10,["mend","return"])
    await Commands.choose(s)
    verify(s)
    check(s.calls[1][1].contains("没有符合") and s.snapshot.is_empty(),"no targets")
    s = make(10,["mend","cell_1_0","return","return","return"],"moved")
    s.army[1].hp -= 10
    var before := s.army.duplicate(true)
    await Commands.choose(s)
    verify(s)
    check(s.mode=="moved" and s.army==before and s.snapshot.is_empty(),"preview cancel")
    s = make(10,["mend","cell_1_0","confirm"])
    s.army[1].hp -= 10
    before = s.army.duplicate(true)
    await Commands.choose(s)
    verify(s)
    check(s.calls[2][1].contains("生命") and s.calls[2][2][0].impact.contains("8 → 7"),"heal plan")
    check(s.snapshot.army==before and s.army[1].hp==s.army[1].max_hp and s.selected.battle.grimoire.uses.mend==7,"heal")
    check(s.mode=="idle" and s.order==["record","terrain","refresh","finish"],"finish awaited")
    s = make(10,["mend","cell_1_0","confirm","return"])
    s.invalidate = true
    s.army[1].hp -= 10
    await Commands.choose(s)
    verify(s)
    check(s.snapshot.is_empty() and s.selected.battle.grimoire.uses.mend==8,"stale confirmation")
    s = make(10,["mend","cell_1_0","confirm","return"])
    s.change_uses = true
    s.army[1].hp -= 10
    await Commands.choose(s)
    verify(s)
    check(s.snapshot.is_empty() and s.selected.battle.grimoire.uses.mend==7 and not s.selected.acted,"changed cost")


func travel() -> void:
    var s := make(18,["next","warp_staff","cell_1_0","next","prev","cell_2_0","return",
        "return","return","return"],"moved")
    var before := s.army.duplicate(true)
    await Commands.choose(s)
    verify(s)
    check(s.army==before and s.mode=="moved" and s.order==["refresh"],"landing cancel")
    s = make(18,["next","warp_staff","cell_1_0","next","cell_2_1","confirm"],"moved")
    await Commands.choose(s)
    verify(s)
    check(s.selected.staff.durability==24 and s.army[1].pos==Vector2i(2,1) and s.mode=="idle","warp staff")
    s = make(7,["next","cover","cell_0_1","confirm"])
    await Commands.choose(s)
    verify(s)
    check(s.rows[1][0]=="f" and s.campaign.flags.spell_field.tiles.has(Vector2i.DOWN),"terrain")
    check(not s.snapshot.flags.has("spell_field") and s.selected.acted,"before terrain")


func courses() -> void:
    var s := make(7,["arc","gold"],"skills")
    await Commands.study(s)
    verify(s)
    check(s.mode=="skills" and s.campaign.company.camp.gold==150 and s.skill_unit.spells==["arc"],"discount")
    s.answers = ["arc","return"]
    await Commands.study(s)
    verify(s)
    check(s.campaign.company.camp.gold==150 and s.skill_unit.spells.size()==1,"no repeat")
    s = make(8,["arc","return","return"],"skills")
    await Commands.study(s)
    verify(s)
    check(not s.skill_unit.has("spells") and s.campaign.company.camp.gold==600,"study cancel")
    s.answers = ["arc","gold","arc","book"]
    s.campaign.company.camp.gold = 0
    await Commands.study(s)
    verify(s)
    check(s.skill_unit.spells==["arc"] and s.campaign.company.camp.inventory.reason_text==0,"book fallback")


func _initialize() -> void:
    run.call_deferred()


func run() -> void:
    await attacks()
    await support()
    await travel()
    await courses()
    print("spell commands ",checks," checks, failures ",failures)
    quit(int(failures!=0))
