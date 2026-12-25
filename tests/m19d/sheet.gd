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
    root.size = Vector2i(1440,1314)
    canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    font.font_names = PackedStringArray(["Microsoft YaHei","SimHei"])
    root.add_child(canvas)
    var arena := Arena.new()
    arena.mount = 1
    for i in 10:
        arena.actor = i+1
        arena.weapon = i if i<8 else 0
        var art := Prince.new()
        art.select_actor(arena.fighter(),Prince.EDGE)
        if not art.prepare_responses():
            push_error("动作库缺失 "+Arena.KINDS[arena.weapon])
            quit(1)
            return
        artists.append(art)
    canvas.draw.connect(paint)
    canvas.queue_redraw()
    await process_frame
    await RenderingServer.frame_post_draw
    var code := root.get_texture().get_image().save_png("user://defense.png")
    print("M19D_SHEET ",code)
    quit(code)


func paint() -> void:
    canvas.draw_rect(Rect2(0,0,1440,1314),Color("0e1524"))
    var tags := ["偏转格挡","侧仰避刺","重创","低身闪避","架势防御","撤步闪避","轻伤","倒地","重甲卸力","反击预备"]
    var clips := ["parry","lean","heavy","duck","shield","step","light","fall","armor","ready"]
    for i in 10:
        var pos := Vector2(12+712*(i%2),12+260*floori(i/2.0))
        var art := artists[i]
        var beat := Rhythm.new("sword",{"hit":true,"crit":false},0)
        canvas.draw_rect(Rect2(pos,Vector2(704,252)),Color("222e46") if i%3 else Color("343046"))
        var title: String = Arena.Roster.Data.MEMBERS[art.hero].name+"   /   "+tags[i]
        canvas.draw_string(font,pos+Vector2(20,32),title,HORIZONTAL_ALIGNMENT_LEFT,360,20,Color("ffce84"))
        canvas.draw_line(pos+Vector2(16,222),pos+Vector2(688,222),Color("637590"))
        var peak := 0.32 if i in [2,6,8] else (0.68 if i==7 else 0.50)
        for j in 3:
            var at := pos+Vector2([108,340,560][j],222)
            art.draw(canvas,at,0.45,1.0,clips[i],[0,peak*0.6,peak][j],beat,0,"",0,true)
