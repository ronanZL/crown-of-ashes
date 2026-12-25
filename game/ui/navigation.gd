extends Node

const Match = preload("res://campaign/match.gd")
const Hud = preload("res://ui/hud.gd")
const KEYS := {
    KEY_UP: "up", KEY_W: "up", KEY_DOWN: "down", KEY_S: "down",
    KEY_LEFT: "left", KEY_A: "left", KEY_RIGHT: "right", KEY_D: "right",
    KEY_ENTER: "accept", KEY_KP_ENTER: "accept", KEY_ESCAPE: "back",
    KEY_Q: "prev", KEY_SPACE: "next", KEY_TAB: "panel", KEY_X: "wait", KEY_T: "threat", KEY_E: "end_turn"
}
const PAD := {
    JOY_BUTTON_DPAD_UP: "up", JOY_BUTTON_DPAD_DOWN: "down",
    JOY_BUTTON_DPAD_LEFT: "left", JOY_BUTTON_DPAD_RIGHT: "right",
    JOY_BUTTON_A: "accept", JOY_BUTTON_B: "back", JOY_BUTTON_X: "inspect", JOY_BUTTON_BACK:"overview",
    JOY_BUTTON_Y: "threat", JOY_BUTTON_LEFT_SHOULDER: "prev",
    JOY_BUTTON_RIGHT_SHOULDER: "next", JOY_BUTTON_START: "panel"
}
const DIR := {"up": Vector2i.UP, "down": Vector2i.DOWN, "left": Vector2i.LEFT, "right": Vector2i.RIGHT}

var game: Match
var hud: Hud
var pan := Vector2.ZERO
var triggers := [false,false]
var panel := false
var cursor := Match.NONE
var held := ""
var stick_held := false
var delay := 0.0
var repeats := 0
var last_mode := ""
var stick := Vector2.ZERO
var active := false
var state := ""
var boost_held := -1.0
const HOLD_SECONDS := 0.18


func _ready() -> void:
    game = get_parent() as Match
    hud = game.hud as Hud
    game.action_finished.connect(func() -> void:
        next_unit(1)
        if cursor!=Match.NONE:
            game.focus_cell(cursor))
    get_window().focus_exited.connect(release)
    Input.joy_connection_changed.connect(connection_changed)


func connection_changed(_device: int, _connected: bool) -> void:
    release()


func release() -> void:
    boost_held = -1.0
    if game:
        game.rushing = false
        game.duel.boost = false
    held = ""
    stick = Vector2.ZERO
    pan = Vector2.ZERO
    triggers = [false,false]


func _process(delta: float) -> void:
    if game.rushing and game.team==1:
        held = ""
        return
    if game.duel.visible:
        held = ""
        pan = Vector2.ZERO
        if not hud.gallery and not hud.folio.opened:
            state = ""
        if boost_held>=0:
            boost_held += delta
            game.duel.boost = boost_held>=HOLD_SECONDS
        return
    boost_held = -1.0
    if game.outside_hud():
        state = ""
        release()
        return
    if pan.length()>0.25 and can_move_camera() and game.zoom>0:
        game.board.camera_observe(pan.limit_length(),delta)
    if active:
        sync()
    if held != "":
        delay -= delta
        if delay <= 0:
            repeats += 1
            delay = maxf(0.055,0.13-repeats*0.008) if can_move_camera() and not panel else 0.11
            navigate(held)


func can_move_camera() -> bool:
    return game.mode in ["idle","selected","moved"] and game.confirmation=="" and not game.overview and not hud.floating.tray and not game.duel.visible


