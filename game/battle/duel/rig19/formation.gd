extends "res://battle/duel/prince.gd"

const TYPES := {"sword":1,"lance":3,"axe":4,"bow":5,"magic":7}
var facing := 1.0
var riding := false
var grade := 0
var label := ""
var frame := 0

func equip(u: Dictionary) -> bool:
    var mount := Puppet.mount_id(u)
    riding = mount==0
    if mount>0 or (not riding and u.team==0) or not TYPES.has(u.kind): return false
    hero = TYPES[u.kind]
    if riding and (hero==7 or (u.team==0 and u.id!=hero)): return false
    if not riding and hero==1 and u.get("armored",false): hero = 2
    facing = 1.0 if u.team==0 else -1.0
    var group := ("ride" if u.team==0 else "raider") if riding else "foe"
    if u.team!=0:
        grade = clampi(int(u.get("lab_rank",{"elite":1,"captain":2,"leader":2,"boss":3}.get(u.get("rank",""),0))),0,3)
        if not u.has("lab_rank") and u.get("sprite","")=="captain": grade=maxi(2,grade)
    data = Atlas.load_bank("res://assets/rig19/%s%d/"%[group,hero],["idle","strike","critical","fall","ready","parry"],pages)
    if not data: return false
    response_bank = data
    density = EDGE
    return true

func scale_for(size: float) -> float:
    return size*(0.87 if riding else 1.0)

func reach(clip: String,size: float) -> Vector2:
    return tip_at(clip,0.6,scale_for(size))*Vector2(facing,1)

func intercept(beat: Rhythm,clip: String,size: float,y: float) -> Vector2:
    var span: Array = data.CLIPS[clip]
    var row: Array = data.TRACE[int(span[0])+int(span[1]/2)]
    var k := scale_for(size)*268/178
    var base := Vector2(row[0],row[1])*k
    var edge := Vector2(row[2],row[3])*k
    var f := clampf((y-base.y)/(edge.y-base.y),0.02,0.95) if absf(edge.y-base.y)>1 else 0.3
    var point := base.lerp(edge,f)
    # 低位攻击碰不到举高的武器时，以前臂或马颈护盾截住。
    if clip=="shield" or absf(point.y-y)>7 or point.x<24:
        beat.buckler = true
        return Vector2(facing*(100 if riding else 61),y)
    return Vector2(facing*point.x,point.y)

func plan(beat: Rhythm, event: Dictionary, team: int, size: float, reduced: bool) -> void:
    var crit := beat.tier>0
    var clip := "critical" if crit else "strike"
    if beat.follow:
        clip = ("finish" if beat.chain_mode=="double" else "second") if crit else ("miss" if beat.chain_mode=="miss" else "follow")
    elif beat.chain_mode=="riposte": clip = "riposte"
    beat.formation_clip = clip
    if beat.kind not in ["bow","magic"]:
        var tip := reach(clip,size)
        beat.planted[team] = beat.feet[1-team]-tip.x-facing*beat.margin
        beat.distance = absf(beat.planted[team]-beat.feet[team])
    if riding and not reduced and beat.kind!="bow":
        beat.entry = 0.0 if beat.follow else (0.38 if crit else 0.17)
        beat.cue += beat.entry
        beat.contact += beat.entry
        beat.release += beat.entry
        beat.recovery = maxf(beat.recovery+beat.entry,beat.release+0.36)
        beat.end = beat.recovery
        if not event.finishing and not beat.linked:
            beat.withdraw = -facing*minf(93,beat.distance*0.45)
            if absf(beat.withdraw)>5: beat.end += 0.23
    if beat.linked:
        beat.end = beat.recovery
    if grade==3 and crit:
        beat.shake *= 1.2

