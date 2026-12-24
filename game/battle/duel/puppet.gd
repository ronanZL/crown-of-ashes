extends RefCounted

const Stance = preload("res://battle/duel/stance.gd")
const Body = preload("res://assets/stage/company.png")
const Weapons = preload("res://assets/stage/arms.png")
const Mounts = preload("res://assets/stage/mounts.png")
const Classes = preload("res://progression/career_data.gd")
const Atlas = preload("res://assets/extra/atlas.gd")
const Rhythm = preload("res://battle/duel/rhythm.gd")
const VARIANTS := ["courier","dune","grey","hart","granite","cloud","ember","bronze_beak"]
const FRAMES := {"idle":8,"dash":8,"attack":16,"critical":30,"dodge":8,"block":6,
    "hurt":8,"return":8,"defeat":14}
const GRIP := Vector2(16,8)
const BELT := Vector2(24,32)
const I := Rhythm.IMPACT
const RECOVER := 0.70

var canvas: Node2D
var base: Transform2D
var row: int
var tint: Color
var missile_origin := Vector2.ZERO


static func mount_id(u: Dictionary) -> int:
    var key: String = u.get("mount","")
    if key in Atlas.MOUNTS:
        return Atlas.MOUNTS[key]
    if key in VARIANTS:
        return VARIANTS.find(key)
    var role: String = u.get("role","")
    if role in Classes.WYVERN: return 6
    if role in Classes.GRIFFIN: return 7
    if role in Classes.PEGASUS: return 5
    if role.begins_with("战狼"): return 2
    if role == "灵术师": return 3
    if role.contains("鸵鸟"): return 1
    if role.contains("犀牛"): return 4
    return 0 if u.get("mounted",false) else -1


static func costume(u: Dictionary) -> int:
    var sprite: String = u.get("sprite","")
    if sprite in Atlas.FIRST: return Atlas.FIRST.find(sprite)
    if sprite.begins_with("hero_"):
        return clampi(sprite.right(2).to_int()-1,0,33)
    if u.team == 0: return 38
    return {"bow":35,"fist":36,"magic":37,"staff":37,"dragon":37}.get(u.kind,34)


static func frame(action: String, progress: float) -> int:
    var count: int = FRAMES[action]
    return clampi(floori(progress*count),0,count-1)


func piece(column: int, at: Vector2, rotation := 0.0, pivot := GRIP, length := 1.0, far := false) -> void:
    var matrix := base * Transform2D(rotation,Vector2(1,length),0,at.round())
    canvas.draw_set_transform_matrix(matrix)
    var color := tint * Color(0.65,0.67,0.78) if far else tint
    canvas.draw_texture_rect_region(Body,Rect2(-pivot,Vector2(64,64)),
        Rect2(column*64,row*64,64,64),color)


func weapon(kind: String, hand: Vector2, angle: float) -> void:
    var index := maxi(0,Atlas.KINDS.find(kind))
    canvas.draw_set_transform_matrix(base * Transform2D(angle,hand.round()))
    canvas.draw_texture_rect_region(Weapons,Rect2(-40,-48,128,96),Rect2(0,index*96,128,96),tint)


# 由脚踝、手腕反推膝肘。跨步最远处允许少量拉伸，保证握把不断开。
func chain(start: Vector2, end: Vector2, leg: bool, far: bool) -> void:
    var reach := end-start
    var segment := 16.0 if leg else 13.0
    var bend := sqrt(maxf(0.0,segment*segment-reach.length_squared()*0.25))
    var joint := start + reach*0.5 + reach.orthogonal().normalized()*bend*(1 if leg else -1)
    var column := 4 if leg else 2
    piece(column,start,(joint-start).angle()-PI/2,GRIP,start.distance_to(joint)/segment,far)
    piece(column+1,joint,(end-joint).angle()-PI/2,GRIP,joint.distance_to(end)/segment,far)
    var toe := clampf((-8-end.y)*0.032,0,0.46) if leg and start.y > -48 else 0.0
    piece(6 if leg else 7,end,toe,GRIP,1,far)


