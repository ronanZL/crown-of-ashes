extends Control

signal closed
signal requested(left: Dictionary, right: Dictionary, events: Array)

const Arena = preload("res://arena/selector.gd")
const ROLES := ["剑士","枪兵","斧兵","弓兵","魔法师","重甲兵","骑剑士","枪骑士","骑斧兵","骑弓兵"]
const KINDS := ["sword","lance","axe","bow","magic","sword","sword","lance","axe","bow"]
const GEAR := ["铁剑","铁枪","铁斧","铁弓","见习法器","钢剑","军刀","骑枪","战斧","短弓"]
const RANKS := ["普通","精锐","队长","首领"]
const SPEEDS := [0.25,0.5,1.0,1.5]
const KEYS := ["hero","mount","weapon","swap","enemy","rank","action","exit",
    "play","speed","pause","prev","next","loop","marks","hide","shot"]
const HOTKEYS := {KEY_ESCAPE:"exit",KEY_SPACE:"pause",KEY_COMMA:"prev",KEY_PERIOD:"next",
    KEY_H:"hide",KEY_F12:"shot",KEY_R:"play",KEY_M:"marks",KEY_L:"loop"}
const PAD := {JOY_BUTTON_B:"exit",JOY_BUTTON_X:"pause",JOY_BUTTON_Y:"hide",
    JOY_BUTTON_LEFT_SHOULDER:"prev",JOY_BUTTON_RIGHT_SHOULDER:"next",JOY_BUTTON_BACK:"shot"}

var duel: Node
var hero := 0
var riding := false
var enemy := 0
var rank_index := 0
var reversed := false
var action := 1
var rate := 2
var looping := true
var playing := false
var previous: Dictionary = {}
var buttons: Dictionary[String,Button] = {}
var info := Label.new()
var notice := ""
var until := 0


func _ready() -> void:
    hide()
    set_process(false)
    set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    var font := SystemFont.new()
    font.font_names = PackedStringArray(["Microsoft YaHei","SimHei"])
    theme = Theme.new()
    theme.default_font = font
    theme.default_font_size = 18
    for i in KEYS.size():
        var button := Button.new()
        var width := 156 if i<8 else 138
        button.position = Vector2(16+i*width,8) if i<8 else Vector2(19+(i-8)*width,662)
        button.size = Vector2(width-4,48)
        button.add_theme_color_override("font_color",Color("fff3d9"))
        for state: String in ["normal","hover","pressed","focus"]:
            var style := StyleBoxFlat.new()
            style.bg_color = Color("16263df7") if state=="normal" else Color("285066")
            if state=="focus": style.draw_center = false
            style.set_border_width_all(2 if state=="focus" else 1)
            style.border_color = Color("ffd686") if state=="focus" else Color("55738b")
            style.set_corner_radius_all(5)
            button.add_theme_stylebox_override(state,style)
        button.pressed.connect(_choose.bind(KEYS[i]))
        buttons[KEYS[i]] = button
        add_child(button)
    info.position = Vector2(19,623)
    info.size = Vector2(1238,35)
    info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    info.add_theme_color_override("font_color",Color("ffd686"))
    var bar := StyleBoxFlat.new()
    bar.bg_color = Color("101b2bf2")
    info.add_theme_stylebox_override("normal",bar)
    add_child(info)


func open(target: Node) -> void:
    if visible: return
    duel = target
    previous.clear()
    for key: String in ["lab_paused","lab_marks","lab_hidden","preview_speed","speed"]:
        if key in duel: previous[key] = duel.get(key)
    duel.lab_paused = false
    duel.lab_marks = false
    duel.lab_hidden = false
    until = 0
    show()
    set_process(true)
    _play()
    buttons.play.grab_focus()


func _stop() -> void:
    playing = false
    if duel.visible: duel.skip()


func close() -> void:
    if not visible: return
    set_process(false)
    _stop()
    for key: String in previous: duel.set(key,previous[key])
    hide()
    closed.emit()


func sample() -> Dictionary:
    var arena := Arena.new()
    arena.actor = hero+1
    arena.weapon = hero if hero<8 else 0
    arena.mount = 2 if riding else 1
    var left := arena.fighter()
    left.flying = false
    var right: Dictionary = Arena.Trial.roster()[6]
    right.merge({"name":RANKS[rank_index]+ROLES[enemy],"role":ROLES[enemy],
        "lab_rank":rank_index,"kind":KINDS[enemy],"weapon":GEAR[enemy],
        "sprite":KINDS[enemy],"armored":enemy==5,"on_foot":enemy<6,
        "mount":"horse" if enemy>=6 else "","mounted":enemy>=6,
        "magic":enemy==4,"rank":"boss" if rank_index==3 else "normal"},true)
    var source := right if reversed else left
    var target := left if reversed else right
    var normal := arena.strike(source,target,5)
    var events := [normal]
    match Arena.SCENE_KEYS[action]:
        "pair": events.append(arena.strike(source,target,15,true))
        "critical": events = [arena.strike(source,target,15,true)]
        "dodge": events = [arena.strike(source,target,0,false,false)]
        "block": events = [arena.strike(source,target,0)]
        "counter": events.append(arena.strike(target,source,4))
        "follow": events.append(arena.strike(source,target,6))
        "defeat": events = [arena.strike(source,target,target.hp)]
    if Arena.SCENE_KEYS[action]!="defeat":
        target.hp = maxi(target.hp,21)
        target.max_hp = maxi(target.max_hp,target.hp)
    return {"left":left,"right":right,"events":events}


