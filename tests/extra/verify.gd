extends SceneTree

const Atlas = preload("res://assets/extra/atlas.gd")
const Maps = preload("res://core/contracts/frontier.gd")
const CHAPTERS := [101,102,103,104,105,106,107,108,111,112,113,114,115,116]
const STAGES := ["vengeance","evidence","tomb","village","ward","workshop","summit",
    "convoy","woodland","crossing","blizzard","harbor","siege","relic"]
const MOUNTS := ["horse","ostrich","wolf","deer","rhino","pegasus","wyvern","griffin"]
const ALIASES := ["charger","redwing","snowwolf","stag","horn","sky","drake","talon"]
const KINDS := ["sword","lance","axe","bow","fist","magic","staff","dragon"]
const HEROES := [2,16,30,19,22,31,21,15]
const ARMS := [0,3,1,5,2,6,1,0]
const POSES := ["idle","idle","walk","walk","walk","walk","attack","attack","attack","attack","hurt","hurt"]
const PHASES := [0.0,0.5,0.0,0.25,0.5,0.75,0.0,0.25,0.5,1.0,0.0,0.6]
var board := Node2D.new()
var page := 0
var failed := false
var rows: Array = Maps.rows(2)


func check(ok: bool, msg: String) -> void:
    if not ok:
        failed = true
        push_error(msg)


func _initialize() -> void:
    root.add_child(board)
    board.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    rows[1] = ".f..##..rr.##=##..ff"
    rows[12] = "rrbrrrrrrrr..=..=..f"
    for chapter in [-1, 100, 109, 110, 117]:
        check(Atlas.field(rows,chapter) == null and Atlas.backdrop(chapter) == null, "章节范围")
    for grid: Array in [[],[""],["..","."],["X"],[null],["f\nr"]]:
        check(Atlas.field(grid,101) == null, "地图契约")
    check(Atlas.field(["=b="],112).get_size() == Vector2(96,32), "单行地图")
    var changed: Array = rows.duplicate()
    changed[4] = changed[4].replace("bb","rr")
    var fields: Dictionary = {}
    var scenes: Dictionary = {}
    for i in 14:
        var c: int = CHAPTERS[i]
        var tex := Atlas.field(rows,c)
        var bg := Atlas.backdrop(c)
        check(bg.resource_path.get_file() == STAGES[i]+".png", "章节匹配")
        check(bg.get_size() == Vector2(640,360) and tex.get_size() == Vector2(640,480), "尺寸")
        var image := tex.get_image()
        scenes[bg.get_image().get_data().hex_encode().sha256_text()] = true
        fields[image.get_data().hex_encode().sha256_text()] = true
        var after := Atlas.field(changed,c).get_image()
        for y in rows.size():
            for x in rows[y].length():
                var tile := Atlas._tile(rows,x,y)
                var ch: String = ["","=","r","b"][tile.y]
                if tile.y == 0:
                    ch = ".f#"[mini(2,tile.x/4)]
                check(ch == rows[y][x], "格子类型")
                var inset := 6 if ch == "=" else 0
                var dst := Rect2i(x*32,y*32,32,32).grow(-inset)
                var src := Rect2i(tile.x*32,(tile.y+4*i)*32,32,32).grow(-inset)
                var data := image.get_region(dst).get_data()
                check(data == Atlas.TERRAIN.get_region(src).get_data(), "像素映射")
                check((data != after.get_region(dst).get_data()) ==
                    (y == 4 and x >= 7 and x <= 10), "桥面和引道")
        check(tex == Atlas.field(rows.duplicate(),c), "回溯")
    check(fields.size() == 14 and scenes.size() == 14, "独立场景")
    check(Atlas._cache.size() == 8, "地图缓存")
    print("14 maps, 4200 cells, 14 backdrops, bridge changes and rollback")
    _layers()
    board.draw.connect(_paint)
    _capture.call_deferred()


