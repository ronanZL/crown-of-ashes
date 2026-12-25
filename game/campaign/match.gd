extends Node

const Arena = preload("res://arena/selector.gd")

signal remap_requested
var sound := preload("res://audio/mixer.gd").new()
signal decided(answer: String)
const Ending = preload("res://epilogue/panel.gd")
var ending := Ending.new()
const Visitors = preload("res://campaign/visitors.gd")
const SupportPanel = preload("res://skills/support_panel.gd")
const PersonalPanel = preload("res://personal/panel.gd")
const CareerPanel = preload("res://camp/career_panel.gd")
const MapCommands = preload("res://personal/map_commands.gd")
const SpellCommands = preload("res://spells/commands.gd")
const PairCommand = preload("res://campaign/pair_command.gd")
const Handbook = preload("res://guide/handbook.gd")
const Orders = preload("res://campaign/orders.gd")
const Kit = preload("res://campaign/field_kit.gd")
const Hub = preload("res://camp/hub.gd")
const Arts = Run.Arts
const Trial = preload("res://core/contracts/trial.gd")
const AI = preload("res://ai/tactics.gd")
const Duel = preload("res://battle/duel/duel.gd")
const Run = preload("res://campaign/run.gd")
const NONE := Vector2i(-1, -1)

var painter: RefCounted
var board_script: Script
var combat: Script
var board: Node2D
var lab := preload("res://battle/duel/lab.gd").new()
var arena := Arena.new()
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
const Plan = preload("res://campaign/route_plan.gd")
var plan := Plan.new()
var tactical := false
var auto_next := false
var previous_preview := {}
var forecast_detail := true
var journal := preload("res://intel/journal.gd").new()
var pins: Array = []
var overlay := {}
var intel_dirty := true
var intel := preload("res://intel/threat.gd").new()
signal action_finished
var origin := NONE
var hover_cell := NONE
var fast := false
var cinematic := true
var duel := Duel.new()
var hidden_ids: Array = []
var threat := false
var director := preload("res://direction/director.gd").new()
var rushing := false
var status_screen := preload("res://status/panel.gd").new()
var status_reasons: Array = []
var celebration := preload("res://celebration/panel.gd").new()
var instant := false:
    set(value):
        instant = value
        campaign.capture_growth = not instant
var message := ""
var previous := ""
var confirmation := ""
var rows: Array = Trial.ROWS
var campaign := Run.new()
var hub := Hub.new()
var deployment := preload("res://deployment/panel.gd").new()
var reader := preload("res://direction/reader.gd").new()
var support := SupportPanel.new()
var personal := PersonalPanel.new()
var careers := CareerPanel.new()
var skill_unit: Dictionary = {}
var skill_page := 0
var choices: Array = []
var prompt := ""
var art_id := ""
var assist := true
var moved := 0
var pending_weapon := -1
var weapon_order := ""
var weapon_slots: Array[int] = []
var aiming := false
var aim_targets: Array[Vector2i] = []
var extra_reach: Array = []
var show_bars := false
var teaching := true
var skill_hint := ""
var last_tick := 0
const BOUNDS := Rect2(0,0,1280,720)
const ContextOrders = preload("res://campaign/context_orders.gd")
var horizon := preload("res://ui/horizon.gd").new()
var order_list: Array = []
var overview := false
var old_zoom := 0
var old_pos := Vector2.ZERO
var old_scale := Vector2.ONE
var can_compare := false
var can_assist := false
var zoom := 0
var viewport_map := Control.new()


func setup(field: Script, rules: Script, interface: Script, art: RefCounted) -> void:
    painter = art
    board_script = field
    combat = rules
    board = field.new()
    board.position = Vector2(32, 36)
    board.scale = Vector2.ONE * 1.6875
    board.visible = false
    viewport_map.position = BOUNDS.position
    viewport_map.size = BOUNDS.size
    viewport_map.clip_contents = true
    viewport_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(horizon)
    add_child(viewport_map)
    viewport_map.add_child(board)
    board.position = Vector2.ZERO
    board.connect("camera_changed",sync_camera)
    board.set("actors",preload("res://assets/vanguard/actors.gd").new())
    board.set("scenery",preload("res://assets/scenery/scenery.gd").new())
    if board.has_signal("footstep"):
        board.connect("footstep",sound.footstep)
    if board.has_signal("walking_at"):
        board.connect("walking_at",follow_actor)
    board.call("set_art", art)
    board.connect("cell_pressed", press)
    board.connect("cell_hovered", hover)
    hud = interface.new()
    if "arena" in hud:
        hud.arena = arena
    add_child(hud)
    hud.connect("action", request)
    add_child(sound)
    add_child(duel)
    add_child(lab)
    lab.requested.connect(func(left: Dictionary,right: Dictionary,events: Array) -> void:
        duel.play(board,left,right,events,false,true))
    lab.closed.connect(func() -> void:
        mode = "menu"
        duel.studying = false
        hud.gallery = true
        refresh())
    duel.impact.connect(sound.cue)
    duel.contact_material.connect(sound.impact_layer)
    duel.interrupted.connect(sound.silence_hits)
    duel.sidebar = hud
    hub.hide()
    add_child(hub)
    hub.command.connect(camp_command)
    add_child(deployment)
    deployment.closed.connect(return_camp)
    add_child(careers)
    careers.closed.connect(return_camp)
    add_child(personal)
    personal.closed.connect(return_camp)
    support.hide()
    add_child(support)
    support.closed.connect(return_camp)
    add_child(ending)
    ending.closed.connect(func() -> void: action("menu"))
    ending.new_cycle.connect(start_cycle)
    add_child(director)
    add_child(status_screen)
    add_child(celebration)
    celebration.manual = true
    celebration.chime.connect(sound.growth_chime)
    celebration.xp_tick.connect(sound.growth_chime.bind(-1))
    careers.promoted.connect(celebrate.bind("career"))
    campaign.capture_growth = not instant
    position_board()
    refresh()


func at(cell: Vector2i) -> Dictionary:
    for u: Dictionary in army:
        if u.hp > 0 and u.pos == cell:
            return u
    return {}


func outside_hud() -> bool:
    return mode in ["lab","camp","deployment","careers","personal","bonds","ending","reward","status"]


