# 从仓库根目录运行 godot --headless --path game --script ../tests/map/test_board.gd
# 去掉 --headless 额外验证实际渲染像素。
extends SceneTree

const Board := preload("res://battle/map/board.gd")
const Trial := preload("res://core/contracts/trial.gd")

class ArtProbe extends RefCounted:
    var frames := 0
    var sprites: Dictionary = {}

    func draw_field(canvas: CanvasItem, _rows: Array) -> void:
        frames += 1
        canvas.draw_rect(Rect2(0, 0, 480, 384), Color.BLACK)

    func draw_unit(canvas: CanvasItem, unit: Dictionary, center: Vector2, pose: String, phase: float) -> void:
        sprites[unit.id] = [center, pose, phase]
        canvas.draw_rect(Rect2(center - Vector2(6, 6), Vector2(12, 12)), Color.MAGENTA)


var board := Board.new()
var errors := 0
var checks := 0
var hovers: Array = []
var clicks: Array = []
var units := Trial.roster()
var view := {
    "rows": Trial.ROWS, "units": units, "selected": units[0], "target": units[3],
    "hover_cell": Board.OUT, "moves": [Vector2i(3, 5)], "danger": [Vector2i(1, 5)],
    "attacks": [Vector2i(2, 4)], "path": [Vector2i(2, 5), Vector2i(3, 5)],
}


func _initialize() -> void:
    _run.call_deferred()