func _layers() -> void:
    for mount: Variant in ["","bird","other",true,{},null]:
        check(not Atlas.draw_rider(board,{"mount":mount},Vector2.ZERO,"idle",0), "非骑乘回退")
    for j in 8:
        check(Atlas.MOUNTS[MOUNTS[j]] == j and Atlas.MOUNTS[ALIASES[j]] == j, "别名")
    for id in range(1,35):
        check(Atlas._uniform({"id":id},false) == id-1, "角色行")
        check(Atlas._uniform({"sprite":"hero_%02d" % id},true) == id-1, "角色精灵行")
    check(Atlas._uniform({"sprite":"roland"},false) == 1, "原有精灵")
    check(Atlas._uniform({"id":150},true) == 35, "敌军骑手")
    var sheet := Atlas.RIDERS.get_image()
    check(sheet.get_size() == Vector2i(576,2080), "骑乘图集尺寸")
    for row in 52:
        for f in 12:
            var part := sheet.get_region(Rect2i(48*f,40*row,48,40))
            var bounds := part.get_used_rect()
            check(bounds.has_area() and bounds.end.y <= 35, "动作边界")
            check(Atlas._frame(POSES[f],PHASES[f]) == f, "姿势")
    for m in 8:
        for k in 8:
            var unique: Dictionary = {}
            for f in 12:
                var frame := sheet.get_region(Rect2i(48*f,40*m,48,40))
                for row: int in [7+HEROES[m],44+k]:
                    frame.blend_rect(sheet,Rect2i(48*f,40*row,48,40),Vector2i.ZERO)
                unique[frame.get_data().hex_encode().sha256_text()] = true
            check(unique.size() == 12, "重复帧 %s %s" % [MOUNTS[m],KINDS[k]])
    print("624 layer frames, 34 heroes, 16 mount keys, 8 x 8 x 12 composite frames")


func rider(m: int, k: int, f: int, pos: Vector2, reverse: bool = false) -> void:
    var unit := {"mount": ALIASES[m] if reverse else MOUNTS[m],
        "kind":KINDS[k], "team":int(reverse), "id":HEROES[m]}
    var original := unit.duplicate()
    check(Atlas.draw_rider(board,unit,pos,POSES[f],PHASES[f]), "骑乘绘制")
    check(unit == original, "绘制只读")


func _paint() -> void:
    if page < 14:
        var c: int = CHAPTERS[page]
        board.draw_texture(Atlas.field(rows,c),Vector2(0,120))
        board.draw_texture(Atlas.backdrop(c),Vector2(640,180))
        var a := page%8
        var b := (page+3)%8
        rider(a,ARMS[a],2,Vector2(240,264))
        rider(b,ARMS[b],0,Vector2(336,264),true)
        board.draw_set_transform(Vector2(640,180),0,Vector2.ONE*4)
        rider(a,ARMS[a],7,Vector2(53,58))
        rider(b,ARMS[b],0,Vector2(107,58),true)
    elif page == 14:
        board.draw_set_transform(Vector2.ZERO,0,Vector2.ONE*2)
        for m in 8:
            for f in 12:
                rider(m,ARMS[m],f,Vector2(34+52*f,26+44*m))
    else:
        for m in 8:
            for k in 8:
                var pos := Vector2(46+k*155,50+m*86)
                rider(m,k,7,pos)
                rider(m,k,7,pos+Vector2(71,0),true)


func _capture() -> void:
    if DisplayServer.get_name() == "headless":
        page = 15
        board.queue_redraw()
        await process_frame
        await process_frame
    else:
        var folder := ProjectSettings.globalize_path("res://../tests/extra/captures/")
        check(DirAccess.make_dir_recursive_absolute(folder) == OK, folder)
        var overview := Image.create_empty(1280,960,false,Image.FORMAT_RGB8)
        for i in 16:
            page = i
            board.queue_redraw()
            await RenderingServer.frame_post_draw
            var image := root.get_texture().get_image()
            check(image.get_size() == Vector2i(1280,720), "实际窗口")
            var name: String = STAGES[i] if i < 14 else ["actions","weapons"][i-14]
            check(image.save_png(folder+name+".png") == OK, "截图")
            if i < 14:
                var crop := image.get_region(Rect2i(0,120,1280,480))
                crop.convert(Image.FORMAT_RGB8)
                crop.resize(640,240,Image.INTERPOLATE_NEAREST)
                overview.blit_rect(crop,Rect2i(0,0,640,240),Vector2i(i%2*640,i/2%4*240))
                if i in [7,13]:
                    var h := 960 if i == 7 else 720
                    var summary := overview.get_region(Rect2i(0,0,1280,h))
                    check(summary.save_png(folder+"overview%d.png" % i) == OK, "总览")
            if i == 15:
                for m in 8:
                    var frames: Dictionary = {}
                    for k in 8:
                        var rect := Rect2i(22+k*155,28+m*86,48,40)
                        var left := image.get_region(rect)
                        rect.position.x += 71
                        var right := image.get_region(rect)
                        right.flip_x()
                        check(left.get_data() == right.get_data(), "左右朝向")
                        frames[left.get_data().hex_encode().sha256_text()] = true
                    check(frames.size() == 8, "八类武器")
        print(folder)
    quit(1 if failed else 0)
