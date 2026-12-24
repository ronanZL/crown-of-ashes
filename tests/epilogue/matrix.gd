extends SceneTree

const Book = preload("res://epilogue/book.gd")
const Tales = preload("res://epilogue/tales.gd")
const Cycle = preload("res://epilogue/cycle.gd")
var checks := 0
var failures := 0


func check(ok: bool, name: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error(name)


func roster(ids: Array) -> Dictionary:
    var team := {}
    for id: int in ids:
        team[id] = {"id":id,"role":"近卫","level":24,"kills":4,"hp":30,"joined_chapter":1}
    return team


func pair(a: int,b: int,rank: String,path: String="") -> Dictionary:
    return {"a":a,"b":b,"rank":rank,"path":path}


func find(book: Dictionary, group: String, id: int=-1) -> Array:
    return book.entries.filter(func(item: Dictionary) -> bool:
        return item.group==group and (id==-1 or id in item.ids))


func stories() -> void:
    var writer := Book.new()
    check(Tales.PEOPLE.size()==34 and Tales.PAIRS.size()==118,"catalog")
    var caps := {"S":0,"A★":0,"A":0}
    for k: int in Tales.PAIRS:
        var cap: String = Tales.PAIRS[k][0]
        caps[cap] += 1
        var a := floori(k/100.0)
        var b := k%100
        check(a<b and a>0 and b<=34,"canonical pair")
        var team := roster([1,a,b])
        for route: String in ["A","B","C","S"]:
            var opts := {"route":route}
            var report := writer.build(team,{"ending_pairs":[pair(a,b,cap),pair(b,a,cap)]},opts)
            var category := "相守" if cap=="S" else "羁绊"
            var pages := find(report,category)
            var both: bool = cap!="A" and not (route=="B" and 18 in [a,b])
            check(pages.size()==int(both),"pair %d %s" % [k,route])
            if both:
                check(pages[0].text.contains(Tales.PAIRS[k][2]) and pages[0].ids==[a,b],"unique text")
                if cap=="S" and (Tales.PEOPLE[a][1]<18 or Tales.PEOPLE[b][1]<18):
                    check(pages[0].text.contains("都成年"),"deferred wedding")
            var friends := writer.build(team,{"ending_pairs":[pair(b,a,"A★","friend")]},opts)
            check(find(friends,"羁绊").size()==int(both) and find(friends,"相守").is_empty(),"friendship")
            var romance := writer.build(team,{"ending_pairs":[pair(a,b,"S","romance")]},opts)
            check(find(romance,"相守").size()==int(cap=="S"),"romance cap")
            opts["dead_%02d" % b] = true
            var loss := writer.build(team,{"ending_pairs":[pair(a,b,cap)]},opts)
            check(find(loss,category).is_empty() and find(loss,"悼念",b).size()==1,"no posthumous couple")
    check(caps=={"S":34,"A★":43,"A":41},"caps")
    for route: String in ["A","B","C","S"]:
        for omit: int in [22,23]:
            var ids := range(1,35)
            ids.erase(omit)
            var team := roster(ids)
            var copy := team.duplicate(true)
            var decisions := {"route":route}
            for id: int in ids:
                decisions["personal_%02d" % id] = true
            var book := writer.build(team,{},decisions)
            check(book.counts.total==33 and book.counts.tasks==33 and team==copy,"roster integrity")
            check(book.entries.size()==34 and book.entries[0].title==Book.WORLD[route][0],"route "+route)
            check(not str(book.entries).contains(Tales.PEOPLE[omit][0]),"no opposite path")
            for id: int in ids:
                var category := "主角" if id==1 else "行迹"
                if id==18 and route=="B":
                    category = "离散"
                var own := find(book,category,id)
                check(own.size()==1,"solo %d" % id)
                if category!="离散":
                    check(own[0].text.contains(Tales.PEOPLE[id][2]),"personal quest")
    var small := writer.build(roster(range(1,9)),{},{"route":"S"})
    check(small.counts.total==8 and not str(small.entries).contains("伊芙"),"small S without hidden")


func consequences() -> void:
    var team := roster([1,2,3,4,5,18,20,24,25,31])
    var camp := {"ending_pairs":[pair(3,1,"S"),pair(1,2,"A★"),pair(3,2,"A★"),pair(3,31,"A★"),pair(25,24,"A★")]}
    var writer := Book.new()
    var b := writer.build(team,camp,{"route":"B","roland_sacrificed":true,"lisette_fate":"exile"})
    check(find(b,"相守")[0].text.contains("遗信") and not find(b,"相守")[0].text.contains("理好衣领"),"Roland letter")
    check(find(b,"悼念",2)[0].text.contains("艾琳娜留言") and find(b,"悼念",2)[0].text.contains("王都档案区"),"memorial")
    check(find(b,"离散",18)[0].label=="流放","exile")
    check(find(b,"羁绊",3).size()==1 and find(b,"羁绊",2).size()==0,"concurrent A star")
    b = writer.build(team,camp,{"route":"B","dead_18":true,"kept_emergency_power":true})
    check(b.entries[0].text.contains("另推代表") and b.states[2]=="rebel","B succession")
    b = writer.build(team,camp,{"route":"B","lisette_fate":"prison","kept_emergency_power":true,"purge_stopped":true})
    check(b.states[2]=="retired" and b.states[18]=="prison","retire and prison")
    b = writer.build(team,camp,{"route":"C","dead_03":true,"injured_04":true,"left_20":true,"missing_25":true})
    check(b.counts.hurt==1 and b.counts.lost==1 and b.counts.away==2,"casualty totals")
    check(find(b,"悼念",3)[0].text.contains("艾德里安留言") and find(b,"悼念",25).is_empty(),"S over kin")
    check(find(b,"悼念",3)[0].text.contains("白蔷薇银戒"),"keepsake")
    check(find(b,"主角")[0].text.contains("空椅"),"missing partner")
    b = writer.build(team,camp,{"dead_03":true,"mourned_03":true})
    check(find(b,"主角")[0].text.contains("最后一封信"),"mourning")
    b = writer.build(team,{"ending_pairs":[pair(4,5,"S"),pair(5,31,"S")]},{"dead_04":true})
    check(find(b,"相守").is_empty(),"no repartner")
    b = writer.build(team,{"ending_pairs":[pair(4,5,"S")]},{"dead_04":true,"dead_05":true})
    check(str(b.entries).count("合并展出")==1,"merged tokens")
    b = writer.build(team,camp,{"enemy_03":true})
    check(find(b,"相守").is_empty() and find(b,"遗憾",3).size()>0,"political conflict")
    b = writer.build(team,{"ending_pairs":[pair(3,1,"S","unmarried")]},{})
    check(not find(b,"相守")[0].text.contains("婚礼"),"unmarried")
    b = writer.build(team,camp,{"route":"S","broken_01_03":true})
    check(find(b,"相守").is_empty() and find(b,"羁绊",3).size()==2,"broken S")
    var sparse := writer.build({1:{}},{"ending_pairs":[pair(1,19,"S")]},{"joined_03":true,"dead_28":true,"refused_28":true})
    check(sparse.states[3]=="missing" and not sparse.states.has(28) and find(sparse,"相守").is_empty(),"unseen and missing")


func cycles() -> void:
    var camp := {"clear_id":"campaign-42","gold":9000,"inventory":{"sword":4},"order":[1,3],
        "legacy":{"points":2,"stories":["intro"],"gold":120,"flags":{"dead_02":true}},
        "unlocks":{"stories":["intro","last"],"music":["title"],"supports":["1-3-C"],"lore":["tower"],"claims":["cheat"]}}
    var before := camp.duplicate(true)
    var b := Book.new().build(roster([1,3]),camp,{"route":"S","dead_02":true})
    var legacy := Cycle.collect(b,camp)
    check(legacy.points==5 and legacy.claims==["campaign-42"] and legacy.stories==["intro","last"],"reward once")
    check(legacy.music==["title"] and legacy.epilogues==["S"] and legacy.supports==["1-3-C"] and legacy.lore==["tower"],"whitelist")
    check(camp==before and not legacy.has("gold") and not legacy.has("flags"),"no mutation")
    var data := Cycle.prepare(legacy,["gold","experience","gold"])
    check(data.legacy.points==2 and data.bonuses=={"start_gold_bonus":500,"xp_percent":125},"spend")
    check(data.size()==2 and legacy.points==5,"payload")
    camp.legacy = bytes_to_var(var_to_bytes(data.legacy))
    var repeat := Cycle.collect(b,camp)
    check(repeat==camp.legacy and repeat.pages.size()==b.entries.size(),"reload")
    check(Cycle.prepare(repeat,["gold","experience"]).is_empty(),"no overdraft")
    check(Cycle.prepare(repeat,[]).bonuses.is_empty(),"optional")
    camp.clear_id = "campaign-43"
    var next := Cycle.collect(Book.new().build(roster([1]),{},{"route":"A"}),camp)
    check(next.points==5 and next.epilogues==["S","A"],"next campaign")


func _initialize() -> void:
    stories()
    consequences()
    cycles()
    print("epilogue matrix ",checks," checks, failures ",failures)
    quit(int(failures>0))