func check(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        errors += 1
        push_error(message)


func _routes() -> void:
    var u: Dictionary = Trial.roster()[0]
    var start := Vector2i.ZERO
    var one := Vector2i.RIGHT
    var two := one * 2
    u.pos = start
    u.mov = 2
    check(Board.reachable(u, [u], [".f."]) == [start, one], "步兵入林耗二")
    u.mounted = true
    check(Board.reachable(u, [u], [".f."]) == [start], "骑兵两点不足")
    u.mov = 3
    check(Board.reachable(u, [u], [".f."]) == [start, one], "骑兵入林耗三")
    check(Board.reachable(u, [u], ["fb=."]) == [start, one, two, one * 3], "桥路和平地各一")
    for row: String in [".r.", ".#."]:
        check(Board.path_to(u, two, [u], [row]).is_empty(), "墙和河流阻挡")
    check(Board.path_to(u, Vector2i.ONE, [u], [".#", "r."]).is_empty(), "不能斜走")
    var blocker: Dictionary = Trial.roster()[1]
    blocker.pos = one
    var party := [u, blocker]
    check(Board.reachable(u, party, ["..."]) == [start, two], "穿友不停车")
    check(Board.path_to(u, one, party, ["..."]).is_empty(), "不能以友军为终点")
    check(Board.path_to(u, two, party, ["..."]) == [start, one, two], "路径包含穿越格")
    blocker.team = 1
    check(Board.reachable(u, party, ["..."]) == [start], "敌军阻挡")
    check(Board.path_to(u, two, party, ["..."]).is_empty(), "路径不能穿敌")
    blocker.hp = 0
    check(Board.reachable(u, party, ["..."]) == [start, one, two], "忽略阵亡单位")
    check(Board.reachable(blocker, party, ["..."]).is_empty(), "阵亡者不能移动")
    u.mov = 0
    check(Board.reachable(u, party, ["..."]) == [start], "零移动力")
    check(Board.path_to(u, start, party, ["..."]) == [start], "原地路径")
    check(Board.path_to(u, Board.OUT, party, ["..."]).is_empty(), "越界路径")
    var route := Board.path_to(u, one * 3, party, [".ff.", "...."])
    check(route == [start, Vector2i.DOWN, Vector2i.ONE, Vector2i(2, 1), Vector2i(3, 1), one * 3], "无上限寻低费用绕路")
    for cell: Vector2i in Board.reachable(units[0], units, Trial.ROWS):
        var path := Board.path_to(units[0], cell, units, Trial.ROWS)
        check(path.front() == units[0].pos and path.back() == cell, "实图路径端点")
        var cost := 0
        for i in range(1, path.size()):
            var p: Vector2i = path[i]
            check(p.distance_squared_to(path[i - 1]) == 1, "四向相邻")
            cost += 2 if Trial.ROWS[p.y][p.x] == "f" else 1
        check(cost <= units[0].mov, "实图可达上限")


func _input_cases() -> void:
    board.cell_hovered.connect(func(cell: Vector2i) -> void:
        hovers.append(cell)
        view.hover_cell = cell
        board.refresh(view)
    )
    board.cell_pressed.connect(func(cell: Vector2i) -> void: clicks.append(cell))
    for position: Vector2 in [Vector2(32, 36), Vector2(85, 89), Vector2(86, 90), Vector2(31, 36), Vector2(31, 35)]:
        var motion := InputEventMouseMotion.new()
        motion.position = position
        root.push_input(motion, true)
    check(hovers == [Vector2i.ZERO, Vector2i.ONE, Board.OUT], "缩放、悬停去重与离开")
    for y in 12:
        for x in 15:
            var motion := InputEventMouseMotion.new()
            motion.position = board.position + Vector2(x, y) * 54
            root.push_input(motion, true)
            check(hovers.back() == Vector2i(x, y), "格线映射")
    for position: Vector2 in [Vector2(841, 683), Vector2(842, 683), Vector2(841, 684), Vector2(32, 35)]:
        for button in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
            for pressed in [true, false]:
                var click := InputEventMouseButton.new()
                click.position = position
                click.pressed = pressed
                click.button_index = button
                root.push_input(click, true)
    check(clicks == [Vector2i(14, 11)], "仅地图内左键按下")


func _pixels() -> void:
    units[3].hp = 9
    board.refresh(view)
    await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    check(image.get_pixel(167, 333).is_equal_approx(Color.MAGENTA), "路径未覆盖角色")
    check(image.get_pixel(160, 357).is_equal_approx(Color.BLACK), "满血默认隐藏血条")
    check(image.get_pixel(113, 465).is_equal_approx(Color.BLACK), "已行动满血默认隐藏血条")
    check(image.get_pixel(375, 249).is_equal_approx(Board.RED), "受伤敌人显示红色血条")
    check(image.get_pixel(391, 249).is_equal_approx(Board.INK), "半血保留右半空槽")
    check(image.get_pixel(100, 320).r > 0.1, "危险格")
    var move := image.get_pixel(205, 320)
    check(absf(move.b - 0.25) < 0.01 and move.b > move.g and move.g > move.r, "移动格淡蓝底色")
    check(image.get_pixel(167, 279).r > 0.1, "攻击格")
    check(image.get_pixel(198, 333).r > 0.8, "路径线")
    check(image.get_pixel(144, 310).r > 0.8, "选中角标")
    check(image.get_pixel(113, 441).is_equal_approx(Color.MAGENTA), "已行动角色保留原色")
    check(image.get_pixel(130, 425).g > 0.6, "已行动勾标")
    view.show_bars = true
    board.refresh(view)
    await RenderingServer.frame_post_draw
    image = root.get_texture().get_image()
    check(image.get_pixel(160, 357).is_equal_approx(Board.BLUE), "开启常显后我方满血条为蓝色")
    check(image.get_pixel(113, 465).is_equal_approx(Board.BLUE), "已行动满血常显保留阵营色")
    check(image.get_pixel(160, 354).is_equal_approx(Color.BLACK), "细血条让出脚部")
    view.erase("show_bars")
    units[3].hp = units[3].max_hp
    board.refresh(view)


func _run() -> void:
    _routes()
    board.position = Vector2(32, 36)
    board.scale = Vector2.ONE * 1.6875
    root.add_child(board)
    units[1].acted = true
    board.refresh(view)
    await process_frame
    _input_cases()
    var probe := ArtProbe.new()
    board.set_art(probe)
    await process_frame
    check(probe.frames > 0 and probe.sprites.size() == 9, "绘制地形和九人")
    if DisplayServer.get_name() != "headless":
        await _pixels()
    var path: Array = view.path
    units[0].pos = path.back()
    board.play_move(1, path, 1)
    board.set_process(false)
    board._process(0.5)
    await process_frame
    check(probe.sprites[1] == [Vector2(96, 176), "walk", 0.5], "移动中点")
    board.play_move(1, path, 0)
    await process_frame
    check(probe.sprites[1][0] == Vector2(112, 176) and not board.is_processing(), "瞬移")
    units[3].hp = 0
    var event := {"source": 1, "target": 101, "damage": 18, "hit": true, "crit": true}
    var snapshot := units.duplicate(true)
    board.play_strike(event, 1)
    board.set_process(false)
    board._process(0.35)
    await process_frame
    check(probe.sprites[1][1] == "attack" and probe.sprites[101][1] == "hurt", "致命暴击仍有受击姿势")
    probe.sprites.clear()
    board._process(0.7)
    await process_frame
    check(not probe.sprites.has(101) and units == snapshot, "动画结束隐去阵亡者，不改状态")
    units[3].hp = 18
    event.merge({"hit": false, "crit": false, "damage": 0}, true)
    board.play_strike(event, 1)
    board.set_process(false)
    board._process(0.4)
    await process_frame
    check(probe.sprites[101][0].y != 112 and probe.sprites[101][1] == "idle", "闪避侧移")
    board.play_strike(event, 0)
    await process_frame
    check(not board.is_processing() and probe.sprites[101][0] == Vector2(208, 112), "瞬时攻击")
    print("board checks=", checks, " failures=", errors)
    quit(int(errors > 0))