func _input(event: InputEvent) -> void:
    var rush_key: bool = (event is InputEventKey and event.keycode==KEY_SPACE) or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_RIGHT_SHOULDER)
    if rush_key and game.team==1 and (game.mode=="busy" or game.rushing):
        game.rushing = event.is_pressed()
        game.duel.boost = game.rushing
        if game.rushing and game.director.visible:
            game.director.skip()
        get_viewport().set_input_as_handled()
        return
    if game.director.visible:
        return
    if event is InputEventKey or event is InputEventJoypadButton:
        hud.controls = "pad" if event is InputEventJoypadButton else "keys"
    if event is InputEventScreenTouch:
        hud.controls = "touch"
    if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y,JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]:
        if not can_move_camera():
            pan = Vector2.ZERO
            triggers = [false,false]
            return
        if event.axis in [JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y]:
            pan[0 if event.axis==JOY_AXIS_RIGHT_X else 1] = event.axis_value
        else:
            var index := int(event.axis==JOY_AXIS_TRIGGER_RIGHT)
            if event.axis_value>0.65 and not triggers[index]:
                triggers[index] = true
                var pivot := game.board.to_global(Vector2(cursor)*32+Vector2(16,16)) if cursor!=Match.NONE else Match.BOUNDS.get_center()
                game.zoom_map(1 if index else -1,pivot if Match.BOUNDS.has_point(pivot) else Match.BOUNDS.get_center())
            if event.axis_value<0.25:
                triggers[index] = false
        get_viewport().set_input_as_handled()
        return
    if game.outside_hud():
        state = ""
        release()
        return
    if event is InputEventMouse:
        if event.device!=InputEvent.DEVICE_ID_EMULATION:
            hud.controls = ""
        if game.duel.visible:
            if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and game.duel.SKIP.has_point(event.position):
                game.duel.skip()
            get_viewport().set_input_as_handled()
        elif active:
            release()
            active = false
            state = ""
            panel = false
            if game.weapon_order=="":
                hud.focus_action("")
            hud.queue_redraw()
        return
    var op := ""
    var pad := true
    if event is InputEventKey:
        if event.echo or (event.pressed and (event.alt_pressed or event.ctrl_pressed or event.meta_pressed)):
            return
        pad = false
        op = KEYS.get(event.keycode, "")
    elif event is InputEventJoypadButton:
        op = PAD.get(event.button_index, "")
    elif event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
        stick[event.axis] = event.axis_value
        if stick.length() <= 0.40:
            if stick_held:
                held = ""
            return
        if stick.length() < 0.60:
            return
        if absf(stick.x) > absf(stick.y):
            op = "right" if stick.x > 0 else "left"
        else:
            op = "down" if stick.y > 0 else "up"
        if op == held:
            return
    if op == "":
        return
    get_viewport().set_input_as_handled()
    if game.duel.visible:
        if op=="accept":
            boost_held = 0.0 if event.is_pressed() else -1.0
            game.duel.boost = game.rushing
        elif op=="panel" and event.is_pressed():
            boost_held = -1.0
            game.duel.skip()
        return
    if not event is InputEventJoypadMotion and not event.pressed:
        if op == held:
            held = ""
        return
    if game.mode == "busy":
        return
    if not active:
        cursor = game.hover_cell
    active = true
    hud.controls = "pad" if pad else "keys"
    hud.queue_redraw()
    held = op if op in DIR else ""
    stick_held = event is InputEventJoypadMotion
    repeats = 0
    delay = 0.32
    navigate(op)
    if op=="accept" and game.duel.visible:
        boost_held = 0.0


func next_unit(step: int) -> void:
    var index := game.army.find(game.at(cursor))
    for i in game.army.size():
        index = posmod(index + step, game.army.size())
        var u: Dictionary = game.army[index]
        if u.team == 0 and u.hp > 0 and not u.acted:
            cursor = u.pos
            game.focus_cell(cursor)
            if game.mode == "selected":
                game.select(u)
            game.hover(cursor)
            return


func sync() -> void:
    var page := str(hud.screen_page)+str(game.overview)+game.mode + game.confirmation + str(hud.settings) + str(hud.audio_page) + str(hud.gallery) + str(game.campaign.serial)
    page += str(hud.folio.opened)
    if page == state:
        if game.mode=="dialogue" and hud.focused!="" and hud.focused not in hud.active:
            hud.focus_action("advance")
        return
    state = page
    var from_choice := last_mode=="choice"
    last_mode = game.mode
    panel = false
    var choice := ""
    if game.mode == "busy" or game.outside_hud():
        held = ""
        if game.team == 0 and not game.selected.is_empty():
            cursor = game.selected.pos
    elif game.overview:
        choice = "overview"
    elif game.confirmation != "" or game.mode in ["menu", "victory", "defeat","dialogue","slots","choice","skills"]:
        choice = hud.active.front()
        if game.mode in ["menu","dialogue","slots","defeat"]:
            cursor = Match.NONE
    elif game.mode == "preview":
        cursor = game.selected.pos
        choice = "attack"
    else:
        if game.mode == "idle" and (cursor == Match.NONE or game.at(cursor).get("acted",false)):
            next_unit(1)
        elif game.mode in ["selected", "moved"]:
            cursor = game.selected.pos
            if game.aiming:
                cursor = game.hover_cell
            elif game.mode=="moved" and game.campaign.chapter>=0:
                panel = true
                choice = "strike" if "strike" in hud.active else "wait"
            elif from_choice and "strike" in hud.active:
                panel = true
                choice = "strike"
        game.hover(cursor)
    hud.focus_action(choice)


func point_target() -> void:
    var victim := Match.NONE
    for unit: Dictionary in game.army:
        if unit.team!=1 or unit.hp<=0 or unit.pos not in game.attacks or game.predict(unit,game.pending_weapon).is_empty():
            continue
        if victim!=Match.NONE:
            return
        victim = unit.pos
    if victim!=Match.NONE:
        cursor = victim
        game.focus_cell(cursor)
        game.hover(cursor)


