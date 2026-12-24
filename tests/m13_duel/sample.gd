extends SceneTree

const Duel = preload("res://battle/duel/duel.gd")
const Puppet = preload("res://battle/duel/puppet.gd")
const Trial = preload("res://core/contracts/trial.gd")
const LIMITS := {"idle":[6,8],"dash":[6,10],"attack":[12,18],"critical":[24,36],
    "dodge":[6,10],"block":[5,8],"hurt":[6,10],"return":[6,10],"defeat":[10,16]}
var rig := Puppet.new()
var stage := Node2D.new()
var failed := false
var action := "idle"
var step := 0
var mounted := false
var snapshots := 0
var cues: Array[String] = []
var complete := 0


func _initialize() -> void:
    run.call_deferred()


func check(value: bool, msg: String) -> void:
    if not value:
        push_error(msg)
        failed = true


func paint() -> void:
    for i in 8:
        var actor := {"sprite":"hero_%02d" % (i+1),"kind":Puppet.Atlas.KINDS[i],
            "team":0,"mount":Puppet.VARIANTS[i] if mounted else ""}
        var pos := Vector2(136+320*(i%4),322+350*floori(i/4.0))
        rig.draw(stage,actor,pos,0.66,action,(step+0.5)/Puppet.FRAMES[action],1.0)


func capture(tag: String) -> Image:
    await process_frame
    if DisplayServer.get_name() == "headless": return null
    await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    if tag != "":
        check(image.save_png("user://stage-"+tag+".png")==OK,tag)
        snapshots += 1
    return image


func run() -> void:
    root.add_child(stage)
    stage.draw.connect(paint)
    for id in range(1,35):
        check(Puppet.costume({"sprite":"hero_%02d"%id})==id-1,"uniform")
    for key: String in Puppet.Atlas.MOUNTS:
        check(Puppet.mount_id({"mount":key})==Puppet.Atlas.MOUNTS[key],key)
    for i in 8:
        check(Puppet.mount_id({"mount":Puppet.VARIANTS[i]})==i,"mount")
    for riding in [false,true]:
        mounted = riding
        for key: String in LIMITS:
            action = key
            var count: int = Puppet.FRAMES[key]
            check(count>=LIMITS[key][0] and count<=LIMITS[key][1],key)
            var seen: Array[Dictionary] = []
            for i in 8:
                seen.append({})
            for n in count:
                step = n
                check(Puppet.frame(key,(n+0.5)/count)==n,"frame index")
                stage.queue_redraw()
                var tag := ("mount-" if mounted else "") + key
                var image := await capture(tag if n==floori(count*0.5) else "")
                if image:
                    for i in 8:
                        var area := Rect2i(i%4*320,floori(i/4.0)*350,320,350)
                        seen[i][hash(image.get_region(area).get_data())] = true
            if DisplayServer.get_name() != "headless":
                for i in 8:
                    check(seen[i].size()==count,"%s %s mounted=%s distinct %s" %
                        [key,Puppet.Atlas.KINDS[i],mounted,seen[i].size()])
    stage.hide()
    var duel := Duel.new()
    var board := Node2D.new()
    root.add_child(board)
    root.add_child(duel)
    board.position = Vector2(104,52)
    board.scale = Vector2.ONE*1.55
    var original := board.transform
    var roster := Trial.roster()
    var a: Dictionary = roster[0]
    var b: Dictionary = roster[3]
    var events := []
    for damage in [-1,0,5,13]:
        events.append({"source":a.id,"target":b.id,"damage":maxi(0,damage),
            "hit":damage>=0,"crit":damage==13})
    board.draw.connect(func() -> void:
        duel.art.draw_field(board,Trial.ROWS)
        for unit: Dictionary in roster:
            if unit.id != a.id and unit.id != b.id:
                duel.art.draw_unit(board,unit,Vector2(unit.pos)*32+Vector2(16,16),"idle",0)
    )
    var before := hash([roster,events])
    duel.impact.connect(func(kind: String, _crit: bool) -> void: cues.append(kind))
    duel.finished.connect(func() -> void: complete += 1)
    for quiet in [false,true]:
        cues.clear()
        duel.reduced = quiet
        duel.play(board,a,b,events,quiet)
        duel.set_process(false)
        check(duel.cells[0]==board.to_global(Vector2(a.pos)*32+Vector2(16,16)),"entry")
        duel._process(0.4/duel.speed)
        check((board.transform==original)==quiet,"camera")
        await capture("entry-map" if not quiet else "quiet-entry")
        for i in 4:
            var beat := duel.beats[i]
            var at := beat.release + (beat.end-beat.release)*(0.53 if i==3 else 0.08)
            duel._process((at-duel.elapsed)/duel.speed)
            await capture(("quiet-" if quiet else "")+["miss","guard","hurt","collapse"][i])
        check(cues==["sword","sword","glint","sword"],"impact order")
        duel._process((duel.ending+0.34-duel.elapsed)/duel.speed)
        await capture("return-map" if not quiet else "quiet-return")
        if quiet:
            duel.skip()
        else:
            duel._process(1)
        duel.skip()
        check(board.transform==original and not duel.visible,"restore")
        check(hash([roster,events])==before,"presentation mutated state")
    check(complete==2,"finish once")
    if not failed:
        print("STAGE_OK 8 weapons x 2 lineups x 106 frames, screenshots ",snapshots)
    quit(int(failed))
