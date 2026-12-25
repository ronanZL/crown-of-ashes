extends SceneTree

const Arena = preload("res://arena/selector.gd")
const Prince = preload("res://battle/duel/prince.gd")
const Rhythm = preload("res://battle/duel/rhythm.gd")
const IDS := [1,2,11]
const NAMES := ["艾德里安","罗兰","凯尔"]
var chart := Node2D.new()
var font := SystemFont.new()
var artists: Array[Prince] = []
var beats: Array[Rhythm] = []
var time := 0.0
var grid := true


func _initialize() -> void:
    call_deferred("run")


func run() -> void:
    root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
    root.size = Vector2i(1440,900)
    font.font_names = PackedStringArray(["Microsoft YaHei","SimHei"])
    chart.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    root.add_child(chart)
    for id: int in IDS:
        var art := Prince.new()
        art.select_actor({"team":0,"id":id,"kind":"sword"},Prince.EDGE)
        if not art.modern():
            quit(1)
            return
        artists.append(art)
        beats.append(Rhythm.new("sword",{"bank":true,"hit":true,"crit":false,"performer":id},0))
    chart.draw.connect(paint)
    chart.queue_redraw()
    await process_frame
    await RenderingServer.frame_post_draw
    if root.get_texture().get_image().save_png("user://swords.png")!=OK:
        quit(1)
        return
    if "--reel" in OS.get_cmdline_user_args():
        grid = false
        DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://sync"))
        for i in 240:
            time = i/60.0-0.5
            chart.queue_redraw()
            await process_frame
            await RenderingServer.frame_post_draw
            if root.get_texture().get_image().save_png("user://sync/%05d.png"%i)!=OK:
                quit(1)
                return
    print("M19C_COMPARE_OK")
    quit()


func text(label: String, x: float, y: float, px: int, color := Color("ffdb92")) -> void:
    chart.draw_string(font,Vector2(x,y),label,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)


func paint() -> void:
    chart.draw_rect(Rect2(0,0,1440,900),Color("10182a"))
    if grid:
        text("步剑  /  个人招式",40,44,23)
        for j in 4:
            text(["对峙","挥剑前","命中","收势"][j],265+j*310,44,21)
    else:
        text("步剑  /  同时起手",40,44,23)
        text("普通攻击     ·     60 FPS",1090,44,20)
    for i in 3:
        var beat := beats[i]
        var y := 62+i*278
        var accent: Color = [Color("8ad4ff"),Color("ffcc89"),Color("ffa1be")][i]
        chart.draw_rect(Rect2(20,y,1400,267),[Color("213656"),Color("35334c"),Color("202f39")][i])
        chart.draw_rect(Rect2(20,y,5,267),accent)
        text(NAMES[i],48,y+55,25,accent)
        text("起手 %.2f 秒"%beat.contact,48,y+92,17,Color("e3e7f1"))
        chart.draw_line(Vector2(185,y+239),Vector2(1392,y+239),Color("627597"))
        if grid:
            for j in 4:
                var phase: float = [0.0,0.26,Rhythm.IMPACT,1.0][j]
                artists[i].draw(chart,Vector2([278,571,835,1260][j],y+239),0.54,1.0,
                    "attack" if j in [1,2] else "idle",0,beat,phase,"cool" if j==3 else "",1,true)
        else:
            var t := beat.phase(time)
            var pos := Vector2(300+460*Rhythm.Style.step(IDS[i],false,t),y+239)
            var progress := clampf((time-beat.end)/maxf(1.16,1.16*Rhythm.Style.tempo(IDS[i]).w),0,1)
            artists[i].draw(chart,pos,0.60,1.0,"attack" if time>=0 and t<0.87 else "idle",0,beat,t,
                "cool" if time>=beat.end else "",progress)
            var hit := time>=beat.contact and time<beat.release
            chart.draw_line(Vector2(930,y+95),Vector2(930,y+210),accent if hit else Color("617184"),5 if hit else 1)
            text(Rhythm.Style.NOTES[IDS[i]],1044,y+90,22,accent)
            text("命中" if hit else ("收势" if time>=beat.end else ("准备" if time<0 else "出招")),1044,y+155,24)
