extends RefCounted

const Relations = preload("res://direction/relations.gd")
const STORE = "user://read-scenes-v1.cfg"
const BRANCHES := {0:[1,3],2:[1,6],4:[8,9],11:[1,21],12:[1,25],13:[1,25],14:[1,25],16:[1,25]}
var read := ConfigFile.new()
var loaded := false
var auto := false
var review := -1
var elapsed := 0.0
var disk := false
var known := {}


func key(line: Dictionary) -> String:
    return (str(line.speaker)+"\n"+line.text).sha256_text()


func begin(game, opening: bool) -> void:
    auto = false
    review = -1
    elapsed = 0
    disk = game.sound.path!="" and not game.instant
    if disk and not loaded:
        if FileAccess.file_exists(STORE):
            read.load(STORE)
        loaded = true
    var run = game.campaign
    var lines: Array = (run.data.intro if opening else run.data.outro).duplicate(true)
    if run.chapter>=0 and run.chapter<20 and run.chapter not in [3,7,10,15]:
        var flags: Dictionary = run.flags.duplicate()
        if not opening and run.chapter==0:
            flags.civilian_saved = flags.get("civilian_saved",false)
        var here := {}
        for u: Dictionary in game.army:
            if u.team==0 and u.hp>0 and not u.get("temporary",false):
                here[u.id] = true
        var moments := []
        if not opening and BRANCHES.has(run.chapter):
            var pair: Array = BRANCHES[run.chapter]
            if here.has(pair[0]) and here.has(pair[1]):
                moments = Relations.lines("choice",pair[0],pair[1],flags)
        # 同一周目不重复播报同一组同伴台词。历史关、演练和其他周目互不影响。
        var told: Array = run.flags.get("story_moments",[])
        if not moments.is_empty() and key(moments.front()) in told:
            moments = []
        if moments.is_empty():
            var ids := here.keys()
            var candidates := []
            for a: int in ids:
                for b: int in ids:
                    if a<b and Relations.supports(a,b):
                        candidates.append([a,b])
            for i in candidates.size():
                var pair: Array = candidates[(run.chapter+i)%candidates.size()]
                var next := Relations.lines("before" if opening else "after",pair[0],pair[1],flags)
                if not next.is_empty() and key(next.front()) not in told:
                    moments = next
                    break
        if not moments.is_empty():
            lines.append_array(moments)
            run.flags.story_moments = told + [key(moments.front())]
    run.lines = lines
    known.clear()
    for i in lines.size():
        if read.has_section_key("seen",key(lines[i])):
            known[i] = true


func decorate(v: Dictionary, run) -> void:
    var i: int = run.line if review<0 else review
    v.speech = run.lines[i]
    v.page = "%d / %d"%[i+1,run.lines.size()]
    v.review = review>=0
    v.history = i>0
    v.auto_read = auto
    v.already_read = known.has(run.line)


func tick(game, delta: float) -> void:
    if not auto or review>=0 or not game.get_window().has_focus():
        return
    elapsed += delta
    var run = game.campaign
    if elapsed>=clampf(1.4+run.lines[run.line].text.length()*0.135,2.2,9.0):
        game.action("advance")


# 不把跳过的未读台词记为已读。回看沿用原页，绝不重复发放奖励。
func handle(game, op: String) -> bool:
    var run = game.campaign
    elapsed = 0.0
    match op:
        "reading_auto":
            auto = not auto
        "reading_back":
            auto = false
            review = maxi(0,(run.line if review<0 else review)-1)
        "reading_resume":
            review = -1
        "advance":
            if review>=0:
                review += 1
                if review>=run.line:
                    review = -1
            else:
                read.set_value("seen",key(run.lines[run.line]),true)
                if disk:
                    read.save(STORE)
                return false
        "reading_skip":
            if not known.has(run.line):
                return true
            while run.line+1<run.lines.size() and known.has(run.line+1):
                run.line += 1
            if run.line+1==run.lines.size():
                game.action("advance")
                return true
            run.line += 1
        _:
            return false
    game.refresh()
    return true


func echo(game, kind: String, a: Dictionary, b: Dictionary = {}) -> Array:
    if a.team!=0 or game.campaign.chapter<0 or a.get("temporary",false):
        return []
    for friend: Dictionary in game.army:
        if friend.team!=0 or friend.hp<=0 or friend.id==a.id or (not b.is_empty() and friend.id!=b.id):
            continue
        var token := "%s_%s_%s"%[kind,a.id,friend.id]
        if game.duel.encounter.seen.has(token):
            continue
        var lines := Relations.lines(kind,a.id,friend.id,game.campaign.flags)
        if not lines.is_empty():
            game.duel.encounter.seen[token] = true
            return lines
    return []