func refresh() -> void:
    sound.scene(mode,campaign.at_camp)
    deployment.visible = mode=="deployment"
    ending.visible = mode=="ending"
    careers.visible = mode=="careers"
    personal.visible = mode=="personal"
    support.visible = mode=="bonds"
    hud.visible = not outside_hud()
    hub.visible = mode == "camp"
    if outside_hud():
        horizon.hide()
        board.hide()
        return
    horizon.visible = mode!="menu"
    var view := {
        "recent":journal.rows.slice(maxi(0,journal.rows.size()-6)), "forecast_detail":forecast_detail,
        "picking":plan.picking, "waypoint":plan.anchor, "art_id":art_id, "previous_preview":previous_preview,
        "auto_next":auto_next, "tactical":tactical, "commands":order_list, "overview":overview, "compare":can_compare, "can_assist":can_assist,
        "levels":sound.levels, "show_bars":show_bars, "teaching":teaching,
        "special":art_id!="", "extra_reach":extra_reach, "skills":skill_hint,
        "bounds":BOUNDS, "board_pos":board.global_position, "tile_size":board.scale.x*32.0,
        "weapon_order":weapon_order, "aiming":aiming, "pending_weapon":pending_weapon, "mobile":OS.has_feature("android") or "--mobile" in OS.get_cmdline_user_args(),
        "brief":campaign.data.get("brief",""), "location":campaign.data.get("location",""),
        "prompt":prompt, "choices":choices, "skill_page":skill_page, "skill_unit":skill_unit,
        "assist":assist, "art_name":Arts.art_name(selected,art_id),
        "mode": mode, "units": army, "rows": rows, "team": team, "turn": turn,
        "confirmation": confirmation,
        "chapter":campaign.chapter, "title":campaign.data.get("title","白榆河渡口"),
        "markers":campaign.markers(), "remaining":campaign.book.remaining,
        "can_undo":campaign.book.can_undo(), "slots":campaign.slots, "saving":campaign.saving,
        "flags":campaign.flags, "report":campaign.report,
        "show_victory": duel.show_victory, "cinematic": cinematic, "hidden_ids": hidden_ids, "reduced": duel.reduced,
        "selected": selected, "target": target, "preview": preview, "moves": moves,
        "hover": at(hover_cell), "hover_cell": hover_cell, "attacks": attacks,
        "danger": danger if threat and team == 0 and mode != "busy" else [],
        "message": message, "path": path, "fast": fast, "threat": threat,
    }
    if mode=="choice" and prompt!="":
        view.can_back = weapon_order!="" or choices.any(func(item): return item.id=="return")
        if choices.size()>1:
            view.choices = choices.filter(func(item): return item.id!="return" or item.text not in ["取消","返回","返回战场"])
    if tactical and mode=="idle" and view.hover.get("team",-1)==1 and not view.hover.get("hidden",false):
        var foe: Dictionary = view.hover
        var goal: Vector2i = campaign.operations().enemy_goal(campaign.chapter,foe,campaign.flags,turn) if campaign.chapter>=2 else NONE
        view.intent = "奉命前往任务点" if goal!=NONE or (campaign.chapter==1 and foe.id==101) else AI.intent(foe)
    update_intel(view)
    if mode=="preview" and can_compare:
        view.weapon_prev = Orders.compare(selected,Orders.neighbor(self,-1)).weapon
        view.weapon_next = Orders.compare(selected,Orders.neighbor(self,1)).weapon
    if pending_weapon>=0:
        view.selected = Orders.compare(selected,pending_weapon)
    if mode in ["selected","moved"] and campaign.chapter>=0:
        view.healing_cells = []
        if selected.has("staff") or selected.kind=="staff":
            for item: Dictionary in Kit.options(selected,army,campaign.chapter,campaign.flags):
                if item.has("target") and item.reason=="":
                    view.healing_cells.append(item.target.pos)
        if mode=="selected" and path.size()>1:
            var projected := attack_source(view.selected)
            projected.pos = path.back()
            view.projected_targets = []
            for point: Vector2i in AI.range_cells(projected,rows):
                if at(point).get("team",-1)==1:
                    view.projected_targets.append(point)
    if mode == "slots":
        view.archive = campaign.book.archive_exists()
    if mode == "skills":
        view.options = Arts.options(skill_unit,campaign.chapter+1)
    if mode == "dialogue":
        view.opening = campaign.opening
        reader.decorate(view,campaign)
    board.visible = mode != "menu" and (mode != "slots" or campaign.saving)
    if board.visible:
        board.call("refresh", view)
    hud.call("refresh", view)


func update_intel(view: Dictionary) -> void:
    view.pins = pins
    if mode not in ["idle","selected","moved"] or team!=0:
        return
    if intel_dirty:
        intel.rebuild(army,rows,board_script,combat,campaign.flags.get("spell_field",{}))
        intel_dirty = false
        pins = pins.filter(func(id): return army.any(func(u): return u.hp>0 and u.team==1 and u.id==id))
        overlay = {}
    if overlay.is_empty():
        overlay = intel.overlay(pins,threat)
        danger = overlay.heat.keys() if threat else []
    view.danger = danger
    view.heat = overlay.heat
    view.pinned_moves = overlay.moves
    view.pins = pins
    if not selected.is_empty() and (mode=="moved" or not path.is_empty() or hover_cell==selected.pos):
        view.risk = intel.risk(selected,path.back() if not path.is_empty() else selected.pos)


func respond(cell: Vector2i, kind: String) -> void:
    if board.has_method("feedback") and cell!=NONE:
        board.feedback(cell,kind)


func clear_selection() -> void:
    plan = Plan.new()
    previous_preview = {}
    order_list = []
    aiming = false
    aim_targets.clear()
    weapon_slots.clear()
    can_compare = false
    pending_weapon = -1
    extra_reach = []
    skill_hint = ""
    art_id = ""
    assist = true
    moved = 0
    selected = {}
    target = {}
    preview = {}
    moves = []
    path = []
    attacks = []
    origin = NONE
    hover_cell = NONE


func start() -> void:
    leave_campaign()
    army = Trial.roster()
    rng.randomize()
    turn = 1
    team = 0
    for u: Dictionary in army:
        u.acted = false
    ready_for_input("试试让艾琳娜沿上方道路接近斧兵。")


func leave_campaign() -> void:
    campaign.at_camp = false
    campaign.mission = {}
    campaign.chapter = -1
    campaign.company.reset()
    campaign.data = {}
    campaign.flags = {}
    campaign.report = ""
    campaign.book.reset()
    rows = Trial.ROWS
    position_board()


func position_board() -> void:
    sound.clash = false
    journal.reset()
    duel.encounter.seen.clear()
    campaign.celebrations.clear()
    pins = []
    intel_dirty = true
    var dims := Vector2(rows[0].length(),rows.size())
    var pixels := minf(BOUNDS.size.x/dims.x,BOUNDS.size.y/dims.y)
    overview = false
    zoom = 0
    board.scale = Vector2.ONE * pixels / 32.0
    board.camera_pan(Vector2.ZERO,BOUNDS,dims)
    duel.location = campaign.data.get("title","白 榆 河 渡 口")
    if painter is Duel.Art:
        painter.chapter = campaign.chapter
        painter.route = campaign.route()
    duel.set_stage(campaign.chapter,campaign.route())
    sync_horizon()


func sync_horizon() -> void:
    horizon.fit(duel.backdrop,Rect2(board.position,Vector2(rows[0].length(),rows.size())*board.scale*32))


func legal_spell(row: Dictionary) -> bool:
    return ContextOrders.learned(selected,row) and ContextOrders._spell_reason(self,row)==""


func legal_duo(row: Dictionary) -> bool:
    return ContextOrders._duo_reason(self,row)==""


func toggle_overview() -> void:
    if mode not in ["idle","selected","moved"] or confirmation!="":
        return
    overview = not overview
    if overview:
        old_zoom = zoom
        old_pos = board.position
        old_scale = board.scale
        zoom = 0
        var size_cells := Vector2(rows[0].length(),rows.size())
        board.scale = Vector2.ONE*minf(BOUNDS.size.x/size_cells.x,BOUNDS.size.y/size_cells.y)/32.0
        pan_to(Vector2.ZERO)
    else:
        zoom = old_zoom
        board.scale = old_scale
        pan_to(old_pos)
    refresh()


func sync_camera() -> void:
    sync_horizon()
    if hud and not hud.view.is_empty():
        hud.view.board_pos = board.global_position
        hud.view.tile_size = board.scale.x*32.0
        hud.queue_redraw()


func pan_to(offset: Vector2) -> void:
    board.camera_pan(offset,BOUNDS,Vector2(rows[0].length(),rows.size()))


func focus_cell(cell: Vector2i) -> void:
    if zoom==0 or cell==NONE:
        return
    follow_actor(Vector2(cell))


func follow_actor(cell: Vector2) -> void:
    if zoom>0:
        board.camera_follow(cell,duel.reduced or instant)


func zoom_map(step: int, anchor: Vector2) -> void:
    if overview:
        return
    zoom = clampi(zoom+step,0,2)
    board.camera_zoom(zoom,anchor,BOUNDS,Vector2(rows[0].length(),rows.size()))
    refresh()


func begin_chapter(index: int) -> void:
    clear_selection()
    team = 0
    turn = 1
    army = campaign.begin(index,army if index > 0 else [],rng)
    rows = campaign.data.rows
    position_board()
    danger = []
    dialogue(true,true)


