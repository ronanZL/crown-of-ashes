extends RefCounted

const Turn = preload("res://battle/duel/turn.gd")
const Keys = preload("res://battle/duel/pose_keys.gd")
const Reaction = preload("res://battle/duel/pose_reaction.gd")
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

var quarter: Turn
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
    if u.get("on_foot",false) and not u.get("mounted",false): return -1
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
    var width := 1.0-0.44*quarter.open if column==6 and far and quarter else 1.0
    var matrix := base * Transform2D(rotation,Vector2(width,length),0,at)
    matrix.origin = matrix.origin.round()
    canvas.draw_set_transform_matrix(matrix)
    var color := tint * Color(0.65,0.67,0.78) if far else tint
    if column==1 and quarter and quarter.cel>=0:
        canvas.draw_texture_rect_region(Turn.Sheet,Rect2(-pivot,Vector2(64,64)),
            Rect2((2*quarter.cel+1)*64,row*64,64,64),color)
        return
    canvas.draw_texture_rect_region(Body,Rect2(-pivot,Vector2(64,64)),
        Rect2(column*64,row*64,64,64),color)


# 没有独立立绘的士兵使用自身图集截取头肩，避免在特写里再次出现全身站姿。
func closeup(node: Node2D, unit: Dictionary, center: Vector2, zoom: float, alpha: float) -> void:
    canvas = node
    quarter = null
    row = costume(unit)
    tint = Color(Color.WHITE,alpha)
    var facing := 1 if unit.team==0 else -1
    base = Transform2D(0,Vector2(zoom*facing,zoom),0,center)
    piece(1,Vector2(-3,21),0.14,BELT)
    piece(0,Vector2.ZERO,0.09,Vector2(24,30))
    if unit.kind=="dragon":
        piece(13,Vector2.ZERO,0.09,Vector2(24,30))
    piece(12 if Stance.new(unit).armored else 8,Vector2(-9,5),0.16)
    canvas.draw_set_transform(Vector2.ZERO)


func weapon(kind: String, hand: Vector2, angle: float) -> void:
    var index := maxi(0,Atlas.KINDS.find(kind))
    canvas.draw_set_transform_matrix(base * Transform2D(angle,hand.round()))
    canvas.draw_texture_rect_region(Weapons,Rect2(-40,-48,128,96),Rect2(0,index*96,128,96),tint)


# 由脚踝、手腕反推膝肘。跨步最远处允许少量拉伸，保证握把不断开。
func chain(start: Vector2, end: Vector2, leg: bool, far: bool) -> void:
    var reach := end-start
    var segment := 16.0 if leg else 13.0
    var bend := sqrt(maxf(0.0,segment*segment-reach.length_squared()*0.25))
    var side := 1.0 if leg else -1.0
    if leg and far and quarter:
        side -= 1.68*quarter.open
    var joint := start + reach*0.5 + reach.orthogonal().normalized()*bend*side
    var column := 4 if leg else 2
    piece(column,start,(joint-start).angle()-PI/2,GRIP,start.distance_to(joint)/segment,far)
    piece(column+1,joint,(end-joint).angle()-PI/2,GRIP,joint.distance_to(end)/segment,far)
    var toe := clampf((-8-end.y)*0.032,0,0.46) if leg and start.y > -48 else 0.0
    piece(6 if leg else 7,end,toe,GRIP,1,far)