# 每个步幅的前半程脚掌相对地面静止，后半程抬脚迈到下一个支点。
static func footstep(phase: float, span: float) -> Vector2:
    var p := fposmod(phase,1.0)
    if p<0.5:
        return Vector2(span*(1.0-4.0*p),-8)
    var swing := (p-0.5)*2.0
    return Vector2(span*(4.0*smoothstep(0,1,swing)-1.0-2.0*swing),-8-11*sin(PI*swing))


func draw(node: Node2D, u: Dictionary, foot: Vector2, scale: float, action: String,
        progress: float, alpha: float, stride := -1.0, target_y := 425.0, reduced := false,
        hp := -1, ready := 0.0, severity := 0.0, ground := INF, travel := 0.0) -> void:
    canvas = node
    var beast := mount_id(u)
    var riding := beast >= 0
    var kind: String = u.kind
    var role: String = u.get("role","")
    var style := Stance.new(u)
    var tired := 1.0 if hp > 0 and hp*4 <= int(u.get("max_hp",0)) else 0.0
    var direction := 1 if u.team == 0 else -1
    # 关节连续采样，打击定帧由 Rhythm.phase 统一控制。坐骑图集仍按整帧取样。
    var t := clampf(progress,0.0,1.0)
    var crit := action == "critical"
    var attacking := action == "attack" or crit
    if attacking:
        t *= RECOVER
    var running := action in ["dash","return"] or stride >= 0
    var gait_phase := stride if stride>=0 else t
    if action=="return":
        gait_phase = 1.0-t
    var pace := gait_phase*2.0 if running else gait_phase
    var cycle := posmod(floori(pace*8),8)
    var wave := sin(pace*TAU)
    var breathe := cos(pace*TAU)
    var run_weight := smoothstep(0,0.12,gait_phase)*(1.0-smoothstep(0.82,1,gait_phase)) if running else 0.0
    var fall := smoothstep(0.10,1,t) if action == "defeat" else 0.0
    var flinch := sin(PI*(0.15+0.85*t)) if action == "hurt" else 0.0
    var evade := sin(PI*t) if action == "dodge" else 0.0
    var block := sin(PI*t) if action == "block" else 0.0
    var load := smoothstep(0,0.21,t)-smoothstep(0.25,I,t) if attacking else 0.0
    var swing := smoothstep(0.35,I,t)-smoothstep(0.54,RECOVER,t) if attacking else 0.0
    var finish := smoothstep(I,0.59,t)-smoothstep(0.59,RECOVER,t) if attacking else 0.0
    var flourish := (smoothstep(0,0.28,t)-smoothstep(0.28,0.42,t)) if crit else 0.0
    style.flourish(flourish)
    var stance := (1.0-swing)*(1.0-fall)*(1.0-flinch)*(1.0-block)
    var breath := (0.5+0.5*breathe)*tired*stance
    var size := scale*(2.32 if riding else 3.0)
    row = costume(u)
    tint = Color(Color.WHITE,alpha*(1.0-smoothstep(0.70,1.0,fall)))
    base = Transform2D(0,Vector2(size*direction,size),0,foot.round())
    var lift := 0.0 if is_inf(ground) else (ground-foot.y)/size
    var shade := 1.0-smoothstep(0,30,lift)*0.38
    canvas.draw_set_transform_matrix(base * Transform2D(0,Vector2(shade,0.14),0,Vector2(0,lift)))
    canvas.draw_circle(Vector2.ZERO,49 if riding else 27,Color("0f1024",tint.a*0.46*shade))
    # 蓄力压住后脚，出手时重心过前膝，回步以脚尖先着地。
    var weight := 1.0
    match kind:
        "axe": weight = 1.38
        "lance": weight = 1.18
        "fist": weight = 1.25
        "bow": weight = 0.45
        "magic","staff": weight = 0.25
        "dragon": weight = 0.72
    var hip := Vector2(0,-34 + breathe*0.52)
    var back := Vector2(-13,-8)
    var front := Vector2(13,-8)
    front.x += style.spread
    back.x -= style.spread
    if riding:
        var gait := cycle + (8 if running else 0)
        canvas.draw_set_transform_matrix(base * Transform2D(-fall*0.37,Vector2(0,fall*11)))
        canvas.draw_texture_rect_region(Mounts,Rect2(-72,-110,160,120),Rect2(gait*160,beast*120,160,120),tint)
        hip = Vector2(-3-wave*1.5,-59 + wave*(1.5 if running else 0.6)+breathe*0.5)
        hip += Vector2(4*swing-3*load,3*block-3*flourish)
        back = hip+Vector2(5,25)
        front = hip+Vector2(2,24)
    else:
        # 始终至少一脚着地，跨步末端逐渐转为出手姿态。
        hip += Vector2(weight*(9*swing-5*load),weight*(5*load+4*swing)+7*block+6*evade)
        front.x += 6*swing*weight
        front.y -= 4*load*weight
        back.y -= 4*swing*weight
        hip.x += 5*finish*weight
        back.x -= 5*load
        if running:
            var span := clampf(travel/(8.0*size),14,22)
            front = front.lerp(footstep(pace,span),run_weight)
            back = back.lerp(footstep(pace+0.5,span),run_weight)
            hip.y += (2*absf(wave)-1)*run_weight
    hip += style.hips*stance + Vector2(-4*ready,5*ready+3*tired*stance+4*breath)
    hip += Vector2(-6,5)*severity*flinch
    hip += Vector2(-6*flinch-9*fall,4*flinch+(36 if riding else 22)*fall)
    var lean := 0.09 + (-0.15 if action == "return" else 0.27)*run_weight + weight*(0.31*swing - 0.19*load)
    lean += -0.52*flinch-0.56*evade+0.16*block-1.32*fall
    lean += style.lean*stance+0.19*ready+0.22*tired*stance+0.13*breath-0.32*severity*flinch
    if riding: lean += 0.08*breathe*(1.0-swing)
    var shoulder := hip+Vector2(-4,-18).rotated(lean)
    var far := hip+Vector2(6,-18).rotated(lean)
    var neck := hip+Vector2(1,-23).rotated(lean)
    var wrist := shoulder+Vector2(17,13)
    var other := far+Vector2(11,11)
    var angle := -0.48
    match kind:
        "lance":
            angle = -0.37-0.41*load+0.37*swing+0.21*finish-0.73*flourish
            wrist += Vector2(-21*load+9*swing,-10*swing)
        "axe":
            angle = -0.84-1.65*load+0.58*swing+0.97*finish-0.61*flourish
            wrist += Vector2(-20*load+5*swing,-35*load-13*swing+10*finish)
        "bow":
            var aim := smoothstep(0,0.23,t)-smoothstep(0.40,0.76,t) if attacking else 0.0
            angle = 0.39-0.39*aim+0.30*flourish
            other = far+Vector2(17+8*aim,9-11*aim)
            wrist = other+Vector2(-15-22*load,0).rotated(angle)
        "fist":
            var jab := flourish if crit else load
            wrist += Vector2(-5,-9)+Vector2(-11*load+15*swing,6*load-6*swing-14*finish)
            other += Vector2(4+7*jab,-12+4*jab)
            angle = -0.43+0.43*swing-0.62*finish
        "staff":
            # 杖首上举，空手下压收束光柱。
            angle = -1.05-0.57*load-0.42*swing+0.29*finish
            wrist += Vector2(2,-29)*load+Vector2(6,-10)*swing
            other += Vector2(6,-19)*load+Vector2(10,3)*swing
        "dragon":
            angle = -0.82-0.76*load+0.81*swing
            wrist += Vector2(-14,-18)*load+Vector2(6,1)*swing
            other += Vector2(-2,-25)*load+Vector2(9,-14)*swing
        "magic":
            angle = -1.14-0.37*load+0.81*swing-0.20*flourish
            wrist += Vector2(5*load+6*swing,-19*load-16*swing)
            other += Vector2(11*load,-22*load)
        _:
            angle += -2.12*load+0.48*swing+0.67*finish
            if crit and style.mark == "": angle -= TAU*smoothstep(0.02,0.32,t)
            wrist += Vector2(-29*load+8*swing,-24*load-12*swing+12*finish)
            other += Vector2(4*load-22*swing,-13*load)
    if kind in ["sword","lance","axe"]:
        angle += style.angle*stance + 0.26*tired*stance - 0.46*ready
        wrist += style.grip*stance + Vector2(3 if kind == "axe" else -4,-5)*ready
        if kind == "axe": angle += 0.90*ready
        if role in ["剑圣","幻影剑士"]:
            angle += 1.96*load-1.35*finish
            wrist += Vector2(26,19)*load
        elif role == "枪兵":
            wrist += Vector2(5,9)*load
            angle += 0.48*load
        elif style.armored:
            wrist.y += 7*load
            angle += 0.29*load
    if kind in ["sword","lance","axe","fist"] and swing > 0:
        var reach: float = {"sword":62,"lance":79,"axe":43,"fist":12}[kind]
        var drop := 15.0 if kind == "axe" else 0.0
        var aim_y := (target_y-foot.y)/size-wrist.y-drop
        angle += clampf(aim_y/reach,-0.36,0.36)*swing
    if running and not attacking:
        wrist += Vector2(7*wave,-3*breathe)*run_weight
        other.x -= 6*wave*run_weight
    angle += 0.05*wave*(1.0-swing)+0.67*flinch-0.64*block+1.42*fall
    wrist += Vector2(-4*flinch,-13*block)
    other += Vector2(-5*flinch,-12*block)
    if kind in ["lance","axe"]:
        other = wrist+Vector2(14 if kind == "lance" else 8,0).rotated(angle)
    if kind == "bow":
        missile_origin = base*(other+Vector2(11,0).rotated(angle))
    elif kind == "dragon":
        missile_origin = base*(neck+Vector2(12,-9))
    elif kind == "staff":
        missile_origin = base*(wrist+Vector2(42,0).rotated(angle))
    elif kind == "magic":
        missile_origin = base*other
    if attacking and not reduced:
        windup(kind,wrist,other,angle,t,crit,style)
    canvas.draw_set_transform_matrix(base)
    var focus := other if kind in ["magic","staff","dragon","bow"] else wrist
    if kind in ["magic","staff","dragon"] or style.awake:
        var aura := Color("ff893b") if kind == "dragon" else style.hue
        for j in 5:
            var motes := fposmod((0.0 if reduced else cycle*0.125)+j*0.2,1.0)
            var spark := focus+Vector2((j*13)%29-14,9-motes*29)
            canvas.draw_rect(Rect2(spark.round(),Vector2(2,3)),Color(aura,tint.a*(1-motes)))
    if crit and style.mark != "" and flourish > 0 and not reduced:
        style.crest(canvas,hip+Vector2(0,-14),flourish*tint.a)
    # 披风和发梢滞后于肩部转动，随急停、后撤与受击反向摆动。
    var drag := (0.32*finish-0.21*load-0.43*flinch+0.29*evade) if not reduced else 0.0
    if action == "return": drag -= 0.76*sin(PI*t)
    var flutter := drag+style.cloak*stance+0.09*breathe+0.22*flourish
    piece(10,neck,flutter+0.13*wave+0.58*run_weight+0.44*swing-0.20*fall,Vector2(53,9))
    if kind == "bow":
        piece(11,shoulder+Vector2(-6,1),lean-0.52,Vector2(14,22))
    if not riding: chain(hip,back,true,true)
    chain(far,other,false,true)
    if kind == "fist": weapon(kind,other,-0.21)
    chain(hip,front,true,false)
    piece(9,hip,0.09*wave+0.31*swing,BELT)
    piece(1,hip,lean,BELT)
    # 图集左端发梢沿发根摆动，脸和头冠仍锚定颈部。
    var head := base*Transform2D(lean*0.48+0.05*wave+0.15*breath,neck.round())
    var lock := Vector2(-11,-14)
    canvas.draw_set_transform_matrix(head*Transform2D(0.42*drag-0.10*wave+0.14*load+0.12*evade,lock))
    canvas.draw_texture_rect_region(Body,Rect2(-13,-16,14,64),Rect2(0,row*64,14,64),tint)
    canvas.draw_set_transform_matrix(head)
    canvas.draw_texture_rect_region(Body,Rect2(-11,-30,51,64),Rect2(13,row*64,51,64),tint)
    if kind == "dragon":
        piece(13,neck,lean*0.48+0.05*wave,Vector2(24,30))
    if kind == "bow":
        weapon(kind,other,angle)
        canvas.draw_set_transform_matrix(base)
        var string := wrist if attacking and t < 0.28 else other+Vector2(-15,0).rotated(angle)
        for side in [-1,1]:
            canvas.draw_line(other+Vector2(-15,39*side).rotated(angle),string,Color("ffe1ae",tint.a),0.8)
        if attacking and t < 0.28:
            canvas.draw_line(wrist,wrist+Vector2(48,0).rotated(angle),Color("ffce72",tint.a),1.6)
    elif kind != "fist":
        weapon(kind,wrist,angle)
    if kind in ["axe","lance"]:
        piece(7,other)
    chain(shoulder,wrist,false,false)
    piece(12 if style.armored else 8,shoulder,lean)
    if kind == "fist": weapon(kind,wrist,angle)
    if style.relic or ready > 0:
        canvas.draw_set_transform_matrix(base)
        var at := focus+Vector2(10,0).rotated(angle)
        var radius := (6 if style.awake else 3)+2*wave+ready*5
        canvas.draw_rect(Rect2(at-Vector2(radius,1),Vector2(2*radius,2)),Color(style.hue,tint.a))
        canvas.draw_rect(Rect2(at-Vector2(1,radius),Vector2(2,2*radius)),tint)
    canvas.draw_set_transform(Vector2.ZERO)


