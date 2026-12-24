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
    JOY_BUTTON_A: "accept", JOY_BUTTON_B: "back", JOY_BUTTON_X: "wait",
    JOY_BUTTON_Y: "threat", JOY_BUTTON_LEFT_SHOULDER: "prev",
    JOY_BUTTON_RIGHT_SHOULDER: "next", JOY_BUTTON_START: "panel"
}
const DIR := {"up": Vector2i.UP, "down": Vector2i.DOWN, "left": Vector2i.LEFT, "right": Vector2i.RIGHT}

var game: Match
var hud: Hud
var panel := false
var cursor := Match.NONE
var held := ""
var stick_held := false
var delay := 0.0
var stick := Vector2.ZERO
var active := false
var state := ""


func _ready() -> void:
    game = get_parent() as Match
    hud = game.hud as Hud
    get_window().focus_exited.connect(release)
    Input.joy_connection_changed.connect(connection_changed)


func connection_changed(_device: int, _connected: bool) -> void:
    release()


func release() -> void:
    held = ""
    stick = Vector2.ZERO


func _process(delta: float) -> void:
    if game.outside_hud() or game.duel.visible:
        if not game.duel.visible or not hud.gallery:
            state = ""
        release()
        return
    if active:
        sync()
    if held != "":
        delay -= delta
        if delay <= 0:
            delay = 0.11
            navigate(held)


func _input(event: InputEvent) -> void:
    if game.outside_hud():
        state = ""
        release()
        return
    if event is InputEventMouse:
        if game.duel.visible:
            if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and game.duel.SKIP.has_point(event.position):
                game.duel.skip()
            get_viewport().set_input_as_handled()
        elif active:
            release()
            active = false
            state = ""
            panel = false
            hud.focus_action("")
            hud.controls = ""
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
    if not event is InputEventJoypadMotion and not event.pressed:
        if op == held:
            held = ""
        return
    if game.mode == "busy" or game.duel.visible:
        if game.duel.visible and op in ["accept", "back", "next"]:
            game.duel.skip()
        return
    if not active:
        cursor = game.hover_cell
    active = true
    hud.controls = "pad" if pad else "keys"
    hud.queue_redraw()
    held = op if op in DIR else ""
    stick_held = event is InputEventJoypadMotion
    delay = 0.32
    navigate(op)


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
    var page := game.mode + game.confirmation + str(hud.settings) + str(hud.audio_page) + str(hud.gallery) + str(game.campaign.serial)
    if page == state:
        return
    state = page
    panel = false
    var choice := ""
    if game.mode == "busy" or game.outside_hud():
        held = ""
        if game.team == 0 and not game.selected.is_empty():
            cursor = game.selected.pos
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
        game.hover(cursor)
    hud.focus_action(choice)


func navigate(op: String) -> void:
    sync()
    if game.mode == "busy":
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
            hud.focus_action("skip_lines")
        elif hud.settings or hud.gallery:
            hud.choose("back")
        elif panel:
            panel = false
            hud.focus_action("")
        elif game.mode in ["selected","moved","preview"]:
            game.request("cancel")
    elif op == "panel" and game.mode in ["idle","selected","moved"] and game.confirmation == "":
        panel = not panel
        hud.focus_action(hud.active.front() if panel else "")
    elif game.mode=="preview" and game.confirmation=="" and op in ["left","right","prev","next"] and "weapon_next" in hud.active:
        game.request("weapon_prev" if op in ["left","prev"] else "weapon_next")
    elif hud.focused != "":
        if op in DIR:
            var step := -1 if op in ["up","left"] else 1
            if game.mode == "slots" and game.confirmation == "" and op in ["left","right"] and hud.focused != "close_slots":
                var half := 6 if game.campaign.saving else 8
                step = half if hud.active.find(hud.focused) < half else -half
            var index := posmod(hud.active.find(hud.focused) + step, hud.active.size())
            hud.focus_action(hud.active[index])
        elif op == "accept":
            var key := hud.focused
            hud.choose(key)
            if panel and key == "cancel":
                panel = false
                hud.focus_action("")
    elif op in DIR:
        cursor += Vector2i(DIR[op])
        cursor = cursor.clamp(Vector2i.ZERO, Vector2i(game.rows[0].length()-1, game.rows.size()-1))
        game.focus_cell(cursor)
        game.hover(cursor)
    elif op == "accept":
        game.press(cursor)
    elif op in ["prev", "next"] and game.mode in ["idle","selected"]:
        next_unit(-1 if op == "prev" else 1)
    elif op in ["threat", "wait", "end_turn"] and op in hud.active:
        if op == "wait":
            cursor = game.selected.pos
        game.request(op)
    sync()