# 在世界坐标中确定每次落脚位置，再扣除骨盆已经走过的距离。
# 一脚承重时另一脚才抬起，首尾两步接回单位自身的站姿。
static func planted_foot(progress: float, travel: float, spread: float, front: bool) -> Vector2:
    var steps := maxi(2,2*ceili(travel/67.0))
    var phase := clampf(progress,0,1)*steps
    var step := mini(steps-1,floori(phase))
    var p := phase-step
    var stride := travel/steps
    var small := travel<2.0*spread
    var moving := (step%2==0)==(front==small)
    var rest := spread if front else -spread
    var last := step-2 if moving else step-1
    var start := rest if last<0 else (last+1.5)*stride
    if last>=steps-2:
        start = travel+rest
    var ankle := Vector2(start,-8)
    if moving:
        var end := travel+rest if step>=steps-2 else (step+1.5)*stride
        ankle.x = lerpf(start,end,smoothstep(0,1,p))
        ankle.y -= minf(10,travel*0.28)*sin(PI*p)
    ankle.x -= travel*progress
    return ankle


func draw(node: Node2D, u: Dictionary, foot: Vector2, scale: float, action: String,
        progress: float, alpha: float, stride := -1.0, target_y := 425.0, reduced := false,
        hp := -1, ready := 0.0, severity := 0.0, ground := INF, travel := 0.0,
        follow := false, gap := 0.0, stagger := 0.0, link := 0.0, reaction: String = "",
        chain_mode: String = "", victory: String = "", victory_phase: float = 0.0) -> void:
    canvas = node
    var beast := mount_id(u)
    var riding := beast >= 0
    var kind: String = u.kind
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
    var size := scale*(2.32 if riding else 3.0)
    var distance := travel/size if travel>0 else 112.0
    # 马蹄支撑半周从 +19 到 -19，整周期约 76 图集像素。
    var cycles := maxi(1,roundi(distance/76.0) if riding else ceili(distance/67.0))
    var pace := gait_phase*cycles if running else (0.0 if attacking else gait_phase)
    var cycle := posmod(floori(pace*8),8)
    var wave := sin(pace*TAU)
    var breathe := cos(pace*TAU)
    var run_weight := smoothstep(0,0.12,gait_phase)*(1.0-smoothstep(0.82,1,gait_phase)) if running else 0.0
    var fall := smoothstep(0.10,1,t) if action == "defeat" else 0.0
    var flinch := (smoothstep(0,0.16,t)-smoothstep(0.18,1,t)) if action=="hurt" else 0.0
    var evade := sin(PI*t) if action == "dodge" else 0.0
    if action=="dodge" and reaction in ["duck","step","lean","retreat"]:
        evade = smoothstep(0,0.30,t)*(1.0-smoothstep(0.54,1,t))
    var block := sin(PI*t) if action == "block" else 0.0
    if action=="block" and reaction in ["armor","shield","parry"]:
        block = smoothstep(0,0.28,t)*(1.0-smoothstep(0.49,1,t))
    var response := Reaction.new(reaction,flinch,block,evade,fall,t)
    var keys: Keys
    if attacking and kind in Keys.KEYS:
        keys = Keys.new(kind,crit,follow,t,chain_mode,not (riding or style.armored or reduced or running))
    var bridge: Array = Keys.BRIDGE.get(kind,[])
    if bridge.is_empty(): link = 0.0
    var load := 0.0
    var swing := 0.0
    var finish := 0.0
    if attacking:
        # 抬斧在高点停留，拳和剑在末段才送出，弓箭在命中前离弦。
        var timing: Vector3 = {
            "sword":Vector3(0.26,0.336,I), "lance":Vector3(0.25,0.295,I),
            "axe":Vector3(0.28,0.305,I), "bow":Vector3(0.25,0.346,Rhythm.BOW_LOOSE),
            "fist":Vector3(0.27,0.365,I), "staff":Vector3(0.20,0.27,0.39),
            "magic":Vector3(0.17,0.22,0.30), "dragon":Vector3(0.16,0.21,0.30)
        }.get(kind,Vector3(0.22,0.31,I))
        var drive := smoothstep(timing.y,timing.z,t)
        load = smoothstep(0.015,timing.x,t)*(1.0-drive)
        swing = drive*(1.0-smoothstep(0.533,RECOVER,t))
        finish = smoothstep(I,0.565,t)*(1.0-smoothstep(0.57,RECOVER,t))
    var flourish := load if crit else 0.0
    var rest_grip := style.grip
    var rest_angle := style.angle
    # 保留专属起手，进入原画后由关键帧接管握点。
    style.flourish(flourish*(1.0-keys.blend) if keys and style.mark!="" else flourish)
    var stance := (1.0-swing)*(1.0-fall)*(1.0-flinch)*(1.0-block)
    var breath := (0.5+0.5*breathe)*tired*stance
    row = costume(u)
    tint = Color(Color.WHITE,alpha*(1.0-smoothstep(0.70,1.0,fall)))
    base = Transform2D(0,Vector2(size*direction,size),0,foot.round())
    var lift := 0.0 if is_inf(ground) else (ground-foot.y)/size
    if keys and keys.lift>0:
        base.origin.y -= size*keys.lift
        lift += keys.lift
    var shade := 1.0-smoothstep(0,30,lift)*0.38
    canvas.draw_set_transform_matrix(base * Transform2D(0,Vector2(shade,0.14),0,Vector2(0,lift)))
    canvas.draw_circle(Vector2.ZERO,49 if riding else 27,Color("0f1024",tint.a*0.46*shade))
    # 蓄力压住后脚，出手时重心过前膝。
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
        var trotting := running and distance>12 and gait_phase>0.03 and gait_phase<0.96
        var gait := cycle + (8 if trotting else 0)
        canvas.draw_set_transform_matrix(base * Transform2D(-fall*0.37,Vector2(0,fall*11)))
        canvas.draw_texture_rect_region(Mounts,Rect2(-72,-110,160,120),Rect2(gait*160,beast*120,160,120),tint)
        hip = Vector2(-3-wave*run_weight,-59+breathe*0.5+sin(pace*TAU*2)*1.4*run_weight)
        hip += Vector2(4*swing-3*load,3*block-3*flourish)
        if keys:
            hip = hip.lerp(Vector2(-3,-59)+keys.hip*Vector2(0.38,0.32),keys.blend)
    else:
        # 冲刺时至少一脚着地，跨步末端逐渐转为出手姿态。
        hip += Vector2(weight*(9*swing-5*load),weight*(5*load+4*swing)+7*block+6*evade)
        if keys:
            hip = hip.lerp(Vector2(0,-34)+keys.hip,keys.blend)
        hip.x += 3*finish*weight
        if running:
            front = planted_foot(gait_phase,distance,13+style.spread,true)
            back = planted_foot(gait_phase,distance,13+style.spread,false)
            hip.y += (2*absf(wave)-1)*run_weight
        elif attacking:
            # 脚掌不平移，出手时只提后跟。弓手两脚不动。
            var plant := 0.28 if kind=="axe" else (0.42 if kind=="sword" else 0.40)
            var push := smoothstep(plant,I,t) if travel>0 else 1.0
            back.y -= 2.4*push*swing*weight if kind!="bow" else 0.0
    hip.x -= minf(9,stagger/size*0.55)
    if keys and keys.lift>0:
        back += Vector2(-5,-13)*keys.lift/40
        front += Vector2(4,-7)*keys.lift/40
    if link>0:
        var center := Vector2(-3,-59) if riding else Vector2(0,-34)
        var offset: Vector2 = bridge[0]
        hip = hip.lerp(center+offset*(0.35 if riding else 1.0),link)
    if crit and not keys:
        hip += Vector2(-4,3 if riding else 6)*load
    hip += response.hips*(0.4 if riding else 1.0)
    if not riding:
        front += response.front
        back += response.back
    hip += style.hips*stance + Vector2(-4*ready,5*ready+3*tired*stance+4*breath)
    hip += Vector2(-6,5)*severity*flinch
    hip += Vector2(-6*flinch-9*fall,4*flinch+(36 if riding else 22)*fall)
    if riding:
        back = hip+Vector2(5,25)
        front = hip+Vector2(2-4*swing,24)
    var lean := 0.09+weight*(0.31*swing - 0.19*load)
    if keys:
        lean = lerpf(lean,keys.lean,keys.blend)
    lean += response.lean+(-0.15 if action == "return" else 0.23)*run_weight
    lean += -0.52*flinch-0.56*evade+0.16*block-1.32*fall
    lean += style.lean*stance+0.19*ready+0.22*tired*stance+0.13*breath-0.32*severity*flinch
    if crit and not keys:
        lean += (0.31 if kind in ["dragon","lance","fist"] else -0.32)*swing
    if link>0: lean = lerpf(lean,bridge[1],link)
    if riding: lean += 0.08*breathe*(1.0-swing)
    quarter = Turn.new(action,t,run_weight,link,maxf(maxf(flinch,fall),maxf(evade,block)))
    var facing := quarter.open
    if facing>0:
        quarter.pose(kind,row,style,tired,ready,victory,victory_phase,reduced)
        hip += quarter.hip*facing
        lean += quarter.lean*facing
    var punch := follow and kind=="fist"
    var turn := (4*swing-3*load)*(-1 if punch else 1)
    if keys: turn += keys.turn*keys.blend*(1.0-link)
    var shoulder := hip+Vector2(-4+turn-7*facing,-18+2*facing).rotated(lean)
    var far := hip+Vector2(6-turn+5*facing,-18-2*facing).rotated(lean)
    var neck := hip+Vector2(1,-23).rotated(lean)
    var wrist := shoulder+Vector2(17,13)
    var other := far+Vector2(11,11)
    var angle := -0.48
    var bow_pull := 0.0
    var bow_length := 22.0 if crit else 18.0
    match kind:
        "sword","axe","lance":
            if kind=="axe": angle = -0.84
            if kind=="lance": angle = -0.37
            if keys:
                wrist = wrist.lerp(shoulder+keys.hand,keys.blend)
                other = other.lerp(far+keys.support,keys.blend)
                angle = lerpf(angle,keys.pitch,keys.blend)
                if keys.sweep!=0:
                    wrist += keys.follow_through*finish
                    angle += keys.sweep*finish
                elif kind=="lance":
                    wrist.x -= 13*finish
                elif kind=="axe":
                    wrist += Vector2(-3,11)*finish
                    angle += 0.83*finish
                else:
                    wrist += Vector2(-5,5)*finish
        "bow":
            var aim := keys.blend if keys else 0.0
            var loose := smoothstep(0.343,Rhythm.BOW_LOOSE,t) if keys else 0.0
            bow_pull = smoothstep(0.095,0.257,t)*(1.0-loose) if keys else 0.0
            angle = lerpf(0.39,keys.pitch,aim) if keys else 0.39
            other = far+Vector2(17,9)
            if keys:
                other = other.lerp(keys.support-Vector2(0,25 if riding else 0),aim)
            if link>0:
                var anchor_point: Vector2 = bridge[2]
                other = other.lerp(anchor_point-Vector2(0,25 if riding else 0),link)
                angle = lerpf(angle,bridge[3],link)
            wrist = other+Vector2(-15-bow_length*bow_pull,0).rotated(angle)
            if keys:
                # 弦回弹时手指离弦，后手继续顺着箭轴退至耳后。
                var anchor := other+Vector2(-15-bow_length,0).rotated(angle)
                wrist = wrist.lerp(anchor,loose)
                wrist = wrist.lerp(shoulder+keys.hand,keys.release)
                wrist = wrist.lerp(other+Vector2(-15,0).rotated(angle),1-aim)
        "fist":
            var jab := (1.0 if follow else 0.0)*swing
            angle = -0.43+0.43*swing-0.35*finish
            wrist += Vector2(-4,-13)+Vector2(-8,3)*load+Vector2(16,-3)*(swing-jab)
            other += Vector2(5,-16)+Vector2(-5,5)*load+Vector2(10,0)*jab
            if punch:
                other.y += 12*flourish
                wrist += Vector2(-9,5)*swing
            else:
                wrist.y += 12*flourish
                other += Vector2(-7,-2)*swing
        "staff":
            # 杖首上举，空手下压收束光柱。
            angle = -1.05-0.57*load-0.42*swing+0.29*finish
            wrist += Vector2(2,-29)*load+Vector2(6,-10)*swing
            other += Vector2(6,-19)*load+Vector2(10,3)*swing
            angle -= 0.67*flourish
            wrist += Vector2(-9,-4)*flourish
        "dragon":
            angle = -0.82-0.76*load+0.81*swing
            wrist += Vector2(-14,-18)*load+Vector2(6,1)*swing
            other += Vector2(-2,-25)*load+Vector2(9,-14)*swing
            wrist += Vector2(-12,11)*flourish
            other.x -= 10*flourish
        "magic":
            angle = -1.14-0.37*load+0.81*swing-0.20*flourish
            wrist += Vector2(5*load+6*swing,-19*load-16*swing)
            other += Vector2(11*load,-22*load)+Vector2(12,-16)*swing
            other += Vector2(-11,-10)*flourish
    if kind in ["sword","lance","axe"]:
        angle += (rest_angle+0.26*tired)*stance*(1.0-load)+(style.angle-rest_angle) - 0.33*ready
        wrist += (style.grip-rest_grip)+rest_grip*stance*(1.0-load) + Vector2(3 if kind == "axe" else -4,-5)*ready
        if kind == "axe": angle += 0.90*ready
        if style.armored and kind=="axe":
            wrist.y += 3*load
    if link>0 and kind!="bow":
        wrist = wrist.lerp(shoulder+bridge[2],link)
        angle = lerpf(angle,bridge[3],link)
    if crit and kind in ["magic","dragon","staff","fist"]:
        # 发力后保留暴击的全身轮廓，法杖前送，龙息俯冲，拳套后手收腰。
        match kind:
            "magic":
                wrist += Vector2(-14,14)*swing
                other += Vector2(3,-8)*swing
                angle -= 0.6*swing
            "staff":
                angle += 0.65*swing
                other += Vector2(-16,-18)*swing
            "dragon":
                wrist += Vector2(-12,6)*swing
                other += Vector2(-9,11)*swing
            "fist":
                if punch: wrist += Vector2(-5,6)*swing
                else: other += Vector2(-8,8)*swing
    # 出手前对准目标，骑乘高差由握高与固定斜率分担。
    if keys and (kind=="lance" or (kind=="sword" and crit and not follow)):
        var aim := smoothstep(0.09,0.24,t) if kind=="lance" else smoothstep(0.335,0.405,t)
        aim *= 1.0-smoothstep(0.59,RECOVER,t)
        var height := (target_y-base.origin.y)/size
        var axis := clampf(height,-61 if riding else -53,-51 if riding else -41)
        var length := 79.0 if kind=="lance" else 62.0
        wrist.y = lerpf(wrist.y,axis,aim)
        angle = lerpf(angle,asin(clampf((height-axis)/length,-0.78,0.78)),aim)
    if kind in ["sword","lance","axe","fist"] and swing>0:
        # 刃口相对握点。先算高度再沿水平轴收肘，避免斜枪穿过目标。
        var reach: float = {"sword":62,"lance":79,"axe":48,"fist":12}[kind]
        var contact := (keys.release*keys.blend if keys else swing)*(1.0-finish)
        var hand := other if punch else wrist
        var target := (target_y-base.origin.y)/size
        var pitch := asin(clampf((target-hand.y)/reach,-0.78,0.78))
        if kind=="fist":
            hand.y = lerpf(hand.y,target,contact)
            pitch = 0.0
        if gap>0:
            var correction := clampf((gap-6)/size-reach*cos(pitch)-hand.x,-32,24 if kind in ["sword","lance","axe"] else 9)
            # 收势时先撤肘，再解除间距修正，防止出现第二次前刺。
            hand.x += correction*(keys.release*keys.blend if keys else swing)
        if punch: other = hand
        else: wrist = hand
        angle = lerp_angle(angle,pitch-(0.25 if kind=="axe" else 0.0),contact)
    if running and not attacking:
        wrist += Vector2(7*wave,-3*breathe)*run_weight
        other.x -= 6*wave*run_weight
    angle += 0.05*wave*(1.0-swing)+0.67*flinch-0.64*block+1.42*fall
    wrist += Vector2(-4*flinch,-13*block)
    other += Vector2(-5*flinch,-12*block)
    wrist += response.hand
    other += response.guard
    angle += response.angle
    if kind=="axe" and attacking:
        # 图集刃角相对握点为 (58,22)，低扫及落斧时让刃角止于地面。
        var edge := Vector2(58,22)
        var limit := asin(clampf((lift-wrist.y-2)/edge.length(),0,1))-edge.angle()
        angle = minf(angle,limit)
    if facing>0:
        var rest := hip+quarter.grip.rotated(lean*0.38)
        angle = lerp_angle(angle,quarter.pitch+0.035*wave,facing)
        # 下沉时托起弓梢与枪鐏，按旋转后的实际轮廓留出握点取整余量。
        if kind=="lance":
            rest.y = minf(rest.y,36*sin(angle)-3)
        if kind=="bow":
            rest.y = minf(rest.y,-Vector2(-15,39).rotated(angle).y-4)
            other = other.lerp(rest,facing)
            bow_pull = lerpf(bow_pull,quarter.pull,facing)
            var string_hand := other+Vector2(-15-bow_length*bow_pull,0).rotated(angle)
            wrist = wrist.lerp(string_hand+quarter.release,facing)
        else:
            wrist = wrist.lerp(rest,facing)
            other = other.lerp(hip+quarter.guard,facing)
    if kind=="bow" and not attacking:
        wrist = other+Vector2(-15-bow_length*bow_pull,0).rotated(angle)+quarter.release*facing
    var haft := wrist
    # 两手沿柄分开，落斧时加大间距。
    var paired_sword := kind=="sword" and crit and attacking
    if paired_sword:
        var clasp := smoothstep(0.01,0.18,t)*(1.0-smoothstep(0.57,RECOVER,t))
        wrist = haft+Vector2(-5*clasp,0).rotated(angle)
        other = other.lerp(haft+Vector2(6,0).rotated(angle),clasp)
    elif kind=="axe":
        wrist = haft+Vector2(3*swing,0).rotated(angle)
        other = wrist+Vector2(11+4*swing,0).rotated(angle)
    elif kind=="lance":
        other = wrist+Vector2(14,0).rotated(angle)
    var head_angle := lean*0.48+0.05*wave+0.15*breath+response.head+quarter.nod*facing
    var muzzle := wrist
    if kind == "bow":
        missile_origin = base*(other+Vector2(27,0).rotated(angle))
    elif kind == "dragon":
        muzzle = neck.round()+Vector2(12,-9).rotated(head_angle)
    elif kind == "staff":
        muzzle = wrist.round()+Vector2(42,0).rotated(angle)
    elif kind == "magic":
        muzzle = other.round()
    if kind!="bow": missile_origin = base*muzzle
    if attacking and not reduced:
        windup(kind,other if punch else haft,muzzle if kind!="bow" else other,angle,t,crit,style,keys.sweep if keys else 0.0)
    canvas.draw_set_transform_matrix(base)
    var focus := other if kind=="bow" else muzzle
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
    var flutter := drag+style.cloak*stance+0.09*breathe+0.22*flourish+0.95*fall
    piece(10,neck,flutter+0.13*wave+0.58*run_weight+0.44*swing-0.20*fall,Vector2(53,9))
    if kind == "bow":
        piece(11,shoulder+Vector2(-6,1),lean-0.52,Vector2(14,22))
    if quarter.carry: weapon(kind,haft,angle)
    var spread := Vector2(5*facing if not riding else 0,0)
    if not riding: chain(hip-spread,back,true,true)
    chain(far,other,false,true)
    if kind == "fist": weapon(kind,other,angle if punch else -0.21)
    if quarter.cel>=0:
        piece(12 if style.armored else 8,far,-lean,GRIP,1,true)
    chain(hip+spread,front,true,false)
    piece(9,hip,0.09*wave+0.31*swing,BELT)
    piece(1,hip,lean,BELT)
    if kind=="axe" and not quarter.carry: weapon(kind,haft,angle)
    # 图集左端发梢沿发根摆动，脸和头冠仍锚定颈部。
    var head := base*Transform2D(head_angle,neck.round())
    var lock := Vector2(-11,-14)
    var face := Turn.Sheet if quarter.cel>=0 else Body
    var offset := maxi(0,quarter.cel)*128
    canvas.draw_set_transform_matrix(head*Transform2D(0.42*drag-0.10*wave+0.14*load+0.12*evade,lock))
    canvas.draw_texture_rect_region(face,Rect2(-13,-16,14,64),Rect2(offset,row*64,14,64),tint)
    canvas.draw_set_transform_matrix(head)
    canvas.draw_texture_rect_region(face,Rect2(-11,-30,51,64),Rect2(offset+13,row*64,51,64),tint)
    if quarter.cel<0 and row<5 and u.team==0:
        insignia(crit,action=="hurt")
    if kind == "dragon":
        piece(13,neck.round(),head_angle,Vector2(24,30))
    if kind == "bow":
        weapon(kind,other,angle)
        canvas.draw_set_transform_matrix(base)
        var string := other+Vector2(-15-bow_length*bow_pull,0).rotated(angle)
        for side in [-1,1]:
            canvas.draw_line(other+Vector2(-15,39*side).rotated(angle),string,Color("ffe1ae",tint.a),0.8)
        if attacking and t<Rhythm.BOW_LOOSE:
            var tip := string+Vector2(42,0).rotated(angle)
            canvas.draw_line(string,tip,Color("ffce72",tint.a),1.7)
            canvas.draw_line(tip-Vector2(4,1),tip,Color("fff4d4",tint.a),2.8)
    elif kind not in ["fist","axe"]:
        weapon(kind,haft,angle)
    if (kind in ["axe","lance"] and not attacking) or (kind=="bow" and not attacking):
        piece(7,other)
    chain(shoulder,wrist,false,false)
    piece(12 if style.armored else 8,shoulder,lean)
    if paired_sword or (kind in ["axe","lance"] and attacking):
        piece(7,other)
        piece(7,wrist)
    if kind == "fist": weapon(kind,wrist,angle)
    if response.shield>0:
        shield(other,response.shield)
    if style.relic or ready > 0:
        canvas.draw_set_transform_matrix(base)
        var at := focus+Vector2(10,0).rotated(angle)
        var radius := (6 if style.awake else 3)+2*wave+ready*5
        canvas.draw_rect(Rect2(at-Vector2(radius,1),Vector2(2*radius,2)),Color(style.hue,tint.a))
        canvas.draw_rect(Rect2(at-Vector2(1,radius),Vector2(2,2*radius)),tint)
    canvas.draw_set_transform(Vector2.ZERO)


