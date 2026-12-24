extends "../integration/campaign.gd"

const Run = Match.Run
const Hearings = preload("res://content/council/hearings.gd")
const Visitors = Match.Visitors
var observed := {}


func record(army: Array, ids: Array, source: String) -> void:
    for id: int in ids:
        var found := false
        for u: Dictionary in army:
            if u.id==id and u.team==0 and u.hp>0 and not u.get("temporary",false):
                check(u.name==Run.Roster.profile(id).name,"身份 %d"%id)
                found = true
        check(found and not observed.has(id),"来源 %s %d"%[source,id])
        observed[id] = source


func run() -> void:
    boot()
    await process_frame
    var make := game.campaign.make_unit
    record(Run.Chapters.chapter(0).army,[1,2,3],"序章")
    record(Run.Operations.chapter(2,[],{},make).army,[6],"第二章")
    var flags := {}
    var army: Array = Run.Operations.chapter(4,[],flags,make).army
    record(army,[8,9],"第四章")
    var prompt := Run.Operations.event(4,"enter",{},army,flags,1,make)
    check(prompt.choices.any(func(row: Dictionary) -> bool: return row.id=="accept"),"应征选项")
    Run.Operations.event(4,"choice",{},army,flags,1,make,"accept")
    record(army,[7],"要塞应征")
    record(Run.March.chapter(5,[],{},make).army,[10],"第五章")
    flags = {}
    army = Run.March.chapter(8,[],flags,make).army
    Run.March.event(8,"enter",{},army,flags,1,make)
    record(army,[13],"白榆城")
    record(Run.Council.chapter(13,[],{},make).army,[18],"王都")
    record(Run.Council.chapter(14,[],{},make).army,[19],"古林")
    var party := {1:make.call(1,Vector2i.ZERO)}
    var ledger := Run.Ledger.new()
    ledger.start(3,party,{}, {},make)
    record(party.values(),[31],"第三章营地")
    flags = {"march_visitors":[16,17,20],"gareth_review":true,"church_proof":true}
    var stock := {"order":[],"journal":[],"seed_value":47}
    var members := {}
    for id: int in [4,5,32,11,33,12,34,14,15,16,17,20]:
        var chapter: int = Visitors.WINDOWS[id][0]
        Visitors.invite(id,chapter,members,stock,flags)
        check(flags.get("joined_%02d"%id,false) and stock.order.count(id)==1,"访客 %d"%id)
        record(members.values(),[id],"%d 章后访客"%chapter)
    flags = {"village_saved":true,"veronica_talk":true,"veronica_score":5,"marshal_fate":"trial",
        "aid_order":true,"captives_housed":true,"capital_inquiry":true}
    for key: String in ["princess","hearing","appoint"]:
        var available := false
        for row: Dictionary in Hearings.actions(13,members,flags,{"tasks":[25]}):
            if row.id==key and row.reason=="":
                available = true
        check(available,"听证 "+key)
        if available:
            Hearings.apply(key,13,members,stock,flags,make)
    record(members.values(),[21,25],"听证")
    # 其余来源由同批 routes 和 branches 主场景胜利结算断言。
    for id in range(1,35):
        check(observed.has(id)==(id not in [22,23,24,26,27,28,29,30]),"来源分工 %d"%id)
    print("SOURCES ",observed)
    finish_suite("M16_sources_OK")