# 拖尾在武器局部坐标中生成，随左右手和骑乘比例镜像。只使用动作相位。
func windup(kind: String, hand: Vector2, other: Vector2, angle: float, t: float, crit: bool, style: Stance) -> void:
    var charge := smoothstep(0.09,0.26,t)*(1.0-smoothstep(0.39,I,t))
    var sweep := smoothstep(0.33,0.44,t)*(1.0-smoothstep(I,0.59,t))
    var energy := Color("ffce55") if crit else Color("8deaff")
    if style.relic or style.awake or (crit and style.mark != ""):
        energy = style.hue
    canvas.draw_set_transform_matrix(base)
    if crit and charge > 0:
        var center := other if kind in ["bow","magic","staff","dragon"] else hand
        for i in 6:
            var ray := Vector2.RIGHT.rotated(i*TAU/6+t*6)
            var at := center+ray*(32-22*charge)
            canvas.draw_line(at,at+ray*8,Color(energy,charge),1.4)
    if sweep <= 0: return
    match kind:
        "sword","axe":
            var radius := 61 if kind == "sword" else 48
            for j in range(1,12):
                var a := angle-j*0.13
                var width := (1.55 if style.awake else 1.0)*(12-j)*(1.25 if crit else 0.74)
                var tip := hand+Vector2.RIGHT.rotated(a)*radius
                var next := hand+Vector2.RIGHT.rotated(a+0.14)*radius
                canvas.draw_line(tip,next,Color(energy,sweep*(12-j)/16.0),width)
        "lance","fist":
            for j in [-1,1]:
                var tip := hand+Vector2(73 if kind == "lance" else 9,10*j).rotated(angle)
                canvas.draw_line(tip-Vector2(48,0),tip,Color(energy,0.68*sweep),2)