# 逐行画像素盾牌，窄边转正，盾脊跟随前臂。
# 跟随头部骨骼。色块以颈部为原点，避免转身时眼神和发饰脱离。
func insignia(critical: bool, hurt: bool) -> void:
    match row:
        0:
            canvas.draw_rect(Rect2(-2,-19,3,5),Color("154ba6")*tint)
            canvas.draw_rect(Rect2(-1,-19,1,2),Color("b9eaff")*tint)
        1:
            canvas.draw_line(Vector2(-10,-13),Vector2(-3,-16),Color("c6c2cd")*tint,2)
            canvas.draw_line(Vector2(3,-8),Vector2(1,-5),Color("994b3f")*tint,1)
        2,4:
            var silver := Color("fff4ce")*tint
            for i in 3:
                var feather := Vector2(-6-i,-12-i)
                canvas.draw_line(feather,feather+Vector2(-4-i,-1-i),silver,1.6)
            canvas.draw_rect(Rect2(-8,-13,3,3),Color("196555" if row==4 else "3d59a0")*tint)
        3:
            # 年轻铁匠的下巴、斜向擦痕与发力时的口型。
            var shadow := Color("a55c43")*tint
            canvas.draw_colored_polygon(PackedVector2Array([Vector2(0,-8),Vector2(9,-5),
                Vector2(9,0),Vector2(5,2),Vector2(0,-2)]),shadow)
            canvas.draw_colored_polygon(PackedVector2Array([Vector2(1,-8),Vector2(8,-6),
                Vector2(8,-2),Vector2(5,-1),Vector2(1,-4)]),Color("d28a5f")*tint)
            canvas.draw_line(Vector2(0,-5),Vector2(3,-7),shadow,1)
            canvas.draw_rect(Rect2(6,-5,3,2 if critical or hurt else 1),Color("552333")*tint)
    if critical:
        canvas.draw_rect(Rect2(7,-10,1,1),Color("fffad8")*tint)


