extends SceneTree

const Faces = preload("res://assets/portraits/atlas.gd")
const Folio = preload("res://ui/folio.gd")
const Roster = preload("res://progression/roster.gd")
var failures := 0
var hashes := {}
var page := 0
var canvas := Node2D.new()
var font := SystemFont.new()


func _initialize() -> void:
    run.call_deferred()


func verify(ok: bool, label: String) -> void:
    if not ok:
        failures += 1
        push_error(label)


func paint() -> void:
    canvas.draw_rect(Rect2(0,0,1280,720),Color("101929"))
    for j in 6:
        var id := page*6+j+1
        if id>Faces.COUNT: break
        var xy := Vector2(17+j%3*420,23+floori(j/3.0)*349)
        var u := Roster.make(id,Vector2i.ZERO)
        canvas.draw_rect(Rect2(xy,Vector2(405,327)),Color("26374c"))
        canvas.draw_rect(Rect2(xy,Vector2(405,48)),Color("192437"))
        canvas.draw_string(font,xy+Vector2(16,32),"%02d  %s" % [id,u.name],HORIZONTAL_ALIGNMENT_LEFT,250,23,Color("ffd784"))
        canvas.draw_string(font,xy+Vector2(209,31),u.role,HORIZONTAL_ALIGNMENT_RIGHT,176,18,Color("99dfef"))
        for side in 2:
            var tex := Faces.display(id,"neutral" if side==0 else "critical",false)
            var height := 201.0*tex.get_height()/tex.get_width()
            canvas.draw_texture_rect(tex,Rect2(xy+Vector2(side*202,266-height),Vector2(201,height)),false)
        canvas.draw_rect(Rect2(xy+Vector2(0,266),Vector2(405,61)),Color("162234"))
        canvas.draw_string(font,xy+Vector2(0,302),Faces.CRIES[id-1],HORIZONTAL_ALIGNMENT_CENTER,405,19,Color("f0eadc"))


func run() -> void:
    var f := Folio.new()
    for id in range(1,35):
        verify(f.hero==id,"循环")
        for n in f.SCENES.size():
            f.scene = n
            var show := f.sample()
            verify(show.a.id==id and show.a.id!=show.b.id and show.events[0].source==id,str(id,n))
        var tex := Faces.display(id,"neutral",false) as AtlasTexture
        var sheet := tex.atlas.get_image()
        verify(sheet!=null and sheet.detect_alpha()!=Image.ALPHA_NONE,str(id))
        for mood: String in Faces.EXPRESSIONS:
            var raw := Faces.display(id,mood,false) as AtlasTexture
            var framed := Faces.display(id,mood,true)
            verify(absf(framed.get_width()/float(framed.get_height())-6.0/7.0)<0.003,"比例")
            var face := sheet.get_region(Rect2i(raw.region))
            verify(face.get_used_rect().get_area()>face.get_size().x*face.get_size().y*0.45,str(id,mood))
            hashes[hash(face.get_data())] = true
        f.select("folio_next")
    verify(hashes.size()==306 and f.hero==1,"九格独立")
    verify(Faces._studies.size()<=Faces.CACHE_SIZE,"缓存上限")
    if DisplayServer.get_name()!="headless":
        root.add_child(canvas)
        font.font_names = PackedStringArray(["Microsoft YaHei","Noto Sans CJK SC"])
        canvas.draw.connect(paint)
        for n in 6:
            page = n
            canvas.queue_redraw()
            await RenderingServer.frame_post_draw
            verify(root.get_texture().get_image().save_png("user://b18-cast%d.png"%page)==OK,"保存")
    if not failures: print("M18B_CAST_OK ",hashes.size())
    quit(int(failures>0))
