extends SceneTree

const Hub = preload("res://camp/hub.gd")
const Roster = Hub.Gear.Careers.Roster
const Bonds = preload("res://skills/bonds.gd")
var hub := Hub.new()
var failed := 0
var checks := 0
var sent := []


func check(ok: bool,msg: String) -> void:
    checks += 1
    if not ok:
        failed += 1
        push_error(msg)


func press(code: int,pad: bool = false) -> void:
    var e: InputEvent = InputEventJoypadButton.new() if pad else InputEventKey.new()
    if pad:
        e.button_index = code
    else:
        e.keycode = code
    e.pressed = true
    root.push_input(e,true)
    e.pressed = false
    root.push_input(e,true)


func click(rect: Rect2) -> void:
    var event := InputEventMouseButton.new()
    event.position = rect.get_center()
    event.button_index = MOUSE_BUTTON_LEFT
    event.pressed = true
    root.push_input(event,true)


func shot(file: String) -> void:
    await process_frame
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
        var image := root.get_texture().get_image()
        check(image.save_png("user://"+file+".png")==OK,"capture")
        print("M16 ",ProjectSettings.globalize_path("user://"+file+".png"))


func economy() -> void:
    var l := Hub.Ledger.new()
    var baseline := Hub.Ledger.new()
    var c := {}
    var control := {}
    var buys := 0
    for i in 20:
        baseline.start(i,{},control,{},Callable())
        l.start(i,{},c,{},Callable())
        if l.buy_ore():
            buys += 1
        l.start(i,{},c,{},Callable())
        check(not l.buy_ore(),"repeat ore %d" % i)
        check(c.rare==control.rare and c.ore==control.ore+buys and c.gold==control.gold-500*buys,"budget")
    print("M16 control ",control.gold,"/",control.ore,"/",control.rare," exchange ",c.gold,"/",c.ore,"/",c.rare)
    check(buys==13 and control.gold==28700 and control.ore==39 and control.rare==6,"campaign limit")
    var party := {1:Roster.make(1,Vector2i.ZERO)}
    c = {"gold":10000}
    l.start(14,party,c,{},Callable())
    var u: Dictionary = party[1]
    u.price = 2000
    u.max_durability = 25
    u.durability = 0
    var gold: int = c.gold
    var rare: int = c.rare
    check(l.patch_cost(1)==200 and l.patch_weapon(1) and u.durability==5 and c.gold==gold-200 and c.rare==rare,"patch")
    l.start(14,party,c,{},Callable())
    check(not l.patch_weapon(1) and l.smith(1,false) and c.gold==gold-1000 and c.rare==rare-1,"full")
    check(l.featured!="" and not l.trade(l.featured,true),"collection gate")
    for key: String in l.goods.keys().slice(0,12):
        c.collection[key] = true
    var offer := l.featured
    check(l.price(offer)==l.goods[offer][1]-100 and l.trade(offer,true),"offer")
    check(l.trade(offer,false) and not l.trade(offer,true),"no refill")
    l.start(15,party,c,{},Callable())
    u.durability = 0
    c.gold = 0
    check(not l.patch_weapon(1) and not l.buy_ore() and u.durability==0 and c.stock.is_empty(),"atomic")
    c.gold = 500
    u.loan = true
    check(not l.patch_weapon(1) and l.buy_ore(),"loan and reset")


func _initialize() -> void:
    run.call_deferred()


func run() -> void:
    economy()
    root.add_child(hub)
    hub.last_playable = 19
    hub.command.connect(func(key: String,id: int) -> void: sent.append([key,id]))
    var party := {}
    for i in range(1,11):
        party[i] = Roster.make(i,Vector2i.ZERO)
    var c := {"has_bonds":true,"has_personal":true}
    var flags := {"dead_10":true,"absent_09":true}
    Bonds.prepare(c,party,14)
    Bonds.set_state(c,8,"lost")
    Bonds.set_state(c,7,"rest")
    hub.open(14,party,c,flags,Callable())
    party[2].hp = 1
    party[3].durability = 0
    await shot("list")
    var before := c.duplicate(true)
    press(KEY_TAB)
    check(hub.page=="grounds" and hub.grounds.people==[1,2,3,4,5,6],"presence")
    check(hub.grounds.topics[2][0]=="伤势" and hub.grounds.topics[3][0]=="武器" and hub.grounds.topics[4][0]=="往事","topics")
    c.relationships.pairs["1-2"] = {"rank":1,"points":80,"path":"","seen":{},"history":[]}
    before = c.duplicate(true)
    hub.refresh()
    check(hub.grounds.topics[1][0]=="支援" and hub.grounds.topics[2][0]=="支援","available bond")
    await shot("grounds")
    press(JOY_BUTTON_DPAD_DOWN,true)
    press(JOY_BUTTON_A,true)
    check(hub.page=="smith","pad")
    press(JOY_BUTTON_B,true)
    click(hub.location(6))
    check(hub.page=="walk","fire")
    press(KEY_ESCAPE)
    click(hub.location(3))
    check(hub.page=="stable","stable")
    press(KEY_ESCAPE)
    click(hub.location(9))
    check(hub.page=="talk" and hub.unit_id==2,"talk")
    await shot("talk")
    press(KEY_ENTER)
    check(sent.back()==["bonds",2],"support")
    press(KEY_ESCAPE)
    press(JOY_BUTTON_RIGHT_SHOULDER,true)
    check(hub.rows[8].arg==5,"page")
    click(Hub.PREVIEW)
    check(sent.back()==["deploy_preview",2] and before==c,"preview read only")
    press(JOY_BUTTON_Y,true)
    check(hub.page=="home","list")
    click(Hub.SWITCH)
    click(hub.location(7))
    check(hub.page=="shop","merchant")
    for i in hub.rows.size():
        if hub.rows[i].key=="ore":
            hub.selected = i
            hub.choose()
            break
    check(c.stock.has("@ore"),"exchange")
    for key: String in hub.ledger.goods.keys().slice(0,12):
        c.collection[key] = true
    hub.refresh()
    for i in hub.rows.size():
        if hub.rows[i].key=="featured":
            hub.selected = i
            hub.choose()
            break
    check(hub.collection.visible and hub.collection.entries()[hub.collection.selected]==hub.ledger.featured,"rare deep link")
    await shot("featured")
    press(KEY_ESCAPE)
    hub.open(0,party,{},flags,Callable())
    press(KEY_TAB)
    click(hub.location(3))
    check(hub.page=="grounds" and hub.rows[3].key=="","locked stable")
    await shot("early")
    hub.open(19,party,c,flags,Callable())
    press(KEY_TAB)
    click(Hub.PREVIEW)
    check(sent.size()==2,"no chapter 20")
    print("M16 checks ",checks," failed ",failed)
    quit(int(failed>0))