func dialogue(opening: bool, autosave := false) -> void:
    mode = "dialogue"
    campaign.opening = opening
    reader.begin(self,opening)
    if opening and not campaign.story_moments.is_empty():
        campaign.initial.story_moments = campaign.story_moments.duplicate()
    if autosave:
        campaign.report = campaign.autosave()
    campaign.line = 0
    refresh()


func snapshot() -> Dictionary:
    var saved := campaign.snapshot(army, turn, rng.state)
    if not campaign.at_camp and journal.sequence>0:
        saved.journal = journal.save()
        if not duel.encounter.seen.is_empty():
            saved.journal.seen = duel.encounter.seen.duplicate()
    # 预移动尚未提交，回溯到选人之前的格子。
    if origin != NONE and not selected.is_empty():
        for unit: Dictionary in saved.army:
            if unit.id == selected.id:
                unit.pos = origin
    return saved


func restore(saved: Dictionary, note: String) -> void:
    campaign.apply(saved,rng)
    rows = campaign.data.rows
    if campaign.chapter>=2 and not campaign.at_camp:
        update_terrain()
    position_board()
    journal.reset(saved.get("journal",{}))
    duel.encounter.seen.assign(saved.get("journal",{}).get("seen",{}))
    army = saved.army.duplicate(true)
    # 补齐旧版缺失的武器、成长字段，保留入场时的冻结均级。
    Run.Growth.prepare(army)
    if campaign.chapter in [0,1]:
        for u: Dictionary in army:
            Orders.provision(u)
    team = 0
    turn = saved.turn
    campaign.serial += 1
    clear_selection()
    if campaign.at_camp:
        enter_camp()
        return
    if campaign.chapter >= 2:
        for u: Dictionary in army:
            if u.team == 0:
                Run.Gear.prepare(u)
                Run.Gear.qualify(u)
        campaign.prepare_arts(army)
        campaign.bind_army(army)
        if saved.get("enter",false) or campaign.flags.has("operation_pending"):
            if await ended("enter"):
                return
    ready_for_input(note)


func enter_camp() -> void:
    mode = "camp"
    clear_selection()
    campaign.serial += 1
    campaign.company.camp.has_visitors = not visitors().is_empty()
    campaign.company.camp.has_personal = true
    campaign.company.camp.has_bonds = true
    campaign.company.camp.has_hearing = campaign.chapter>=11 or not campaign.company.camp.get("departures",{}).is_empty()
    campaign.company.camp.has_missions = campaign.chapter >= 4 and campaign.chapter < 19
    hub.last_playable = Run.Memory.LAST_CHAPTER
    hub.open(campaign.chapter,campaign.company.members,campaign.company.camp,campaign.flags,campaign.make_unit)
    campaign.prepare_members()
    Run.Politics.sync(campaign)
    hub.refresh()
    refresh()


func visitors() -> Array:
    return Visitors.offers(campaign.chapter,campaign.company.members,campaign.flags)


func meet() -> void:
    var options := visitors()
    options.append({"id":"return","text":"返回","impact":"留到下次会面"})
    var pick := await ask("营地访客","选择一位访客会面。",options)
    for person: Dictionary in options:
        if person.id == pick and pick != "return":
            var answer := await ask("营地会面    /    "+person.text,person.impact,[
                {"id":"invite","text":"监督复职" if person.member==20 else "邀请加入","impact":"编入当代军团，可在编队中调整顺序"},
                {"id":"return","text":"稍后再谈","impact":"本次整备仍可会面"}])
            if answer == "invite":
                var note := Visitors.invite(person.member,campaign.chapter,campaign.company.members,campaign.company.camp,campaign.flags)
                campaign.prepare_members()
                campaign.company.camp.has_visitors = not visitors().is_empty()
                return_camp(note)
                return
    return_camp()


func hearing() -> void:
    var page := 0
    Run.Politics.sync(campaign)
    var topics := Run.Politics.offers(campaign)
    while true:
        var options := topics.slice(page*7,page*7+7)
        if topics.size()>7:
            options.append({"id":"next","text":"下一页","impact":"查看其他议题"})
        options.append({"id":"return","text":"返回","impact":"回到整备"})
        var pick := await ask("军团听证","选择议题查看后果。" if not topics.is_empty() else "目前没有待议事项。",options)
        if pick=="return":
            return_camp()
            return
        if pick=="next":
            page = (page+1)%ceili(topics.size()/7.0)
            continue
        var result := Run.Politics.execute(campaign,pick,false)
        if result.get("confirm",false):
            var choice := await ask("确认命令",result.message,[
                {"id":"return","text":"撤回","impact":"维持现状"},
                {"id":"yes","text":"执行","impact":"按上述决定处理"}])
            if choice!="yes":
                continue
            result = Run.Politics.execute(campaign,pick,true)
        campaign.prepare_members()
        campaign.company.camp.has_visitors = not visitors().is_empty()
        return_camp(result.message)
        return


func missions() -> void:
    var matches := campaign.mission_options()
    var page := 0
    while true:
        var options := []
        for row: Dictionary in matches.slice(page*7,page*7+7):
            var hint: String = row.reason
            if hint == "":
                hint = "剧情任务" if row.id < 111 or row.once else ["悬赏 300 金","悬赏 150 金","无收益演练"][mini(2,campaign.company.camp.bounties)]
            options.append({"id":"map%d"%row.id,"text":row.name,"impact":hint,"reason":row.reason})
        options.append({"id":"next","text":"下一页","impact":"查看其他战场"})
        options.append({"id":"return","text":"返回","impact":"回到营地"})
        var pick := await ask("军团任务　%d / 2" % (page+1),"每期前两场挑战计入悬赏，演练结束后恢复入场状态。",options)
        if pick=="return":
            return_camp()
            return
        if pick=="next":
            page = 1-page
            continue
        for row: Dictionary in matches:
            if pick != "map%d" % row.id:
                continue
            var actions := [{"id":"return","text":"返回","impact":row.reason if row.reason!="" else "继续查看其他任务"}]
            if row.reason == "":
                actions.push_front({"id":"begin","text":"出发","impact":"本战结束后返回当前据点"})
            if await ask(row.name,row.description,actions) == "begin":
                campaign.plan_mission(row,snapshot())
                begin_chapter(row.id)
                return


func close_mission(won: bool) -> void:
    var restored := campaign.mission_exit(army,rng.state,won)
    restore(restored,"")


func camp_command(key: String, id: int) -> void:
    if mode != "camp":
        return
    campaign.prepare_members()
    match key:
        "deploy_preview":
            mode = "deployment"
            refresh()
            deployment.open(self)
            return
        "visitors":
            meet()
            return
        "hearing":
            hearing()
            return
        "missions":
            missions()
            return
        "bonds":
            mode = "bonds"
            support.open(campaign.company.members[id],campaign.company.members,campaign.company.camp,campaign.chapter)
        "personal":
            mode = "personal"
            personal.open(campaign.company.members[id],campaign.company.camp,campaign.chapter,Run.Politics.facts(campaign))
        "careers":
            mode = "careers"
            careers.open(campaign.company.members[id],campaign.company.camp,campaign.chapter+1)
        "depart":
            var last := PackedStringArray()
            for person: Dictionary in visitors():
                if person.last:
                    last.append(person.text)
            if not last.is_empty():
                var answer := await ask("最后会面","出发后将错过　" + "、".join(last),[
                    {"id":"return","text":"返回营地","impact":"选择「营地访客」邀请同伴"},
                    {"id":"depart","text":"继续出征","impact":"上述会面窗口永久关闭"}])
                if answer != "depart":
                    return_camp()
                    return
            if campaign.chapter < Run.Memory.LAST_CHAPTER:
                begin_chapter(campaign.chapter+1)
            return
        "menu":
            action("menu")
            return
        "save":
            campaign.inspect_slots(true)
            mode = "slots"
            message = ""
        "skills":
            skill_unit = campaign.company.members[id]
            skill_unit.get_or_add("arts",{}).route = campaign.flags.get("route","")
            Arts.prepare([skill_unit],campaign.chapter+1)
            skill_unit.erase("battle")
            skill_page = 0
            mode = "skills"
            message = "先卸下已装备的项目，便可腾出对应槽位。"
    refresh()


