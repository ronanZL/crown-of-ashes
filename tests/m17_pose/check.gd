extends SceneTree

const Puppet = preload("res://battle/duel/puppet.gd")
const KINDS := ["sword","axe","bow","lance","fist","magic","staff","dragon"]
const MODES := ["light","heavy","armor","shield","parry","duck","lean","step","fall","retreat"]

class Probe extends Puppet:
    var grips: Array[Vector2] = []
    var pitch := 0.0
    var hands: Array[Vector2] = []
    var mouth := Vector2.ZERO

    func weapon(kind: String, hand: Vector2, rotation: float) -> void:
        grips.append(hand)
        pitch = rotation
        super.weapon(kind,hand,rotation)

    func piece(column: int, at: Vector2, rotation := 0.0, pivot := GRIP, length := 1.0, far := false) -> void:
        if column==7: hands.append(at)
        if column==13: mouth = at+Vector2(12,-9).rotated(rotation)
        super.piece(column,at,rotation,pivot,length,far)

var stage := Node2D.new()
var page := 0
var failed := false
var samples := 0


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, label: String) -> void:
    if not ok:
        failed = true
        push_error(label)


func pose(kind: String, pos: Vector2, action: String, t: float, team := 0, ride := false,
        mode := "", follow := false, id := 1) -> Vector2:
    var u := {"id":id,"sprite":"hero_%02d"%id,"kind":kind,"team":team,"mounted":ride}
    if id==0: u.rank = "boss"
    var before := hash(u)
    var actor := Probe.new()
    var gap: float = Puppet.Rhythm.PROFILES[kind][5]*(0.78 if ride else 1)
    var attack := action in ["attack","critical"]
    var phase := t/Puppet.RECOVER if attack else t
    var scale := 0.50 if page<3 or page==6 else 0.68
    actor.draw(stage,u,pos,scale,action,phase,1,-1,pos.y-140*scale,true,
        15,0,0,pos.y,0,follow,gap*scale/0.83,0,0,mode)
    samples += 1
    check(hash(u)==before,"unit mutation")
    var origin := actor.base.affine_inverse()*actor.missile_origin
    check(origin.is_finite(),"origin")
    if kind=="lance" and attack and t==0.47:
        var tip := actor.grips[0].round()+Vector2(79,0).rotated(actor.pitch)
        check(absf((actor.base*tip).y-pos.y+140*scale)<1.5,"lance height")
    if kind=="fist" and t==0.47:
        check((actor.grips[0].x>actor.grips[1].x)==follow,"alternate fist")
    if kind=="dragon": check(origin.distance_to(actor.mouth)<0.01,"mouth")
    if kind=="magic": check(origin.is_equal_approx(actor.hands[0].round()),"palm")
    if kind=="staff":
        check(origin.distance_to(actor.grips[0].round()+Vector2(42,0).rotated(actor.pitch))<0.01,"staff")
    if kind=="bow" and t==0.295:
        check(actor.hands[-1].distance_to(actor.grips[0])>32,"draw")
    return origin


func render() -> void:
    stage.draw_rect(Rect2(0,0,1280,720),Color("45435a"))
    if page<3:
        for r in 3:
            var kind: String = KINDS[page*3+r] if page<2 or r<2 else "lance"
            var ride := page==2 and r==2
            for c in 6:
                var t: float = [0.295,0.397,0.47][c%3]
                if kind in ["magic","dragon"]: t = [0.17,0.254,0.47][c%3]
                if kind=="staff": t = [0.22,0.325,0.47][c%3]
                var pos := Vector2(71+c*211,215+r*238)
                stage.draw_line(pos-Vector2(84,0),pos+Vector2(116,0),Color("9592aa"))
                pose(kind,pos,"attack" if c<3 else "critical",t,0,ride,"",c>=3 and kind=="fist")
    elif page==3:
        for n in 10:
            var action: String = ["hurt","hurt","hurt","block","block","dodge","dodge","dodge","defeat","defeat"][n]
            pose("sword",Vector2(130+n%5*246,270+315*floori(n/5.0)),action,
                0.18 if n<3 else (0.69 if n>=8 else 0.45),0,false,MODES[n])
        for team in 2:
            for ride in [false,true]:
                var off := Vector2(-800,-800)
                var a := pose("bow",off,"attack",0.295,team,ride)
                var b := pose("bow",off,"attack",0.365,team,ride)
                check(a.distance_to(b)<0.01,"bow aim")
                pose("lance",off,"critical",0.47,team,ride)
    elif page==4:
        for r in 3:
            for c in 5:
                var kind: String = ["sword","sword","lance"][r]
                pose(kind,Vector2(118+c*244,224+236*r),"critical",
                    [0.18,0.295,0.397,0.47,0.56][c],1,r==2,"",false,r+1)


    elif page==5:
        for r in 3:
            for c in 5:
                var progress := c/4.0
                var unit := {"kind":"lance","team":0,"mounted":r>0,"role":"枪兵"}
                var pos := Vector2(102+c*246,216+r*238)
                var stride := progress if progress<1 else -1.0
                var actor := Probe.new()
                actor.draw(stage,unit,pos,0.56,"attack",progress*0.40/Puppet.RECOVER,
                    1,stride,pos.y-78.4,false,-1,0,0,pos.y,160 if r<2 else 62)
                samples += 1
    else:
        var ids := [0,10,14,16,18,19,20,21,25,26]
        var kinds := ["axe","magic","fist","bow","staff","magic","axe","lance","lance","dragon"]
        for n in ids.size():
            var t := 0.18 if kinds[n] in ["magic","staff","dragon"] else 0.28
            pose(kinds[n],Vector2(158+n%5*242,265+floori(n/5.0)*336),"critical",t,0,false,"",false,ids[n])


func run() -> void:
    root.add_child(stage)
    stage.draw.connect(render)
    for kind: String in ["sword","axe","bow"]:
        var a := Puppet.Keys.new(kind,false,false,0.295)
        var b := Puppet.Keys.new(kind,true,false,0.295)
        check(a.hip.distance_to(b.hip)>4 and a.hand!=b.hand,kind+" critical silhouette")
        var impact := Puppet.Keys.new(kind,true,false,Puppet.I)
        check(impact.release==1 and impact.blend==1,kind+" contact")
    for n in 7:
        page = n
        stage.queue_redraw()
        await process_frame
        await process_frame
        if DisplayServer.get_name()!="headless":
            await RenderingServer.frame_post_draw
            check(root.get_texture().get_image().save_png("user://pose%d.png"%page)==OK,"capture")
    check(samples>=116,"draw callbacks %d"%samples)
    if not failed: print("M17_POSE_OK samples=",samples," user=",OS.get_user_data_dir())
    quit(int(failed))