func paint(c: Node2D, foot: Vector2, size: float, alpha: float, pose: String, p: float,
        beat: Rhythm,t: float,now: float,attack: bool,closing: String,progress: float,reduced: bool) -> void:
    var clip := pose
    if closing!="":
        clip = "flash" if closing=="critical" else closing
        p = progress
    elif attack and now>=beat.start and now<beat.start+beat.entry:
        clip = "rear" if beat.tier>0 else "start"
        p = (now-beat.start)/beat.entry
    elif attack and now>=beat.recovery and absf(beat.withdraw)>5 and now<beat.end:
        clip = "back"
        p = beat.exit_progress(now)
    elif attack and now>=beat.cue and now<=beat.recovery:
        clip = beat.formation_clip
        var loose := Rhythm.BOW_LOOSE if beat.kind=="bow" else Rhythm.IMPACT
        p = remap(t,0,loose,0,0.60) if t<loose else remap(t,loose,1,0.60,0.78 if beat.linked else 1.0)
        if beat.kind=="bow" and t>=loose: p=maxf(p,0.64)
    elif clip in ["retreat","defeat","fall"]:
        clip = "fall"
        alpha *= 1.0-smoothstep(0.74,1,p)
    if not data.CLIPS.has(clip): clip = "idle"
    var span: Array = data.CLIPS[clip]
    frame = roundi(clampf(p,0,1)*(int(span[1])-1))
    label = clip
    var idx := int(span[0])+frame
    var cell: Array = data.FRAMES[idx]
    var factor := scale_for(size)*268/(112 if riding else 136)
    var origin := Vector2(cell[4],cell[5])*factor
    var dims := Vector2(cell[2],cell[3])
    c.draw_set_transform(foot,0,Vector2(1,0.11))
    c.draw_circle(Vector2.ZERO,112 if riding else 49,Color(0.04,0.03,0.09,0.42*alpha))
    c.draw_set_transform(foot.round(),0,Vector2(facing,1))
    if attack and clip==beat.formation_clip:
        outlet = foot+reach(clip,size)
        if not reduced and beat.kind not in ["bow","magic"]:
            trail(c,Vector2.ZERO,scale_for(size)*268/178,beat,p,idx,span[0],alpha)
    var ink: Color = [Color.WHITE,Color("d5eaff"),Color("ffd69b"),Color("ffb19d")][grade]
    ink.a = alpha
    c.draw_texture_rect_region(pages[cell[6]],Rect2(origin.round(),(dims*factor).round()),Rect2(Vector2(cell[0],cell[1]),dims),ink)
    if not attack and beat.buckler and clip in ["shield","parry"]:
        shield(c,beat.guard_point*Vector2(facing,1),p,alpha)
    if grade>0 and clip!="fall":
        var row: Array = data.TRACE[idx]
        var base := Vector2(row[0],row[1])*scale_for(size)*268/178
        var tip := Vector2(row[2],row[3])*scale_for(size)*268/178
        var axis := (tip-base).normalized()
        var gold := Color("ffd765",alpha)
        for i in grade:
            var at := base+axis*(5+i*5)
            c.draw_line(at-axis.orthogonal()*4,at+axis.orthogonal()*4,gold,2)
        if grade==3 and attack and beat.tier>0 and not reduced:
            c.draw_line(base,tip,Color("ff542c",0.65*alpha),6)
            c.draw_line(base,tip,gold,2)
            for j in 8:
                var at := tip.lerp(base,fposmod(now*1.6+j/8.0,1.0))
                c.draw_line(at,at+Vector2(-8,-12-j%4*4),gold,2)
    c.draw_set_transform(Vector2.ZERO)


func shield(c: Node2D,point: Vector2,p: float,opacity: float) -> void:
    var rise := smoothstep(0,0.43,p)*(1-smoothstep(0.60,1,p))
    var center := point+Vector2(-16-14*(1-rise),4+22*(1-rise))
    var alpha := opacity*rise
    var rim := Color("ffd27e",alpha)
    var metal := Color("922d37" if facing<0 else "304a9b",alpha)
    var hull := PackedVector2Array()
    for v in [Vector2(-20,-24),Vector2(3,-36),Vector2(18,-29),Vector2(17,12),Vector2(3,38),Vector2(-18,19)]:
        hull.append(center+v)
    c.draw_colored_polygon(hull,metal)
    hull.append(hull[0])
    c.draw_polyline(hull,Color("101329",alpha),6)
    c.draw_polyline(hull,rim,2)
    c.draw_line(center+Vector2(3,-34),center+Vector2(3,33),rim,3)
    c.draw_line(center+Vector2(-18,-6),center+Vector2(16,-6),rim,3)
    c.draw_circle(center+Vector2(3,-6),7,rim)
    c.draw_circle(center+Vector2(3,-6),4,Color("edfaff",alpha))
