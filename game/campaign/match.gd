extends Node

const Trial = preload("res://core/contracts/trial.gd")
const AI = preload("res://ai/tactics.gd")
const Duel = preload("res://battle/duel/duel.gd")
const NONE := Vector2i(-1, -1)

var board_script: Script
var combat: Script
var board: Node2D
var hud: Control
var rng := RandomNumberGenerator.new()
var army: Array = []
var mode := "menu"
var team := 0
var turn := 1
var selected: Dictionary = {}
var target: Dictionary = {}
var preview: Dictionary = {}
var moves: Array = []
var attacks: Array = []
var path: Array = []
var danger: Array = []
var origin := NONE
var hover_cell := NONE
var fast := false
var cinematic := true
var duel := Duel.new()
var hidden_ids: Array = []
var threat := false
var instant := false
var message := ""
var previous := ""
var confirmation := ""


func setup(field: Script, rules: Script, interface: Script, art: RefCounted) -> void:
    board_script = field
    combat = rules
    board = field.new()
    board.position = Vector2(32, 36)
    board.scale = Vector2.ONE * 1.6875
    board.visible = false
    add_child(board)
    board.call("set_art", art)
    board.connect("cell_pressed", press)
    board.connect("cell_hovered", hover)
    hud = interface.new()
    add_child(hud)
    hud.connect("action", request)
    add_child(duel)
    duel.sidebar = hud
    refresh()


func at(cell: Vector2i) -> Dictionary:
    for u: Dictionary in army:
        if u.hp > 0 and u.pos == cell:
            return u
    return {}


func refresh() -> void:
    var view := {
        "mode": mode, "units": army, "rows": Trial.ROWS, "team": team, "turn": turn,
        "confirmation": confirmation,
        "cinematic": cinematic, "hidden_ids": hidden_ids, "reduced": duel.reduced,
        "selected": selected, "target": target, "preview": preview, "moves": moves,
        "hover": at(hover_cell), "hover_cell": hover_cell, "attacks": attacks,
        "danger": danger if threat and team == 0 and mode != "busy" else [],
        "message": message, "path": path, "fast": fast, "threat": threat,
    }
    board.visible = mode != "menu"
    if board.visible:
        board.call("refresh", view)
    hud.call("refresh", view)


func clear_selection() -> void:
    selected = {}
    target = {}
    preview = {}
    moves = []
    path = []
    attacks = []
    origin = NONE
    hover_cell = NONE


func start() -> void:
    army = Trial.roster()
    rng.randomize()
    turn = 1
    team = 0
    for u: Dictionary in army:
        u.acted = false
    ready_for_input("试试让艾琳娜沿上方道路接近斧兵。")


func ready_for_input(hint: String) -> void:
    mode = "idle"
    message = hint
    clear_selection()
    danger = AI.threat(army, Trial.ROWS, board_script) if threat else []
    refresh()


func hover(cell: Vector2i) -> void:
    if not confirmation.is_empty() or mode not in ["idle", "selected", "moved"] or cell == hover_cell:
        return
    hover_cell = cell
    path = []
    if mode == "selected" and cell in moves and cell != origin:
        path = board_script.path_to(selected, cell, army, Trial.ROWS)
    refresh()


func select(u: Dictionary) -> void:
    clear_selection()
    mode = "selected"
    selected = u
    origin = u.pos
    moves = board_script.reachable(u, army, Trial.ROWS)
    attacks = AI.range_cells(u, Trial.ROWS)
    message = "%s  ·  右键 / Esc / B 取消选择" % u.name
    refresh()


func press(cell: Vector2i) -> void:
    if not confirmation.is_empty() or team != 0 or mode not in ["idle", "selected", "moved"]:
        return
    var unit := at(cell)
    if not unit.is_empty() and unit.team == 0 and not unit.acted and mode != "moved":
        select(unit)
        return
    if not selected.is_empty() and not unit.is_empty() and unit.team == 1 and cell in attacks:
        preview = combat.preview(selected, unit, Trial.ROWS)
        if not preview.is_empty():
            previous = mode
            mode = "preview"
            target = unit
            path = []
            message = "右键 / Esc / B 返回上一步。"
            refresh()
        return
    if mode == "selected" and cell in moves and unit.is_empty():
        moves = []
        attacks = []
        path = []
        mode = "busy"
        message = "移动中…"
        await travel(selected, cell)
        mode = "moved"
        hover_cell = NONE
        attacks = AI.range_cells(selected, Trial.ROWS)
        message = "右键 / Esc / B 可撤销移动。"
    elif not unit.is_empty() and unit.team == 1:
        hover_cell = cell
        message = "选择蓝方角色后接近敌军。" if selected.is_empty() else "敌军不在武器射程内。"
    elif mode == "idle":
        message = "本回合已行动。" if not unit.is_empty() else "请选择尚未行动的蓝方角色。"
    refresh()


func request(key: String) -> void:
    if not confirmation.is_empty():
        var pending := confirmation
        confirmation = ""
        if key == "confirm":
            action(pending)
        else:
            refresh()
        return
    if key in ["end_turn", "menu"] and mode in ["idle", "selected", "moved", "preview"]:
        confirmation = key
        refresh()
    else:
        action(key)


