# godot --headless --path game --script ../tests/chapters/test_chapters.gd
extends SceneTree

const Chapters := preload("res://content/chapters.gd")
const Maps := preload("res://core/contracts/campaign_maps.gd")
const Trial := preload("res://core/contracts/trial.gd")
const Board := preload("res://battle/map/board.gd")

var failures := 0
var checks := 0


func _init() -> void:
    _deployment(0, Maps.PALACE, [Maps.EXIT, Maps.CIVILIAN])
    _deployment(1, Maps.VILLAGE, [Maps.FORGE, Maps.HUT, Maps.HOME])
    _palace()
    _visits()
    _village()
    print("chapters: %d checks, %d failures" % [checks, failures])
    quit(int(failures > 0))


func _check(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error(label)


func _fields(actor: Dictionary) -> void:
    var sample: Dictionary = Trial.roster()[0]
    sample.merge({"level": 1, "xp": 0, "mag": 0, "res": 0, "rank": "normal"})
    for key: String in sample:
        _check(typeof(actor.get(key)) == typeof(sample[key]), "%s 缺少字段或类型错误 %s" % [actor.name, key])
    _check(actor.rank in ["normal", "elite", "boss"] and actor.max_hp == actor.hp, actor.name)


func _deployment(index: int, rows: Array, sites: Array) -> void:
    var data := Chapters.chapter(index)
    _check(data.rows == rows and data.markers.size() == sites.size(), "地图及地标")
    _check(not data.title.is_empty() and not data.objective.is_empty(), "章节说明")
    for scene: Array in [data.intro, data.outro]:
        _check(not scene.is_empty(), "缺对白")
        for line: Dictionary in scene:
            _check(not line.speaker.is_empty() and line.text.length() in range(1, 47), line.text)
    var army: Array = data.army
    var occupied := {}
    _check(army.size() > 3, "缺敌人")
    for i in army.size():
        var actor: Dictionary = army[i]
        _fields(actor)
        _check(actor.id == (i + 1 if i < 3 else i + 98) and actor.team == int(i >= 3), "部署顺序")
        var p: Vector2i = actor.pos
        _check(Rect2i(0, 0, rows[0].length(), rows.size()).has_point(p)
            and rows[p.y][p.x] not in ["r", "#"] and not occupied.has(p) and p not in sites, "站位 %s" % p)
        occupied[p] = true
        if actor.team == 0:
            for site: Vector2i in sites:
                _check(not data.markers[site].is_empty() and not Board.path_to(actor, site, army, rows).is_empty(),
                    "%s 无法到达 %s" % [actor.name, site])
        elif index == 1:
            _check(not Board.path_to(actor, Maps.HOME, army, rows).is_empty(), "山贼到达民居")
    var baseline := data.duplicate(true)
    data.rows[0] = ""
    data.army[0].hp = 0
    data.intro[0].text = ""
    data.outro.clear()
    data.markers.clear()
    _check(Chapters.chapter(index) == baseline, "再次开局应完全独立")


func _act(index: int, actor: Dictionary, army: Array, flags: Dictionary) -> Dictionary:
    var before := army.duplicate(true)
    var event := Chapters.after_action(index, actor, army, flags)
    _check(before == army, "事件改写了阵容")
    _check(event.result in ["", "victory", "defeat"] and event.message is String and event.recruit is Dictionary, "事件字段")
    for value: Variant in flags.values():
        _check(value is bool, "进度只使用布尔值")
    return event


func _palace() -> void:
    var army: Array = Chapters.chapter(0).army
    var flags := {}
    var prince: Dictionary = army[0]
    var knight: Dictionary = army[1]
    _check(Maps.CIVILIAN in Board.reachable(knight, army, Maps.PALACE), "首回合可救民")
    army[3].pos = Maps.CIVILIAN
    _act(0, army[3], army, flags)
    _check(flags.is_empty(), "敌人不能救民")
    for actor: Dictionary in army.slice(3):
        actor.hp = 0
    knight.pos = Maps.CIVILIAN
    var saved := _act(0, knight, army, flags)
    _check(saved.result == "" and flags.civilian_saved and not saved.message.is_empty(), "救民且全灭不撤离")
    _check(_act(0, knight, army, flags).message == "", "重复救民")
    knight.pos = Maps.EXIT
    _check(_act(0, knight, army, flags).result == "", "队友不能单独撤离")
    knight.pos = Maps.CIVILIAN
    prince.pos = Maps.EXIT
    _check(_act(0, knight, army, flags).result == "", "必须由王子提交行动")
    _check(_act(0, prince, army, flags).result == "victory", "全队撤离")
    prince.hp = 0
    _check(_act(0, prince, army, flags).result == "defeat", "撤离时王子阵亡")
    army = Chapters.chapter(0).army
    army[0].pos = Maps.EXIT
    _check(_act(0, army[0], army, {}).result == "victory", "可直接撤离")


func _visits() -> void:
    var army: Array = Chapters.chapter(1).army
    var flags := {}
    var visitor: Dictionary = army[2]
    for site: Vector2i in [Maps.FORGE, Maps.HUT]:
        var forge := site == Maps.FORGE
        var guard: Dictionary = army[3]
        guard.pos = site
        _check(_act(1, guard, army, flags).recruit.is_empty(), "敌军不得招募")
        guard.pos = site + Vector2i.UP
        visitor.pos = site
        var initial := flags.duplicate()
        var join := _act(1, visitor, army, flags)
        var recruit: Dictionary = join.recruit
        _fields(recruit)
        _check(recruit.id == (4 if forge else 5) and recruit.sprite == ("bruno" if forge else "lia")
            and recruit.kind == ("axe" if forge else "bow") and recruit.team == 0 and recruit.acted, "招募身份和行动")
        _check(recruit.pos == site + Vector2i.RIGHT and not join.message.is_empty(), "跳过已占落点")
        _check(_act(1, visitor, army, initial).recruit == recruit, "回溯重放")
        _check(_act(1, visitor, army, flags).recruit.is_empty(), "追加前禁止重复")
        army.append(recruit)
        recruit.hp = 0
        _check(_act(1, visitor, army, {}).recruit.is_empty(), "阵亡不得重复招募")
    army = Chapters.chapter(1).army
    army[0].pos = Maps.FORGE
    var i := 1
    for direction: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
        army[i].pos = Maps.FORGE + direction
        i += 1
    var fallback: Dictionary = _act(1, army[0], army, {}).recruit
    _check(fallback.pos == Maps.FORGE + Vector2i.UP + Vector2i.RIGHT, "四邻被占且北侧隔墙")


func _village() -> void:
    var army: Array = Chapters.chapter(1).army
    var flags := {}
    army[0].pos = Maps.HOME
    _check(_act(1, army[0], army, flags).result == "", "蓝方守住民居")
    army[0].pos = Maps.HUT
    army[3].pos = Maps.HOME
    _check(_act(1, army[3], army, flags).result == "defeat", "敌军占领")
    for actor: Dictionary in army.slice(3):
        actor.hp = 0
    _check(_act(1, army[3], army, flags).result == "victory", "末敌被反击击倒不能占领")
    var win := _act(1, army[0], army, flags)
    _check(win.result == "victory" and win.recruit.id == 5, "招募同时击倒末敌")
    army[0].hp = 0
    army[1].pos = Maps.FORGE
    _check(_act(1, army[1], army, flags).result == "defeat" and not flags.has("bruno_recruited"), "败亡优先于全灭和招募")
    army[3].hp = 1
    _check(_act(1, army[3], army, flags).message.contains("艾德里安"), "败亡优先于失守")
