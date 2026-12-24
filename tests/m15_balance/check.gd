extends "../integration/full_run.gd"

const Ledger = preload("res://camp/ledger.gd")
const Desk = preload("res://camp/career_desk.gd")
const CORE := [1,2,3,4,5,6]
var strategy: String
var total_turns: int
var changes: Array[String]
var totals: Dictionary
var previous_gold: int


func run() -> void:
    var only := ""
    for arg: String in OS.get_cmdline_user_args():
        if arg.begins_with("--policy="):
            only = arg.trim_prefix("--policy=")
    for policy: String in ["focus","spread","invest"]:
        if only != "" and only != policy:
            continue
        strategy = policy
        total_turns = 0
        previous_gold = 1500
        changes = []
        totals = {"train":0,"repair":0,"forge":0,"spent":0,"xp":0,"inspected":0,"kit":0}
        await super.run()
        if failed:
            break
    if strategy.is_empty():
        push_error("未知养成策略 "+only)
        failed = true
    super.finish_suite("M15_BALANCE_OK")


# 父套件走完一路后保留进程，由外层统一清理独立存档目录。
func finish_suite(_marker: String) -> void:
    if not failed:
        check(totals.forge > 0 and totals.train > 0,"缺少养成样本")
        if strategy == "invest":
            check(totals.inspected > 0 and totals.kit > 0 and not changes.is_empty(),"缺少检修或职业样本")
    print("BALANCE_RESULT ",strategy," ",game.mode," T",total_turns," ",totals," ",changes)


func record(ch: int) -> void:
    super.record(ch)
    if failed:
        return
    total_turns += game.turn
    if ch == 0 or ch == 19:
        return
    var ledger: Ledger = game.hub.ledger
    var c := ledger.camp
    var before: int = c.gold
    var salary: int = Ledger.INCOME[ch]
    if 16 in c.get("deployed",c.order):
        salary = floori(salary*1.05)
    check(c.settled == ch and before-previous_gold >= salary,"军饷入账")
    var log_entries: Array[String] = []
    # 历史视角不部署本队，留到下一次当代出击前统一整备。
    if ch >= 4 and (ch not in [6,9] or "--before-history" in OS.get_cmdline_user_args()):
        var ids: Array[int] = []
        for id: int in CORE:
            if id in c.order:
                ids.append(id)
        train_pairs(ledger,ids,log_entries)
        if strategy == "invest":
            if ch == 4:
                check(ledger.trade("kit",true) and ledger.pack_item(2,"kit"),"购入并携带修理包")
                log_entries.append("修理包→2")
            careers(ledger,ids,log_entries)
            for id: int in ids:
                totals.inspected += 1
                if ledger.smith(id,false):
                    totals.repair += 1
                    log_entries.append("修%d" % id)
        for rank in range(1,ledger.forge_cap()+1):
            for id: int in ids:
                if strategy == "focus" and id != 2:
                    continue
                if ledger.members[id].forge < rank and ledger.smith(id,true):
                    totals.forge += 1
                    log_entries.append("锻%d+%d" % [id,rank])
    var levels := {}
    for id: int in CORE:
        if id in c.order:
            levels[id] = ledger.members[id].level
    totals.spent += before-c.gold
    check(c.gold >= 0 and c.ore >= 0 and c.rare >= 0 and c.ap >= 0,"资源透支")
    print("NODE ",strategy," ",ch," 军饷 ",salary," 净入 ",before-previous_gold," 支出 ",before-c.gold,
        " 余金矿稀整备 ",[c.gold,c.ore,c.rare,c.ap]," 证 ",c.inventory.get("promotion",0),
        " 等级 ",levels," ",log_entries)
    previous_gold = c.gold


# 不改变既定移动和攻击，只用原本待机的行动维修。
func move(index: int, cell: Vector2i, target := Match.NONE) -> void:
    if failed:
        return
    var u: Dictionary = game.army[index]
    if strategy == "invest" and target == Match.NONE and u.id == 2 and game.campaign.chapter >= 5:
        for i in u.get("bag",[]).size():
            if u.bag[i].get("supply","") != "kit" or u.durability >= u.max_durability:
                continue
            var prior: int = u.durability
            tap(u.pos)
            if u.pos != cell:
                tap(cell)
            button("bag")
            button("answer_bag%d" % i)
            check(u.durability > prior,"战场维修")
            totals.kit += 1
            print("KIT ",game.campaign.chapter," T",game.turn," ",prior,"→",u.durability)
            return
    super.move(index,cell,target)


func train_pairs(ledger: Ledger, ids: Array[int], entries: Array[String]) -> void:
    var queue := ids.duplicate()
    if strategy == "invest":
        queue.sort_custom(func(a: int,b: int) -> bool:
            return ledger.members[a].level < ledger.members[b].level)
    for i in queue.size():
        var a: int = queue[i]
        for j in range(i+1,queue.size()):
            var b: int = queue[j]
            if strategy == "focus" and 2 not in [a,b]:
                continue
            if strategy == "spread" and (i%2 != 0 or j != i+1):
                continue
            var u: Dictionary = ledger.members[a]
            var v: Dictionary = ledger.members[b]
            var prior: int = (u.level+v.level)*100+u.xp+v.xp
            if ledger.activity(a,b,"train"):
                totals.train += 1
                totals.xp += (u.level+v.level)*100+u.xp+v.xp-prior
                entries.append("训%d/%d" % [a,b])


func careers(ledger: Ledger, ids: Array[int], entries: Array[String]) -> void:
    var ch := ledger.cleared
    var c := ledger.camp
    if ch < 7:
        return
    for id: int in ids:
        var u: Dictionary = ledger.members[id]
        if u.level < 10:
            continue
        for row: Dictionary in Desk.options(u,c,ch+1):
            if row.certificate not in ["王权之证","晋升之证"] or row.reason != "":
                continue
            change_role(ledger,u,row,entries)
            break
    if ch == 8 and 5 in ids and ledger.trade("transfer",true):
        for row: Dictionary in Desk.options(ledger.members[5],c,ch+1):
            if row.certificate == "转业之证" and row.reason == "":
                change_role(ledger,ledger.members[5],row,entries)
                break


func change_role(ledger: Ledger, u: Dictionary, row: Dictionary, entries: Array[String]) -> void:
    var desc := "%d章后 %d Lv%d %s→%s" % [ledger.cleared,u.id,u.level,u.role,row.id]
    var result := Desk.change(u,ledger.camp,ledger.cleared+1,row.id)
    check(result.ok and u.role == row.id,"换职 "+desc)
    if result.ok:
        entries.append(desc)
        changes.append(desc)