func return_camp(note: String = "") -> void:
    if mode=="personal":
        Run.Politics.sync(campaign)
    mode = "camp"
    campaign.serial += 1
    hub.note = note
    hub.refresh()
    refresh()


func skill_action(key: String) -> void:
    if key == "close_skills":
        return_camp()
        return
    if key == "study":
        var before := skill_unit.duplicate(true)
        await SpellCommands.study(self)
        if message.begins_with("已习得") and before.get("spells",[])!=skill_unit.get("spells",[]):
            var after := skill_unit.duplicate(true)
            after.learned_name = message.trim_prefix("已习得").trim_suffix("。")
            await celebrate(before,after,"skill")
        return
    if key == "presets":
        var options := []
        for slot: Dictionary in Arts.presets(skill_unit,campaign.chapter+1):
            var names := PackedStringArray()
            for id: String in slot.ids:
                names.append(Arts.Catalog.entry(id)[0])
            options.append({"id":"load%d"%slot.slot,"text":"套用预设 %d"%slot.slot,
                "impact":slot.reason if slot.reason!="" else "、".join(names)})
            options.append({"id":"save%d"%slot.slot,"text":"保存预设 %d"%slot.slot,
                "impact":"替换原预设" if slot.saved else "记录当前战技"})
        options.append({"id":"return","text":"返回","impact":"保留当前配装"})
        var pick := await ask("战技预设",skill_unit.name+"　选择位置保存或套用。",options)
        mode = "skills"
        message = ""
        if pick!="return":
            var slot := pick.right(1).to_int()
            message = Arts.save_preset(skill_unit,slot,campaign.chapter+1) if pick.begins_with("save") else Arts.load_preset(skill_unit,slot,campaign.chapter+1)
            if message == "":
                message = "已保存战技预设。" if pick.begins_with("save") else "已套用战技预设。"
    elif key in ["earlier","later"]:
        var pages := ceili(Arts.options(skill_unit,campaign.chapter+1).size()/8.0)
        skill_page = posmod(skill_page + (1 if key == "later" else -1),pages)
        message = ""
    elif key.begins_with("equip_"):
        message = Arts.toggle(skill_unit,key.trim_prefix("equip_"),campaign.chapter+1)
        if message == "":
            message = "已更新装备。"
    refresh()


func finish_save(note: String) -> void:
    if campaign.at_camp:
        return_camp(note)
    else:
        ready_for_input(note)


func show_ending() -> void:
    var book := campaign.book
    var archive := book.read_archive()
    if book.last_error != "":
        archive_error(book.last_error)
        return
    var camp := campaign.company.camp.duplicate(true)
    camp.legacy = archive.get("legacy",{})
    camp.clear_id = "crown-%d" % campaign.seed_value
    camp.ending_pairs = Run.Bonds.list(camp,0,true)
    var flags := campaign.flags.duplicate(true)
    for id: int in campaign.company.members:
        flags["personal_%02d"%id] = Run.Quests.completed(camp,id)
    mode = "ending"
    refresh()
    ending.open(campaign.company.members,camp,flags)
    if camp.legacy!=ending.legacy:
        var state := snapshot()
        state.legacy = ending.legacy
        if book.save_slot("archive",state) != OK:
            archive_error(book.last_error)


func archive_error(reason: String) -> void:
    await ask("周目记录未写入",reason,[{"id":"return","text":"返回","impact":"保留原来的周目记录"}])
    mode = "victory"
    refresh()


func start_cycle(data: Dictionary) -> void:
    var next := Run.new()
    var stream := RandomNumberGenerator.new()
    var party := next.begin(0,[],stream)
    next.company.camp.gold = 1500 + data.bonuses.get("start_gold_bonus",0)
    next.company.camp.xp_percent = data.bonuses.get("xp_percent",100)
    next.initial = {}
    next.initial = next.snapshot(party,1,stream.state)
    var state := next.initial.duplicate(true)
    state.legacy = data.legacy
    if campaign.book.save_slot("archive",state) != OK:
        archive_error(campaign.book.last_error)
        return
    next.book = campaign.book
    next.book.reset()
    campaign = next
    campaign.capture_growth = not instant
    rng = stream
    army = party
    team = 0
    turn = 1
    clear_selection()
    rows = campaign.data.rows
    position_board()
    dialogue(true,true)


func manage_slot(key: String) -> void:
    if key == "archive" and not campaign.saving:
        var state := campaign.book.read_archive()
        if state.is_empty():
            message = campaign.book.last_error
            refresh()
            return
        state.erase("legacy")
        campaign.book.reset()
        if state.chapter == 19:
            campaign.apply(state,rng)
            army = state.army
            turn = state.turn
            rows = campaign.data.rows
            position_board()
            show_ending()
        else:
            restore(state,"已读取继承开局。")
            dialogue(true)
    elif key == "close_slots":
        if campaign.saving:
            finish_save("选择下一名同伴。")
        else:
            mode = "menu"
            refresh()
    elif campaign.saving:
        if campaign.book.save_slot(key,snapshot()) == OK:
            finish_save("进度已保存至手动槽 " + key.right(2))
        else:
            message = campaign.book.last_error
            refresh()
    else:
        var saved := campaign.book.load_slot(key)
        if saved.is_empty():
            message = campaign.book.last_error
            refresh()
        else:
            restore(saved,"已载入战役进度。")


func ready_for_input(hint: String) -> void:
    mode = "idle"
    intel_dirty = true
    message = hint
    clear_selection()
    danger = []
    refresh()


func hover(cell: Vector2i) -> void:
    if not confirmation.is_empty() or mode not in ["idle", "selected", "moved"] or cell == hover_cell:
        return
    if aiming and cell not in aim_targets:
        return
    if cell!=NONE and Time.get_ticks_msec()-last_tick>85 and not instant:
        sound.cue("cursor")
        last_tick = Time.get_ticks_msec()
    hover_cell = cell
    path = []
    if mode == "selected" and cell in moves and cell != origin:
        path = plan.route(self,cell)
    refresh()


func select(u: Dictionary) -> void:
    clear_selection()
    mode = "selected"
    selected = u
    if not instant:
        sound.cue("snort" if u.get("mounted",false) else "equip")
    if campaign.chapter>=0:
        skill_hint = Orders.skill_names(u,campaign.skill_chapter())
    origin = u.pos
    moves = board_script.reachable(u, army, rows)
    update_range()
    message = "%s  ·  返回可重新选人" % u.name
    refresh()


func update_terrain() -> void:
    var base: Array = campaign.operations().rows(campaign.chapter,campaign.flags)
    rows = Run.Magic.terrain(base,campaign.flags.get("spell_field",{}))
    for tile: Array in campaign.flags.get("pair_forests",[]):
        var y: int = tile[1]
        var x: int = tile[0]
        if y>=0 and y<rows.size() and x>=0 and x<rows[y].length():
            rows[y] = rows[y].left(x)+"f"+rows[y].substr(x+1)


func attack_source(equipped: Dictionary) -> Dictionary:
    var reach := Run.Magic.range_for(equipped,art_id) if campaign.chapter>=2 else Arts.range_for(equipped,art_id)
    var source := equipped.duplicate()
    source.min_range = reach.x
    source.max_range = reach.y
    return source