func shield(center: Vector2, strength: float) -> void:
    canvas.draw_set_transform_matrix(base*Transform2D(-0.13,center.round()))
    for y in range(-18,19):
        var half := roundi((11-maxi(0,y-6)*0.82-maxi(0,-y-14))*strength)
        for layer in 3:
            var w := maxi(0,half-layer*2)
            var ink: Color = [Color("19182e"),Color("efbc60"),Color("304674")][layer]
            canvas.draw_rect(Rect2(-w,y,w*2+1,1),Color(ink,tint.a*strength))
    canvas.draw_rect(Rect2(-1,-14,3,26),Color("ffe59a",tint.a*strength))
    canvas.draw_rect(Rect2(-5,-5,11,3),Color("ffe59a",tint.a*strength))


# 拖尾在武器局部坐标中生成，随左右手和骑乘比例镜像。只使用动作相位。
func windup(kind: String, hand: Vector2, other: Vector2, angle: float, t: float, crit: bool, style: Stance, arc := 0.0) -> void:
    var charge := smoothstep(0.09,0.26,t)*(1.0-smoothstep(0.39,I,t))
    var sweep := smoothstep(0.33,0.44,t)*(1.0-smoothstep(I,0.54,t))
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
    if kind=="axe" or arc!=0:
        var radius := 48 if kind=="axe" else (74 if kind=="lance" else 59)
        var step := -0.13 if arc<0 else 0.13
        for j in range(1,12):
            var a := angle-j*step
            var width := (1.55 if style.awake else 1.0)*(12-j)*(1.25 if crit else 0.74)
            var tip := hand+Vector2.RIGHT.rotated(a)*radius
            var next := hand+Vector2.RIGHT.rotated(a+step)*radius
            if maxf(tip.y,next.y)>-width: continue
            canvas.draw_line(tip,next,Color(energy,sweep*(12-j)/16.0),width)
    elif kind in ["sword","lance","fist"]:
        for j in [-1,1]:
            var tip := hand+Vector2(73 if kind=="lance" else (59 if kind=="sword" else 9),6*j).rotated(angle)
            canvas.draw_line(tip-Vector2(48,0),tip,Color(energy,0.68*sweep),2)