func action(key: String) -> void:
    if duel.visible:
        return
    if key.begins_with("demo_") and mode == "menu":
        showcase(key.trim_prefix("demo_"))
        return
    if key == "reduced":
        duel.reduced = not duel.reduced
    elif key == "speed":
        fast = not fast
    elif key == "cinematic":
        cinematic = not cinematic
    elif key == "threat":
        threat = not threat
        danger = AI.threat(army, Trial.ROWS, board_script) if threat and not army.is_empty() else []
    elif key == "quit":
        get_tree().quit()
        return
    elif mode == "busy":
        return
    elif key == "menu":
        clear_selection()
        mode = "menu"
        army = []
        message = ""
    elif key in ["start", "retry"] and mode in ["menu", "victory", "defeat"]:
        start()
        return
    elif key == "cancel":
        match mode:
            "preview":
                target = {}
                preview = {}
                mode = previous
                message = "选择目标或待机。"
            "moved":
                selected.pos = origin
                select(selected)
                return
            "selected":
                ready_for_input("选择蓝方角色。")
                return
    elif key == "end_turn" and mode in ["idle", "selected", "moved"]:
        if mode == "moved":
            selected.pos = origin
        await enemy_phase()
        return
    elif key == "wait" and mode in ["selected", "moved"]:
        await finish_unit()
        return
    elif key == "attack" and mode == "preview":
        mode = "busy"
        preview = {}
        moves = []
        attacks = []
        await fight(selected, target)
        await finish_unit()
        return
    refresh()


func showcase(kind: String) -> void:
    # 试映借用独立阵容与示例记录，不读取战局随机流。
    var actors := Trial.roster()
    var source: Dictionary = actors[{"sword":0,"lance":2,"axe":3,"bow":5,"fist":6}[kind]]
    if kind == "fist":
        source.merge({"sprite":"fist","kind":"fist","name":"演武拳师","weapon":"铜拳套"},true)
    var victim: Dictionary = actors[8 if source.team == 0 else 1]
    var sample := []
    for critical in [false,true]:
        sample.append({"source":source.id,"target":victim.id,"damage":15 if critical else 5,
            "hit":true,"crit":critical})
    duel.play(board,source,victim,sample,fast,true)


func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("ui_cancel") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT):
        if not confirmation.is_empty():
            request("dismiss")
            get_viewport().set_input_as_handled()
        elif mode in ["selected", "moved", "preview"]:
            action("cancel")
            get_viewport().set_input_as_handled()


func delay(seconds: float) -> void:
    if not instant:
        await get_tree().create_timer(seconds).timeout


func travel(u: Dictionary, dest: Vector2i) -> void:
    var route: Array = board_script.path_to(u, dest, army, Trial.ROWS)
    if route.size() < 2:
        refresh()
        return
    var seconds := minf(0.72, 0.115 * (route.size() - 1)) * (0.4 if fast else 1.0)
    u.pos = dest
    refresh()
    board.call("play_move", u.id, route, 0.0 if instant else seconds)
    await delay(seconds)


func fight(a: Dictionary, d: Dictionary) -> void:
    var events: Array = combat.resolve(a, d, Trial.ROWS, rng)
    var staged := cinematic and not instant and not events.is_empty()
    if staged:
        hidden_ids = [a.id, d.id]
        hover_cell = NONE
        message = "%s 与 %s 交战" % [a.name, d.name]
        refresh()
        await duel.play(board, a, d, events, fast)
        hidden_ids = []
    for event: Dictionary in events:
        var source: Dictionary = a if event.source == a.id else d
        var victim: Dictionary = d if event.target == d.id else a
        victim.hp = maxi(0, victim.hp - event.damage)
        var result := "闪避"
        if event.hit:
            result = ("暴击 " if event.crit else "") + "−%d" % event.damage
        message = "%s → %s  %s" % [source.name, victim.name, result]
        if staged:
            continue
        refresh()
        var seconds := 0.28 if fast else 0.72
        board.call("play_strike", event, 0.0 if instant else seconds)
        await delay(seconds)
    if staged:
        refresh()


func ended() -> bool:
    if army[0].hp <= 0:
        mode = "defeat"
        message = "艾德里安倒下了。"
    elif not army.any(func(u: Dictionary) -> bool: return u.team == 1 and u.hp > 0):
        mode = "victory"
        message = "守军已被击退，渡口安全了。"
    else:
        return false
    clear_selection()
    refresh()
    return true


func finish_unit() -> void:
    selected.acted = true
    if ended():
        return
    if army.any(func(u: Dictionary) -> bool: return u.team == 0 and u.hp > 0 and not u.acted):
        ready_for_input("轮到下一名同伴。")
    else:
        await enemy_phase()


func enemy_phase() -> void:
    clear_selection()
    team = 1
    mode = "busy"
    message = "敌军阶段"
    for u: Dictionary in army:
        if u.team == 1:
            u.acted = false
    refresh()
    await delay(0.25 if fast else 0.65)
    for u: Dictionary in army:
        if u.team != 1 or u.hp <= 0:
            continue
        selected = u
        var decision := AI.choose(u, army, Trial.ROWS, board_script, combat)
        message = "%s 正在行动" % u.name
        await travel(u, decision.dest)
        if not decision.victim.is_empty():
            target = decision.victim
            await fight(u, target)
            target = {}
            if ended():
                return
        u.acted = true
        await delay(0.06 if fast else 0.18)
    team = 0
    turn += 1
    for u: Dictionary in army:
        u.acted = false
    ready_for_input("第 %d 回合 · 我方行动" % turn)