func update_range() -> void:
    var source := attack_source(Orders.compare(selected,pending_weapon))
    attacks = AI.range_cells(source,rows)
    var fringe := {}
    for cell: Vector2i in moves:
        source.pos = cell
        for point: Vector2i in AI.range_cells(source,rows):
            if rows[point.y][point.x]!="#":
                fringe[point] = true
    for cell: Vector2i in moves:
        fringe.erase(cell)
    extra_reach = fringe.keys()
    order_list = ContextOrders.entries(self)
    if mode=="selected" and not moves.is_empty() and campaign.chapter>=0:
        order_list.append({"id":"route","text":"清除途经点" if plan.anchor!=NONE or plan.picking else "指定途经点"})


func cycle_art() -> void:
    var available := [{"id":"","description":"普通攻击，可触发追击或协攻。","reason":""}]
    available.append_array(ContextOrders.available_arts(self))
    var index := 0
    for i in available.size():
        if available[i].id == art_id:
            index = (i+1) % available.size()
            break
    var next: Dictionary = available[index]
    if next.reason != "":
        message = next.name + " · " + next.reason
        # 不能使用的项目仍显示原因，也能继续切到其他战技。
        for step in available.size():
            next = available[(index+step)%available.size()]
            if next.reason == "":
                break
    else:
        message = next.description
    art_id = next.id
    update_range()


func predict(unit: Dictionary, slot: int, technique: String = art_id) -> Dictionary:
    var actor := Orders.compare(selected,slot).duplicate(true)
    if campaign.chapter < 2:
        return combat.preview(actor,unit,rows)
    var copy := army.duplicate(true)
    copy[army.find(selected)] = actor
    actor.battle.moved = moved
    return Run.Magic.preview(actor,copy[army.find(unit)],rows,copy,technique,assist,campaign.flags.get("spell_field",{}))


func aim_at(cell: Vector2i) -> void:
    aim_targets.clear()
    for enemy: Dictionary in army:
        if enemy.team==1 and enemy.hp>0 and enemy.pos in attacks and not predict(enemy,pending_weapon).is_empty():
            aim_targets.append(enemy.pos)
    if aim_targets.is_empty():
        aiming = false
        pending_weapon = -1
        update_range()
        return
    aim_targets.sort_custom(func(a: Vector2i,b: Vector2i) -> bool: return a.x<b.x or (a.x==b.x and a.y<b.y))
    hover_cell = cell if cell in aim_targets else aim_targets.front()
    path = []
    focus_cell(hover_cell)


func forecast(unit: Dictionary) -> void:
    preview = predict(unit,pending_weapon)
    if preview.is_empty():
        message = "目标受到地形或战区阻隔，或当前法术无法使用。"
        refresh()


func press(cell: Vector2i) -> void:
    if overview:
        toggle_overview()
        return
    if not confirmation.is_empty() or team != 0 or mode not in ["idle", "selected", "moved"]:
        return
    var unit := at(cell)
    if mode=="selected" and plan.picking:
        if cell in moves and unit.is_empty():
            plan.mark(self,cell)
            respond(cell,"accept")
        else:
            respond(cell,"blocked")
        refresh()
        return
    if mode=="idle" and unit.get("team",-1)==1:
        if unit.id in pins:
            pins.erase(unit.id)
        else:
            pins.append(unit.id)
        overlay = {}
        hover_cell = cell
        respond(cell,"accept")
        refresh()
        return
    if aiming and cell not in aim_targets:
        return
    if not unit.is_empty() and unit.team == 0 and not unit.acted and mode != "moved":
        select(unit)
        respond(cell,"accept")
        return
    if not selected.is_empty() and not unit.is_empty() and unit.team == 1 and cell in attacks:
        previous_preview = {}
        forecast(unit)
        if not preview.is_empty():
            previous = mode
            weapon_slots.clear()
            if campaign.chapter>=0 and art_id=="":
                weapon_slots = Orders.alternatives(self,unit)
            can_compare = weapon_slots.size()>1
            can_assist = preview.has("assist")
            mode = "preview"
            target = unit
            hover_cell = cell
            path = []
            message = "确认后发动攻击。"
            refresh()
        return
    if mode == "selected" and cell in moves and unit.is_empty():
        plan.walked = plan.route(self,cell)
        respond(cell,"accept")
        moves = []
        attacks = []
        path = []
        extra_reach = []
        mode = "busy"
        message = "移动中…"
        await travel(selected,cell,plan.walked)
        plan.anchor = NONE
        intel_dirty = true
        mode = "moved"
        hover_cell = NONE
        update_range()
        message = "可取消这次移动。"
        if campaign.chapter>=0:
            message = "选择指令，或返回重新移动。"
        if campaign.chapter == 0 and cell == Run.Maps.EXIT and selected.id != 1:
            message = "只有艾德里安能带队撤离，请为他留出南门。"
    elif not unit.is_empty() and unit.team == 1:
        respond(cell,"blocked")
        hover_cell = cell
        message = "选择蓝方角色后接近敌军。" if selected.is_empty() else "敌军不在武器射程内。"
    elif mode == "idle":
        respond(cell,"blocked")
        message = "本回合已行动。" if not unit.is_empty() else "请选择尚未行动的蓝方角色。"
    else:
        respond(cell,"blocked")
    refresh()


func inspect_unit(unit: Dictionary) -> void:
    var prior := mode
    status_reasons = ContextOrders.unavailable(self)
    mode = "status"
    refresh()
    status_screen.open(self,unit)
    await status_screen.closed
    status_screen.hide()
    status_reasons = []
    mode = prior
    refresh()


func request(key: String) -> void:
    if director.visible or mode in ["status","reward","deployment"]:
        return
    sound.cue("dismiss" if key in ["cancel","dismiss","answer_return"] else "button")
    if not confirmation.is_empty():
        var pending := confirmation
        confirmation = ""
        if key == "confirm":
            action(pending)
        else:
            refresh()
        return
    if mode == "slots" and campaign.saving and key.begins_with("manual") and campaign.book.summary(key) != "空":
        confirmation = key
        refresh()
    elif key in ["end_turn", "menu"] and mode in ["idle", "selected", "moved", "preview"]:
        confirmation = key
        refresh()
    else:
        action(key)


func _process(delta: float) -> void:
    if mode=="dialogue" and not instant:
        reader.tick(self,delta)


