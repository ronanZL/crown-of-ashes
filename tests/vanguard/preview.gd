extends SceneTree

const Actors = preload("res://assets/vanguard/actors.gd")
const Art = preload("res://assets/pixel_art.gd")
const Chapters = preload("res://content/chapters.gd")
const Roster = preload("res://progression/roster.gd")
const DIRS := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const POSES := ["idle","hover","ready","start","walk","stop","hurt","attack"]
var board := Node2D.new()
var art := Art.new()
var units: Array = Chapters.chapter(0).army
var page := 0


func _initialize() -> void:
    root.content_scale_size = Vector2i(1280, 800)
    root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
    board.scale = Vector2(2,2)
    board.draw.connect(_paint)
    root.add_child(board)
    _capture.call_deferred()


func _paint() -> void:
    if page == 0:
        art.draw_field(board, Chapters.Maps.PALACE)
        for u: Dictionary in units:
            var center := Vector2(u.pos) * 32 + Vector2(16,16)
            Actors.draw(board, art, u, center, "idle", 0.2, Vector2i.RIGHT if u.team == 0 else Vector2i.LEFT, {"chapter":0})
            board.draw_rect(Rect2(center + Vector2(-12,11),Vector2(24,4)),Color.BLACK)
            board.draw_rect(Rect2(center + Vector2(-11,12),Vector2(22,2)),Color.CORNFLOWER_BLUE if u.team==0 else Color.RED)
    else:
        for j in 10:
            for i in 12:
                var u: Dictionary = Roster.make(1 + (j*12+i)%34, Vector2i.ZERO)
                var p := "ready"
                if j < 4:
                    u = units[[0,1,2,3][j]]
                    p = "start" if i < 6 else "walk"
                elif j >= 8:
                    u.mount = Actors.MOUNTS.keys()[i%8]
                    u.kind = Actors.Extra.KINDS[i%8]
                    p = "attack" if j==8 else "hurt"
                var center := Vector2(20+i*40,24+j*40)
                board.draw_rect(Rect2(center-Vector2(19,21),Vector2(38,38)),Color("474156"))
                Actors.draw(board,art,u,center,p,(i%6+0.25)/6.0,DIRS[0 if i<6 and j<4 else i%4],{"chapter":3})
    for j in 8:
        for i in 4:
            var u: Dictionary = units[[0,1,2,3,4,6,0,1][j]].duplicate()
            if j == 6:
                u.hp = 1
            var center := Vector2(500+i*40,26+j*49)
            board.draw_rect(Rect2(center-Vector2(19,22),Vector2(38,42)),Color("353146"))
            Actors.draw(board,art,u,center,"walk" if page == 0 else POSES[j],0.45,DIRS[i],{"chapter":0})


func _capture() -> void:
    root.size = root.content_scale_size
    await process_frame
    var unique := {}
    for id in range(1,35):
        var u := Roster.make(id,Vector2i.ZERO)
        var hero := Actors._identity(u)
        unique[hero] = true
        assert(hero == id-1)
        assert((Actors._mount(u,hero)>=0) == (u.flying or u.mounted))
    assert(unique.size()==34)
    for key: String in Actors.MOUNTS:
        assert(Actors._mount({"mount":key},0) == Actors.MOUNTS[key])
    var old := units.duplicate(true)
    for index in 2:
        page = index
        board.queue_redraw()
        if DisplayServer.get_name() == "headless":
            await process_frame
            await process_frame
        else:
            await RenderingServer.frame_post_draw
            var path := OS.get_environment("TEMP").path_join("vanguard%d.png" % page)
            var capture := root.get_texture().get_image()
            assert(capture.get_size() == Vector2i(1280,800))
            if index == 0:
                for row in 6:
                    var silhouettes := {}
                    for direction in 4:
                        var region := Rect2i(962+80*direction,8+98*row,76,84)
                        silhouettes[hash(capture.get_region(region).get_data())] = true
                    assert(silhouettes.size() == 4)
            var result := capture.save_png(path)
            assert(result == OK)
            print(path)
    assert(old == units)
    print("Vanguard OK")
    quit()
