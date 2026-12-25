extends SceneTree

const Prince = preload("res://battle/duel/prince.gd")
const Rhythm = preload("res://battle/duel/rhythm.gd")
const GOLD := Color("f8cb83")
const PAPER := Color("f2eee3")
var cuts := "--cuts" in OS.get_cmdline_user_args()
var art := Prince.new()
var canvas := Node2D.new()
var font := SystemFont.new()


func _initialize() -> void:
    run.call_deferred()


func run() -> void:
    if DisplayServer.get_name()=="headless":
        quit(1)
        return
    font.font_names = PackedStringArray(["Microsoft YaHei","SimHei"])
    root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
    root.size = Vector2i(1280,860)
    canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    art.prepare(Prince.EDGE)
    root.add_child(canvas)
    canvas.draw.connect(paint)
    await process_frame
    await RenderingServer.frame_post_draw
    var result := root.get_texture().get_image().save_png("user://d18-cuts.png" if cuts else "user://d18-sheet.png")
    if result==OK: print("M18D_SHEET_OK")
    quit(result)


func label(text: String, x: float, y: float, size: int, color: Color) -> void:
    canvas.draw_string(font,Vector2(x,y),text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)


func paint() -> void:
    canvas.draw_rect(Rect2(0,0,1280,860),Color("0e1728"))
    canvas.draw_rect(Rect2(32,24,4,33),GOLD)
    label("艾德里安    /    单手剑",54,51,26,PAPER)
    label("M18-D      动作原帧",1058,48,18,GOLD)
    for i in 3:
        var y := 79+i*255
        var color := [Color("263857"),Color("383756"),Color("aabbd4")][i] as Color
        canvas.draw_rect(Rect2(32,y,1216,247),color)
        var dark := Color("16223b")
        var rows := ["01   普攻斜斩","02   反向追击","03   剪影对照"] if cuts else ["01   斜砍","02   暴击突刺","03   剪影对照"]
        label(rows[i],55,y+33,19,dark if i==2 else GOLD)
        canvas.draw_line(Vector2(51,y+210),Vector2(1228,y+210),Color("75819e"),1)
        var captions: Array = [["抬剑","踏步","斜切","顺势收剑"],["屈肘","扭腰蓄力","蹬地","弓步命中"],["挥砍蓄势","挥砍命中","突刺蓄势","突刺命中"]][i]
        if cuts:
            captions = [["转腰","落剑","命中","压低收势"],["承接","回旋","横斩","收剑"],["斜斩命中","低位衔接","反向挥出","追击命中"]][i]
        for j in 4:
            var thrust := i==1 or (i==2 and j>=2)
            var key := "critical" if thrust else "strike"
            var beat := Rhythm.new("sword",{"crit":thrust,"hit":true,"one_hand":true},0)
            var p: float = [[0.22,0.4,0.6,0.78],[0.10,0.36,0.546,0.60],[0.4,0.6,0.36,0.60]][i][j]
            if cuts:
                beat.cut = "follow" if thrust else "strike"
                key = "attack"
                p = [[0.37,0.546,0.60,0.78],[0,0.38,0.60,0.72],[0.60,0.78,0.515,0.60]][i][j]
            var t := remap(p,0,0.6,0,Rhythm.IMPACT) if p<=0.6 else remap(p,0.6,1,Rhythm.IMPACT,0.87)
            var x := 157+296*j
            art.prepare(Prince.SILHOUETTE if i==2 else Prince.EDGE)
            art.draw(canvas,Vector2(x,y+210),0.48,1.0,key if thrust else "attack",0,beat,t,"",0,true)
            label(captions[j],x-22,y+234,16,dark if i==2 else PAPER)