func action(key: String) -> void:
    if mode=="dialogue" and reader.handle(self,key):
        return
    if duel.visible:
        return
    if mode == "choice":
        if weapon_order!="" and key in ["cancel","answer_return"]:
            choices = []
            mode = "busy"
            decided.emit("return")
            return
        if key == "cancel" and prompt != "":
            key = "answer_return"
        for item: Dictionary in choices:
            if key == "answer_" + item.id:
                choices = []
                mode = "busy"
                decided.emit(item.id)
                return
        return
    if mode == "skills":
        skill_action(key)
        return
    if key=="folio_play" and mode=="menu" and hud.folio.opened:
        var sample: Dictionary = hud.folio.sample()
        var prior := duel.speed
        await duel.play(board,sample.a,sample.b,sample.events,false,true)
        duel.speed = prior
        return
    if mode=="menu" and key=="study_motion" and hud.gallery:
        mode = "lab"
        hud.hide()
        duel.studying = true
        lab.open(duel)
        return
    if key.begins_with("demo_") and mode == "menu":
        showcase(key.trim_prefix("demo_"))
        return
    if key=="remap" and mode=="menu":
        remap_requested.emit()
        return
    if key.begins_with("volume_") and mode=="menu":
        sound.cycle(key.trim_prefix("volume_"))
        sound.cue("button")
    elif key == "show_victory":
        duel.show_victory = not duel.show_victory
    elif key == "reduced":
        duel.reduced = not duel.reduced
    elif key == "speed":
        fast = not fast
    elif key == "cinematic":
        cinematic = not cinematic
    elif key=="route" and mode=="selected":
        if plan.picking or plan.anchor!=NONE:
            plan = Plan.new()
            moves = board_script.reachable(selected,army,rows)
        else:
            plan.picking = true
        path = []
        update_range()
    elif key=="unpin" and mode=="idle":
        pins.clear()
        overlay = {}
    elif key=="tactical" and mode=="menu":
        tactical = not tactical
        sound.save()
    elif key=="auto_next" and mode=="menu":
        auto_next = not auto_next
        sound.save()
    elif key == "threat":
        overlay = {}
        threat = not threat
        danger = []
    elif key == "quit":
        sound.shutdown()
        return
    elif mode == "busy":
        return
    elif mode == "slots":
        manage_slot(key)
        return
    elif key == "campaign" and mode == "menu":
        begin_chapter(0)
        return
    elif key=="journal" and mode in ["idle","defeat"]:
        await journal.review(self)
        return
    elif key=="handbook" and mode in ["idle","selected","moved"]:
        await Handbook.open(self)
        return
    elif key in ["bars","teach"]:
        if key=="bars":
            show_bars = not show_bars
        else:
            teaching = not teaching
        sound.save()
    elif key in ["weapon_prev","weapon_next"] and mode=="preview" and art_id=="" and campaign.chapter>=0:
        Orders.cycle(self,-1 if key=="weapon_prev" else 1)
        return
    elif key=="overview":
        toggle_overview()
        return
    elif key=="inspect" and mode=="idle" and not at(hover_cell).is_empty():
        await inspect_unit(at(hover_cell))
        return
    elif key in ["weapons","strike","inspect","bag","heal","magic","duo","personal","art"] and mode in ["selected","moved"]:
        if aiming:
            return
        if pending_weapon>=0 and key!="inspect":
            pending_weapon = -1
            update_range()
        if key=="inspect":
            await inspect_unit(selected)
            return
        if key in ["weapons","strike"]:
            if campaign.chapter<0:
                message = "选择射程内的敌军。"
                refresh()
                return
            await Orders.choose(self,key=="strike")
            return
        match key:
            "art":
                cycle_art()
                refresh()
            "magic":
                await SpellCommands.choose(self)
            "duo":
                await PairCommand.choose(self)
            "personal":
                await MapCommands.choose(self)
            "bag","heal":
                await field_kit(key)
        return
    elif key == "assist" and mode == "preview" and campaign.chapter >= 2:
        assist = not assist
        forecast(target)
    elif key == "withdraw" and mode == "defeat" and not campaign.mission.is_empty():
        close_mission(false)
        return
    elif key == "progress" and mode == "victory" and not campaign.mission.is_empty():
        close_mission(true)
        return
    elif key == "progress" and mode == "victory" and campaign.chapter >= 0:
        if campaign.chapter == 0:
            campaign.settle(army)
            begin_chapter(1)
        else:
            campaign.settle(army)
            if campaign.chapter == 19:
                show_ending()
            else:
                enter_camp()
        return
    elif key in ["advance","skip_lines"] and mode == "dialogue":
        if key=="skip_lines":
            reader.auto = false
        campaign.line += 1
        if key == "advance" and campaign.line < campaign.lines.size():
            refresh()
        elif campaign.opening:
            if key=="advance":
                await direct("prologue" if campaign.chapter==0 else "chapter")
            if campaign.chapter>=2:
                if not await ended("enter"):
                    ready_for_input(campaign.data.objective)
            else:
                ready_for_input("在地标上待机或攻击即可触发事件。" if campaign.chapter == 0 else "到铁匠铺和猎屋结束行动，邀请同伴加入。")
        else:
            mode = "victory"
            refresh()
        return
    elif (key == "load" and mode == "menu") or (key == "save" and mode == "idle" and campaign.chapter >= 0):
        campaign.inspect_slots(key == "save")
        mode = "slots"
        message = ""
    elif key == "undo" and mode in ["idle","defeat"] and campaign.chapter >= 0:
        if campaign.book.can_undo():
            restore(campaign.book.undo(),"已回溯至上一次行动前。")
            return
        message = "没有可回溯的行动。"
    elif key == "retry" and campaign.chapter >= 0 and mode in ["victory","defeat"]:
        campaign.book.reset()
        restore(campaign.initial,"已重置本章。")
        return
    elif key == "menu":
        if campaign.chapter >= 0 and mode in ["idle","selected","moved","preview"]:
            if campaign.book.save_slot("suspend",snapshot()) != OK:
                message = campaign.book.last_error
                refresh()
                return
        leave_campaign()
        clear_selection()
        mode = "menu"
        army = []
        message = ""
    elif key in ["start", "retry"] and mode in ["menu", "victory", "defeat"]:
        start()
        return
    elif key == "cancel":
        respond(hover_cell if hover_cell!=NONE else selected.get("pos",NONE),"cancel")
        if aiming and mode in ["selected","moved"]:
            aiming = false
            pending_weapon = -1
            update_range()
            await Orders.choose(self,true)
            return
        if mode=="selected" and (plan.picking or plan.anchor!=NONE):
            action("route")
            return
        if pending_weapon>=0 and not aiming:
            pending_weapon = -1
            update_range()
            if mode!="preview":
                message = "已取消选武，保留原装备。"
                refresh()
                return
        match mode:
            "preview":
                target = {}
                preview = {}
                weapon_slots.clear()
                can_compare = false
                mode = previous
                update_range()
                if aiming:
                    aim_at(hover_cell)
                message = "选择目标或待机。"
            "moved":
                if not instant and plan.walked.size()>1:
                    mode = "busy"
                    var back := plan.walked.duplicate()
                    back.reverse()
                    await travel(selected,origin,back,0.48)
                intel_dirty = true
                selected.pos = origin
                focus_cell(origin)
                select(selected)
                return
            "selected":
                ready_for_input("选择蓝方角色。")
                return
    elif key == "end_turn" and mode in ["idle", "selected", "moved"]:
        if mode == "moved":
            selected.pos = origin
        record_action()
        journal.entry(self,NONE,"结束我方阶段")
        await enemy_phase()
        return
    elif key == "wait" and mode in ["selected", "moved"]:
        pending_weapon = -1
        record_action()
        await finish_unit(true)
        return
    elif key == "attack" and mode == "preview":
        aiming = false
        record_action()
        if pending_weapon>=0:
            Run.Gear.switch_weapon(selected,pending_weapon)
            pending_weapon = -1
        mode = "busy"
        preview = {}
        moves = []
        attacks = []
        await fight(selected, target)
        if campaign.contemporary():
            await MapCommands.after_attack(self)
        await finish_unit()
        return
    if key in ["show_victory","reduced","fast","speed","threat","cinematic"]:
        sound.save()
    refresh()


func record_action() -> void:
    extra_reach = []
    if campaign.chapter >= 0:
        campaign.report = ""
        campaign.book.record(snapshot())
        journal.sequence += 1


func showcase(kind: String) -> void:
    if mode!="menu" or duel.visible or kind not in arena.KINDS:
        return
    arena.weapon = arena.KINDS.find(kind)
    if hud.get("gallery"):
        hud.refresh(hud.view)
    var sample := arena.sample()
    var old_speed: float = duel.speed
    var previous := duel.preview_speed
    var reward := arena.finish_index if arena.SCENE_KEYS[arena.scene]=="defeat" else 0
    duel.sample_height = arena.HEIGHTS[arena.model]
    duel.preview_speed = 0.5 if arena.slow else 1.0
    await duel.play(board,sample.a,sample.b,sample.events,false,true)
    duel.speed = old_speed
    duel.sample_height = arena.Prince.EDGE
    duel.preview_speed = previous
    if reward>=5:
        # 试演只使用独立副本，不访问战役成长随机流或存档。
        var before: Dictionary = sample.a.duplicate(true)
        before.xp = 82 if reward==6 else 31
        var after := before.duplicate(true)
        after.xp = 14 if reward==6 else 63
        if reward==6:
            after.level += 1
            for key: String in ["max_hp","str","skl","spd","def"]:
                after[key] += 1
            after.hp += 1
        await celebrate(before,after,"xp")