func navigate(op: String) -> void:
    sync()
    if game.mode == "busy":
        return
    if game.mode=="menu" and hud.gallery and op in ["inspect","wait"]:
        game.request("study_motion")
        return
    if game.aiming and game.mode in ["selected","moved"]:
        if op=="back":
            game.request("cancel")
        elif op=="accept":
            game.press(cursor)
        elif op in DIR or op in ["prev","next"]:
            var targets: Array[Vector2i] = game.aim_targets
            if not targets.is_empty():
                var step := -1 if op in ["up","left","prev"] else 1
                cursor = targets[posmod(targets.find(cursor)+step,targets.size())]
                game.focus_cell(cursor)
                game.hover(cursor)
        sync()
        return
    if game.overview:
        if op in ["back","accept","overview","panel"]:
            game.toggle_overview()
            sync()
        return
    if game.mode in ["idle","selected","moved"] and game.confirmation=="":
        if op=="overview" and not hud.floating.tray:
            game.toggle_overview()
            sync()
            return
        if op=="inspect" and not hud.floating.tray:
            if game.mode!="idle" or not game.at(cursor).is_empty():
                game.action("inspect")
                sync()
            return
        if op=="panel" and game.mode=="idle":
            hud.choose("panel")
            panel = hud.floating.tray
            return
        if op=="back" and hud.floating.tray:
            hud.choose("panel")
            panel = false
            return
    if op in ["prev","next"] and game.mode=="skills":
        hud.choose("earlier" if op=="prev" else "later")
        return
    if op == "back":
        if game.confirmation != "":
            game.request("dismiss")
        elif game.mode == "choice" and game.prompt != "":
            game.request("cancel")
        elif game.mode == "skills":
            game.request("close_skills")
        elif game.mode == "slots":
            game.request("close_slots")
        elif game.mode == "dialogue":
            if "reading_resume" in hud.active:
                game.action("reading_resume")
                hud.focus_action("advance")
            else:
                hud.focus_action("skip_lines")
        elif hud.settings or hud.gallery or hud.folio.opened:
            hud.choose("back")
        elif panel and game.mode!="moved":
            panel = false
            hud.focus_action("")
        elif game.mode in ["selected","moved","preview"]:
            game.request("cancel")
    elif op == "panel" and game.mode in ["idle","selected","moved"] and game.confirmation == "":
        panel = not panel
        hud.focus_action(hud.active.front() if panel else "")
    elif game.mode=="preview" and game.confirmation=="" and op in ["left","right","prev","next"] and "weapon_next" in hud.active:
        game.request("weapon_prev" if op in ["left","prev"] else "weapon_next")
    elif game.mode=="preview" and op in ["up","down"]:
        if "assist" in hud.active:
            hud.focus_action("attack" if hud.focused=="assist" else "assist")
    elif hud.focused != "":
        if op in DIR:
            if hud.gallery and hud.arena:
                hud.focus_action(hud.arena.neighbor(hud.active,hud.focused,op))
                return
            var step := -1 if op in ["up","left"] else 1
            if game.mode == "slots" and game.confirmation == "" and op in ["left","right"] and hud.focused != "close_slots":
                var half := 6 if game.campaign.saving else 8
                step = half if hud.active.find(hud.focused) < half else -half
            var index := posmod(hud.active.find(hud.focused) + step, hud.active.size())
            hud.focus_action(hud.active[index])
        elif op == "accept":
            var key := hud.focused
            var aim := key=="art"
            hud.choose(key)
            if aim and game.mode in ["selected","moved"]:
                sync()
                point_target()
            if panel and key in ["cancel","art","panel","route","unpin"]:
                panel = false
                hud.focus_action("")
    elif op in DIR:
        cursor += Vector2i(DIR[op])
        cursor = cursor.clamp(Vector2i.ZERO, Vector2i(game.rows[0].length()-1, game.rows.size()-1))
        game.focus_cell(cursor)
        game.hover(cursor)
    elif op == "accept":
        if game.mode in ["selected","moved"] and cursor==game.selected.pos:
            panel = true
            hud.focus_action(hud.active.front())
        else:
            game.press(cursor)
    elif op in ["prev", "next"] and game.mode in ["idle","selected"]:
        next_unit(-1 if op == "prev" else 1)
    elif game.mode in ["selected","moved","idle"] and not game.confirmation and (op in ["threat","end_turn"] or (op=="wait" and op in hud.active)):
        if op == "wait":
            cursor = game.selected.pos
        game.request(op)
    sync()