func _play() -> void:
    _stop()
    duel.preview_speed = SPEEDS[rate]
    var scene := sample()
    playing = true
    requested.emit(scene.left,scene.right,scene.events)
    _refresh()


func _refresh() -> void:
    var id: int = Arena.HEROES[hero]
    var captions := [Arena.Roster.Data.MEMBERS[id].name+" ›","战马 ›" if riding else "步战 ›",
        Arena.TITLES[hero if hero<8 else 0].get_slice("　",0)+" ›",
        "← 敌军先攻" if reversed else "我方先攻 →",ROLES[enemy]+" ›",RANKS[rank_index]+" ›",
        Arena.SCENES[action]+" ›","退出 Esc","重播 R","速度 ×"+str(SPEEDS[rate]),
        "继续 空格" if duel.lab_paused else "暂停 空格","前一帧 ,","后一帧 .",
        "循环 开" if looping else "循环 关","接触/脚底 开" if duel.lab_marks else "接触/脚底 关","隐藏 H","截图 F12"]
    for i in KEYS.size():
        var button: Button = buttons[KEYS[i]]
        button.text = captions[i]
        button.visible = not duel.lab_hidden
    info.visible = not duel.lab_hidden
    duel.queue_redraw()


func _process(_delta: float) -> void:
    # 等上一轮 play 的 finished 回调全部返回，再启动下一轮。
    if playing and not duel.visible:
        playing = false
        if looping:
            _play()
        elif duel.lab_hidden:
            _choose("hide")
    var detail: String = duel.lab_info() if playing else "试演结束 · 重播 R"
    var hint := "方向键选择 · 确认切换　X 暂停　LB/RB 逐帧　Y 隐藏　B 退出"
    info.text = detail+"　｜　"+(notice if Time.get_ticks_msec()<until else hint)


func _choose(key: String) -> void:
    match key:
        "exit":
            close()
            return
        "hero": hero = (hero+1)%(4 if riding else Arena.HEROES.size())
        "mount":
            riding = not riding
            if riding and hero>=4: hero = 0
        "weapon": hero = (hero+1)%(4 if riding else 8) if hero<8 else 1
        "swap": reversed = not reversed
        "enemy": enemy = (enemy+1)%ROLES.size()
        "rank": rank_index = (rank_index+1)%RANKS.size()
        "action": action = (action+1)%Arena.SCENES.size()
        "speed":
            rate = (rate+1)%SPEEDS.size()
            duel.preview_speed = SPEEDS[rate]
            if "speed" in duel: duel.speed = duel.preview_speed
        "pause":
            if not playing:
                duel.lab_paused = false
                _play()
            else: duel.lab_paused = not duel.lab_paused
        "prev","next":
            duel.lab_paused = true
            if not playing: _play()
            duel.lab_seek(-1 if key=="prev" else 1)
        "loop":
            looping = not looping
            if looping and not playing: _play()
        "marks": duel.lab_marks = not duel.lab_marks
        "hide": duel.lab_hidden = not duel.lab_hidden
        "shot":
            _capture()
            return
    if key in ["hero","mount","weapon","swap","enemy","rank","action","play"]:
        _play()
    else:
        _refresh()
    if key=="hide" and not duel.lab_hidden: buttons.hide.grab_focus()


func _capture() -> void:
    var path := "user://lab_%s_%d.png" % [Time.get_datetime_string_from_system().replace(":","-"),Time.get_ticks_msec()]
    notice = "截图失败"
    if DisplayServer.get_name()!="headless":
        await RenderingServer.frame_post_draw
        var frame := get_viewport().get_texture().get_image()
        if frame and frame.save_png(path)==OK:
            notice = "已保存 "+path
            print(ProjectSettings.globalize_path(path))
    until = Time.get_ticks_msec()+3000


func _input(event: InputEvent) -> void:
    if not visible or not event.is_pressed(): return
    var key := ""
    if event is InputEventKey:
        key = HOTKEYS.get(event.keycode,"")
    elif event is InputEventJoypadButton:
        key = PAD.get(event.button_index,"")
        if not duel.lab_hidden and event.button_index in [JOY_BUTTON_A,JOY_BUTTON_DPAD_LEFT,
                JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN]:
            get_viewport().set_input_as_handled()
            var index := maxi(buttons.values().find(get_viewport().gui_get_focus_owner()),0)
            if event.button_index==JOY_BUTTON_A:
                _choose(KEYS[index])
                return
            if event.button_index in [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN]:
                index = index+8 if index<8 else mini(7,index-8)
            else:
                var start := 0 if index<8 else 8
                var step := 1 if event.button_index==JOY_BUTTON_DPAD_RIGHT else -1
                index = start+posmod(index-start+step,8 if start==0 else 9)
            buttons[KEYS[index]].grab_focus()
            return
    elif duel.lab_hidden and event is InputEventMouseButton:
        key = "hide"
    if not key.is_empty():
        get_viewport().set_input_as_handled()
        if not event.is_echo() or key in ["prev","next"]: _choose(key)