func _unhandled_input(event: InputEvent) -> void:
    if mode in ["idle","selected","moved"] and confirmation=="" and event is InputEventMouse and BOUNDS.has_point(event.position):
        if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
            zoom_map(1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1,event.position)
            get_viewport().set_input_as_handled()
            return
        if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_MIDDLE and zoom>0:
            pan_to(board.position+event.relative)
            refresh()
            get_viewport().set_input_as_handled()
            return
    if event.is_action_pressed("ui_cancel") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT):
        if overview:
            toggle_overview()
            get_viewport().set_input_as_handled()
        elif hud.floating.tray:
            hud.choose("panel")
            get_viewport().set_input_as_handled()
        elif not confirmation.is_empty():
            request("dismiss")
            get_viewport().set_input_as_handled()
        elif mode=="choice" and not prompt.is_empty():
            request("cancel")
            get_viewport().set_input_as_handled()
        elif mode in ["selected", "moved", "preview"]:
            request("cancel")
            get_viewport().set_input_as_handled()


func direct(kind: String, data: Dictionary = {}) -> void:
    if instant or fast or rushing:
        return
    mode = "busy"
    hover_cell = NONE
    refresh()
    await director.play(self,kind,data)


func delay(seconds: float) -> void:
    if not instant:
        await get_tree().create_timer(seconds * (0.4 if rushing else 1.0)).timeout


func travel(u: Dictionary, dest: Vector2i, via: Array = [], speed_factor := 1.0) -> void:
    var route: Array = via if not via.is_empty() else board_script.path_to(u, dest, army, rows)
    if route.size() < 2:
        focus_cell(u.pos)
        refresh()
        return
    if campaign.chapter >= 2:
        if team == 0:
            moved = route.size()-1
        else:
            u.battle.moved = route.size()-1
    var pace := 0.15
    if u.get("flying",false):
        pace = 0.115
    elif u.get("mounted",false):
        pace = 0.105
    elif u.get("armored",false):
        pace = 0.19
    elif u.role in ["盗贼","剑士","刺客","王族剑士"]:
        pace = 0.135
    var seconds := speed_factor * pace * (route.size()-1) * (0.4 if fast else 1.0)
    focus_cell(dest if instant else u.pos)
    u.pos = dest
    refresh()
    board.call("play_move", u.id, route, 0.0 if instant else seconds * (0.4 if rushing else 1.0))
    await delay(seconds)
    focus_cell(dest)


func fight(a: Dictionary, d: Dictionary) -> void:
    var events: Array
    if campaign.chapter >= 2:
        if team == 0:
            a.battle.moved = moved
        events = Run.Magic.resolve(a,d,rows,army,rng,art_id if team == 0 else "",assist if team == 0 else true,campaign.flags.get("spell_field",{}))
    else:
        events = combat.resolve(a,d,rows,rng)
    await present_exchange(a,d,events)


func celebrate(before: Dictionary, after: Dictionary, kind: String) -> void:
    if instant:
        return
    var prior := mode
    mode = "reward"
    careers.hide()
    hud.hide()
    if kind=="career":
        sound.cue("promote")
    elif kind=="skill" or after.get("level",0)>before.get("level",0):
        sound.cue("rise")
    await celebration.play(before,after,kind,fast or rushing,duel.reduced)
    mode = prior
    refresh()


func present_growth() -> void:
    while not campaign.celebrations.is_empty():
        var pair: Array = campaign.celebrations.pop_front()
        await celebrate(pair[0],pair[1],"xp")


func present_exchange(a: Dictionary, d: Dictionary, events: Array) -> void:
    var actors: Dictionary = {a.id:a,d.id:d}
    for unit: Dictionary in army:
        actors[unit.id] = unit
    var main := events.filter(func(ev: Dictionary) -> bool: return not ev.get("splash",false))
    var staged := cinematic and not instant and not main.is_empty()
    if not instant and (a.get("rank","")=="boss" or d.get("rank","")=="boss"):
        sound.clash = true
        sound.scene("idle",false)
    # 跳过动画与完整播放共用相遇记录，重演时不因表现设置改变快照。
    var exchange := duel.encounter.take(campaign.chapter,a if a.team==0 else d,d if a.team==0 else a)
    for ev: Dictionary in main:
        if ev.get("assist",false) and actors.has(ev.source):
            var lines := reader.echo(self,"assist",actors[ev.source],a if a.team==0 else d)
            if not fast and not rushing:
                for speech: Dictionary in lines:
                    exchange.append([speech.speaker,speech.text])
            break
    if staged:
        hidden_ids = [a.id, d.id]
        hover_cell = NONE
        message = "%s 与 %s 交战" % [a.name, d.name]
        refresh()
        duel.exchange = exchange
        var simple := campaign.chapter>=0 and main.size()==events.size() and not rushing
        for hit: Dictionary in main:
            if hit.get("assist",false) or hit.has("covered") or actors[hit.target].team==0:
                simple = false
        await duel.play(board, a, d, main, fast, false, army,simple)
        hidden_ids = []
    for event: Dictionary in events:
        var source: Dictionary = actors[event.source]
        var victim: Dictionary = actors[event.target]
        var safe: bool = victim.hp*4 > victim.max_hp
        victim.hp = maxi(0, victim.hp - event.damage)
        journal.strike(self,source,victim,event)
        if safe and victim.team==0 and victim.hp>0 and victim.hp*4<=victim.max_hp:
            if not instant:
                sound.cue("warning")
            for speech: Dictionary in reader.echo(self,"wounded",victim):
                var line: String = speech.speaker+"　"+speech.text
                journal.entry(self,victim.pos,line)
                await direct("event",{"cell":victim.pos,"text":line})
        var result := "闪避"
        if event.hit:
            result = ("暴击 " if event.crit else "") + "−%d" % event.damage
        message = "%s → %s  %s" % [source.name, victim.name, result]
        if staged and not event.get("splash",false):
            continue
        refresh()
        var seconds := 0.28 if fast else 0.72
        if event.hit and not instant:
            sound.cue(source.kind,event.crit)
            sound.impact_layer(source.kind,victim.get("armored",false),event.damage==0)
        board.call("play_strike", event, 0.0 if instant else seconds)
        await delay(seconds)
    if campaign.chapter >= 2:
        Run.Magic.commit(army,events)
        if campaign.contemporary():
            Run.Bonds.record(campaign.company.camp,events,turn)
        for event: Dictionary in events:
            if event.get("assist",false) and actors[event.source].team == 0:
                campaign.grant(actors[event.source],actors[event.target],events)
                break
    if campaign.chapter >= 0:
        campaign.grant(a,d,events)
    # 普通经验条叠在收招末尾。升级、代承和剧情仍按完整顺序展示。
    if staged and duel.visible:
        if campaign.celebrations.size()==1:
            var pair: Array = campaign.celebrations[0]
            if pair[0].level==pair[1].level:
                await present_growth()
        if duel.visible:
            await duel.finished
    if staged:
        refresh()
    await present_growth()


func ask(title: String, body: String, options: Array) -> String:
    mode = "choice"
    prompt = title
    choices = options
    message = body
    campaign.serial += 1
    refresh()
    var answer: String = await decided
    prompt = ""
    return answer


