extends SceneTree

const StatusPanel = preload("res://status/panel.gd")
const Run = preload("res://campaign/run.gd")
const Hud = preload("res://ui/hud.gd")
const Trial = preload("res://core/contracts/trial.gd")

class Fixture extends Node:
    var army := Trial.roster()
    var campaign := Run.new()
    var hud := Hud.new()
    var status_reasons: Array = []
    var mode := "status"
    var closes := 0


func _initialize() -> void:
    run.call_deferred()


func press(panel: StatusPanel, code: JoyButton) -> void:
    var event := InputEventJoypadButton.new()
    event.button_index = code
    event.pressed = true
    panel._input(event)


func shot(label: String) -> void:
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
        var image := root.get_texture().get_image()
        var result := image.save_png("user://status-" + label + ".png")
        assert(result == OK)


func run() -> void:
    var game := Fixture.new()
    root.add_child(game)
    game.add_child(game.hud)
    game.hud.hide()
    var panel := StatusPanel.new()
    game.add_child(panel)
    panel.closed.connect(func() -> void: game.closes += 1)
    assert(not panel.visible)
    panel.open(game,{})
    assert(panel.data.career.is_empty())
    var hero: Dictionary = game.army[0]
    panel.open(game,hero)
    assert(panel.data.pages[2].is_empty() and panel.data.pages[3].is_empty())
    assert("父亲留下的名字" not in str(panel.data.pages))
    Run.Growth.prepare(game.army)
    game.campaign.initial = {"army":game.army.duplicate(true)}
    hero.level = 15
    hero.bag = [{"supply":"potion"}]
    hero.armor = "leather"
    Run.Gear.prepare(hero)
    Run.Gear.apply(hero)
    hero.battle = {"chapter":4, "bonds":{"2":1}}
    hero.arts = {"equipped":["aim","frost"]}
    game.army[1].pos = hero.pos + Vector2i.RIGHT
    game.campaign.company.camp = {"personal":{"records":{"01":{"started":true}}}}
    game.status_reasons = ["耐久不足"]
    var before := game.army.duplicate(true)
    var camp := game.campaign.company.camp.duplicate(true)
    panel.open(game,hero)
    assert(panel.visible and panel.data.member and panel.page == 0)
    assert("皮盾" in str(panel.data.pages[1]) and "基础药" in str(panel.data.pages[1]))
    assert("精准斩" in str(panel.data.pages[2]) and "寒锋" in str(panel.data.pages[2]))
    assert("生效中" in str(panel.data.pages[3]))
    assert("父亲留下的名字" in str(panel.data.pages[4]))
    assert("本章进度" in str(panel.data.pages[4]))
    for i: int in 5:
        assert(panel.page == i)
        await shot(str(i))
        press(panel,JOY_BUTTON_DPAD_RIGHT)
    assert(panel.page == 0)
    game.hud.bindings.pad[5] = JOY_BUTTON_Y
    assert(panel._hint("back") == "Y")
    press(panel,JOY_BUTTON_LEFT_SHOULDER)
    assert(panel.data.unit.id == 3 and "耐久不足" not in str(panel.data.pages))
    press(panel,JOY_BUTTON_RIGHT_SHOULDER)
    assert(panel.data.unit.id == 1 and "耐久不足" in str(panel.data.pages))
    press(panel,JOY_BUTTON_B)
    assert(not panel.visible and game.closes == 1)
    assert(game.army == before and game.campaign.company.camp == camp and game.mode == "status")
    game.status_reasons = []
    panel.open(game,game.army[3])
    press(panel,JOY_BUTTON_LEFT_SHOULDER)
    assert(panel.data.unit.id == 106 and not panel.data.member)
    await shot("enemy")
    var tap := InputEventScreenTouch.new()
    tap.pressed = true
    tap.position = panel.buttons["4"].get_center()
    panel._input(tap)
    assert(panel.page == 4 and panel.lines.is_empty())
    var mouse := InputEventMouseButton.new()
    mouse.button_index = MOUSE_BUTTON_RIGHT
    mouse.pressed = true
    panel._input(mouse)
    assert(game.closes == 2)
    var rng := RandomNumberGenerator.new()
    game.campaign = Run.new()
    game.army = game.campaign.begin(10,[],rng)
    panel.open(game,game.army[0])
    assert(not panel.data.member and panel.data.unit.temporary and panel.data.pages[4].is_empty())
    await shot("history")
    game.status_reasons = [{"text":"战技","reason":"已行动"},"体力不足".repeat(80)]
    panel.open(game,game.army[0])
    press(panel,JOY_BUTTON_DPAD_LEFT)
    assert(panel.page == 4)
    panel._turn(2)
    assert(panel.buttons.has("down"))
    press(panel,JOY_BUTTON_DPAD_DOWN)
    assert(panel.offset == 1)
    game.status_reasons = []
    for chapter: int in [0,1,2,3,5]:
        game.campaign = Run.new()
        game.army = game.campaign.begin(chapter,[],rng)
        for actor: Dictionary in game.army:
            panel.open(game,actor)
            assert(panel.data.unit.id == actor.id)
    for id: int in Run.Roster.Data.MEMBERS:
        var u := Run.Roster.make(id,Vector2i.ZERO)
        u.level = 35
        game.army = [u]
        panel.open(game,u)
        assert(panel.data.member and panel.data.pages[2].size() >= 5)
        assert(not panel.buttons.has("next"))
    print("M15_STATUS_OK ", DisplayServer.get_name(), " ", OS.get_user_data_dir())
    quit()
