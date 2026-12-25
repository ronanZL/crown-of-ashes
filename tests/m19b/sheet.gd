extends SceneTree

const Arena = preload("res://arena/selector.gd")
const Prince = preload("res://battle/duel/prince.gd")
const Rhythm = preload("res://battle/duel/rhythm.gd")
var artists: Array[Prince] = []
var canvas := Node2D.new()
var font := SystemFont.new()


func _initialize() -> void:
    call_deferred("run")


func run() -> void:
    root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
    root.size = Vector2i(1280,1050)
    canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    font.font_names = PackedStringArray(["Microsoft YaHei","SimHei"])
    root.add_child(canvas)
    var arena := Arena.new()
    arena.mount = 1
    for i in 8:
        arena.weapon = i
        var art := Prince.new()
        art.select_actor(arena.fighter(),Prince.EDGE)
        if not art.modern():
            push_error("动作库缺失 "+Arena.KINDS[i])
            quit(1)
            return
        artists.append(art)
    canvas.draw.connect(paint)
    canvas.queue_redraw()
    await process_frame
    await RenderingServer.frame_post_draw
    var code := root.get_texture().get_image().save_png("user://weapons.png")
    print("M19B_SHEET ",code)
    quit(code)


func paint() -> void:
    canvas.draw_rect(Rect2(0,0,1280,1050),Color("0e1524"))
    for i in 8:
        var pos := Vector2(12+632*(i%2),12+258*floori(i/2.0))
        var kind: String = Arena.KINDS[i]
        var art := artists[i]
        var beat := Rhythm.new(kind,{"bank":true,"hit":true,"crit":true},0)
        canvas.draw_rect(Rect2(pos,Vector2(624,250)),Color("222e46") if i%3 else Color("343046"))
        canvas.draw_string(font,pos+Vector2(16,30),Arena.TITLES[i].split("　")[0]+"  /  "+Arena.Roster.Data.MEMBERS[art.hero].name,HORIZONTAL_ALIGNMENT_LEFT,300,19,Color("ffce84"))
        canvas.draw_line(pos+Vector2(16,220),pos+Vector2(607,220),Color("637590"))
        for j in 3:
            var at := pos+Vector2([91,283,457][j],220)
            art.draw(canvas,at,0.405,1.0,"idle" if j==0 else "critical",0,beat,[0.0,0.30,0.47][j],"",0,true)