func field_kit(key: String) -> void:
    var prior := mode
    var options := ContextOrders.items(self) if key=="bag" else ContextOrders.heals(self)
    var answer := ""
    var page := 0
    while true:
        var shown := options.slice(page*7,page*7+7)
        if options.size()>7:
            shown.append({"id":"next","text":"下一页","impact":"查看更多操作"})
        shown.append({"id":"return","text":"返回","impact":"不消耗行动"})
        answer = await ask(selected.name+("    /    道具" if key=="bag" else "    /    治疗"),
            "选择使用对象或物品，使用后结束本次行动。",shown)
        if answer!="next":
            break
        page = (page+1)%ceili(options.size()/7.0)
    mode = prior
    message = "选择目标或待机。"
    for item: Dictionary in options:
        if item.id != answer or answer == "return":
            continue
        if item.reason != "":
            message = item.reason
            break
        record_action()
        campaign.report = Kit.apply(selected,item,campaign.flags)
        journal.entry(self,selected.pos,campaign.report)
        if item.has("target") and campaign.contemporary():
            Run.Bonds.award(campaign.company.camp,selected.id,item.target.id,"heal",str(turn),item.heal)
            campaign.report += campaign.grant_objective(selected,clampi(item.heal,10,20))
        if not item.get("weapon",false):
            await finish_unit()
            return
        art_id = ""
        update_range()
        message = campaign.report
        break
    refresh()


func operation(phase: String) -> Dictionary:
    var answer := ""
    while true:
        var count := army.size()
        var result: Dictionary = campaign.operations().event(campaign.chapter,phase,selected,army,campaign.flags,turn,campaign.make_unit,answer)
        update_terrain()
        campaign.prepare_arts(army)
        if count != army.size():
            campaign.bind_army(army)
        if result.choices.is_empty():
            return result
        answer = await ask("",result.message,result.choices)
        phase = "choice"
    return {}


func ended(phase: String = "action") -> bool:
    if campaign.chapter >= 0:
        var outcome: Dictionary
        var present := {}
        if not instant and phase!="enter":
            for u: Dictionary in army:
                present[u.id] = true
        var site := ""
        if phase=="action" and team==0 and not selected.is_empty():
            site = campaign.markers().get(selected.pos,"")
        if campaign.chapter >= 2:
            outcome = await operation(phase)
        else:
            outcome = Run.Chapters.after_action(campaign.chapter,selected,army,campaign.flags)
            if not outcome.recruit.is_empty():
                Orders.provision(outcome.recruit)
                army.append(outcome.recruit)
        if campaign.contemporary() and (phase == "round" or outcome.result == "victory"):
            Run.Bonds.round_end(campaign.company.camp,army,turn,outcome.result == "victory")
            Run.Bonds.bind(campaign.company.camp,army)
        if not outcome.message.is_empty():
            campaign.report = outcome.message
            journal.entry(self,selected.get("pos",NONE),outcome.message)
        if campaign.contemporary() and site!="" and outcome.result!="defeat" and (outcome.result=="victory" or campaign.markers().get(selected.pos,"")!=site):
            var claimed: Dictionary = campaign.flags.get_or_add("site_rewards",{})
            if not claimed.has(selected.pos):
                claimed[selected.pos] = selected.id
                campaign.report += campaign.grant_objective(selected,20)
                await present_growth()
        if outcome.result.is_empty():
            if not present.is_empty():
                var arrivals := army.filter(func(u): return u.hp>0 and not present.has(u.id))
                if not arrivals.is_empty():
                    var newcomer: Dictionary = arrivals.front()
                    var title: String = ("我方援军" if newcomer.team==0 else "敌方增援")+"　"+newcomer.name
                    if arrivals.size()>1:
                        title += "等 %d 人"%arrivals.size()
                    await direct("event",{"cell":newcomer.pos,"text":title})
                elif site!="" and outcome.message!="":
                    await direct("event",{"cell":selected.pos,"text":outcome.message})
            return false
        clear_selection()
        message = outcome.message
        if outcome.result == "victory":
            if not instant:
                sound.cue("reward")
            dialogue(false)
        else:
            mode = "defeat"
            refresh()
        return true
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


func phase_start(side: int, round_number: int) -> void:
    Run.Magic.reset_phase(army,side,round_number)
    if campaign.contemporary():
        var forest := []
        for u: Dictionary in army:
            if u.hp>0 and rows[u.pos.y][u.pos.x]=="f":
                forest.append(u.id)
        Run.Quests.Battle.phase(army,side,round_number*2+side,forest)
        MapCommands.sync_terrain(self)


func finish_unit(waited := false) -> void:
    await present_growth()
    if campaign.contemporary():
        Run.Quests.Battle.end_action(selected,waited,moved)
    if waited or journal.rows.is_empty() or journal.rows.back().n!=journal.sequence:
        journal.entry(self,selected.pos,selected.name+("　待机" if waited else "　完成行动"))
    selected.acted = true
    if campaign.chapter >= 2:
        selected.battle.moved = moved
    if await ended():
        return
    if army.any(func(u: Dictionary) -> bool: return u.team == 0 and u.hp > 0 and not u.acted):
        ready_for_input("轮到下一名同伴。")
        if auto_next:
            action_finished.emit()
    else:
        await enemy_phase()


func enemy_phase() -> void:
    var view_before := board.position
    clear_selection()
    team = 1
    mode = "busy"
    message = "敌军阶段"
    if campaign.chapter >= 2:
        phase_start(1,turn)
    for u: Dictionary in army:
        if u.team == 1:
            u.acted = false
    refresh()
    if not instant and not fast and not rushing:
        await direct("phase")
    else:
        await delay(0.25)
    for u: Dictionary in army.duplicate():
        if not army.has(u) or u.team != 1 or u.hp <= 0:
            continue
        selected = u
        var goal := NONE
        if campaign.chapter>=2:
            goal = campaign.operations().enemy_goal(campaign.chapter,u,campaign.flags,turn)
        elif campaign.chapter==1 and u.id==101:
            goal = Run.Maps.HOME
        var field: Dictionary = campaign.flags.get("spell_field",{})
        var decision := AI.tactical(u,army,rows,board_script,combat,goal,turn,field) if tactical else AI.choose(u,army,rows,board_script,combat)
        if campaign.chapter == 1 and at(Run.Maps.HOME).is_empty():
            if Run.Maps.HOME in board_script.reachable(u,army,rows):
                decision = {"dest":Run.Maps.HOME,"victim":{}}
            elif u.id == 101 and decision.victim.is_empty():
                var route: Array = board_script.path_to(u,Run.Maps.HOME,army,rows)
                var stops: Array = board_script.reachable(u,army,rows)
                for cell: Vector2i in route:
                    if cell in stops:
                        decision = {"dest":cell,"victim":{}}
        if campaign.chapter >= 2 and decision.victim.is_empty() and not decision.has("heal"):
            if goal != NONE:
                var steps: Array = board_script.reachable(u,army,rows)
                for point: Vector2i in board_script.path_to(u,goal,army,rows):
                    if point in steps:
                        decision.dest = point
        message = "%s 正在行动" % u.name
        if zoom>0:
            focus_cell(u.pos)
            await delay(0.09 if not fast else 0.0)
        await travel(u, decision.dest)
        if decision.has("heal"):
            var restored := AI.apply_heal(u,decision,army,rows,field)
            if restored>0:
                message = "%s 为%s恢复 %d 点生命" % [u.name,decision.heal.name,restored]
                journal.entry(self,decision.heal.pos,message)
                refresh()
                await delay(0.3)
        elif not decision.victim.is_empty():
            target = decision.victim
            await fight(u, target)
            target = {}
        if await ended():
            return
        u.acted = true
        await delay(0.06 if fast else 0.18)
    if campaign.chapter >= 2:
        clear_selection()
        if await ended("round"):
            return
        phase_start(0,turn+1)
    team = 0
    turn += 1
    if zoom>0:
        pan_to(view_before)
    rushing = false
    duel.boost = false
    await direct("phase")
    for u: Dictionary in army:
        u.acted = false
    ready_for_input("第 %d 回合 · 我方行动" % turn)
