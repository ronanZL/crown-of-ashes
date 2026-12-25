extends RefCounted

const Sheet = preload("res://assets/turn/quarter.png")
const Stance = preload("res://battle/duel/stance.gd")
const ENDINGS := ["cool","critical","boss","tired","somber"]

var open := 0.0
var cel := -1
var lean := 0.0
var nod := 0.0
var hip := Vector2.ZERO
var grip := Vector2.ZERO
var guard := Vector2(19,1)
var pitch := 0.0
var pull := 0.0
var release := Vector2.ZERO
var carry := false


# 侧身区间完整交还 A1，连段半途不回正。
func _init(action: String, t: float, gait: float, link: float, response: float) -> void:
    match action:
        "idle": open = 1.0
        "dash","return":
            open = 1.0-smoothstep(0,0.22,t)+smoothstep(0.78,1,t)
        "attack","critical":
            open = 1.0-smoothstep(0,0.13,t)+smoothstep(0.58,0.70,t)
        "block","hurt","dodge","defeat":
            open = 1.0-smoothstep(0,0.78,response)
    open *= (1.0-gait)*(1.0-link)
    if open>0.12:
        cel = clampi(floori((1.0-open)*3.4),0,2)


# 手的位置相对骨盆，柄轴指向武器尖端。副手握点由 Puppet 统一沿柄反推。
func pose(kind: String, row: int, style: Stance, tired: float, ready: float,
        victory: String, phase: float, reduced: bool) -> void:
    lean = -0.10
    match kind:
        "sword":
            grip = Vector2(6,-4)+style.grip*0.55
            pitch = -0.55+style.angle*0.52
            guard = Vector2(18,-6)
            if row==1:
                grip = Vector2(10,-10)
                pitch = -0.91
                lean = -0.04
        "lance":
            grip = Vector2(0,-6)
            pitch = -0.31+style.angle*0.35
            lean = -0.18
        "axe":
            grip = Vector2(5,-4)
            pitch = -0.92
            lean = -0.17
        "bow":
            grip = Vector2(26,-12)
            pitch = 0.38
            lean = -0.21
        "fist":
            grip = Vector2(2,-17)
            guard = Vector2(24,-20)
            lean = 0.04
        "magic","dragon":
            grip = Vector2(-10,3)
            guard = Vector2(25,-14)
            pitch = -2.04
        "staff":
            grip = Vector2(14,-5)
            pitch = -1.22
    if style.armored:
        grip.y -= 3
        lean += 0.08
    grip.y += 2*tired-5*ready
    pitch += 0.17*tired-0.31*ready
    if victory not in ENDINGS: return

    var p := 1.0 if reduced else clampf(phase,0,1)
    var settle := smoothstep(0.06,0.87,p)
    var accent := smoothstep(0,0.32,p)*(1.0-smoothstep(0.32,0.80,p))
    var lift := 1.0
    match victory:
        "critical":
            lift = 1.45
            nod -= 0.17*settle
            lean -= 0.14*settle
        "boss":
            hip.x -= 4*settle
            lean -= 0.23*settle
            nod -= 0.10*settle
        "somber":
            lift = 0.28
            nod += 0.43*settle
            guard = guard.lerp(Vector2(4,-15),settle)
        "tired":
            lift = 0.34
            lean += (0.22-0.29*tired)*settle
            hip.y += (4-3*tired)*settle
            nod += 0.25*settle
    hip.y -= 2*accent*lift
    var flourish := accent*lift
    guard = guard.lerp(Vector2(14,3),settle) if victory!="somber" else guard
    if row==0 and kind=="sword":
        # 王子先提腕，再横剑齐胸。
        grip = grip.lerp(Vector2(3,-12),settle)+Vector2(5,-5)*flourish
        pitch = lerpf(pitch,0,settle)-0.35*flourish
    elif row==1 and kind=="sword":
        # 罗兰沉肩回剑，护手落到腰侧。
        grip = grip.lerp(Vector2(-7,-1),settle)+Vector2(3,-4)*flourish
        pitch = lerpf(pitch,0.32,settle)+0.62*flourish
        guard = guard.lerp(Vector2(16,-9),settle)
    elif row==2 and kind=="lance":
        # 立枪前先翻过肩线，枪尾始终留在地面以上。
        grip = grip.lerp(Vector2(16+5*tired,-9),settle)+Vector2(14,-8)*flourish
        pitch = lerpf(pitch,-1.43,settle)-1.03*flourish
    elif row==3 and kind=="axe":
        grip = grip.lerp(Vector2(11,-17),settle)+Vector2(4,-8)*flourish
        pitch = lerpf(pitch,-2.92,settle)
        carry = pitch < -1.52
    elif row==4 and kind=="bow":
        grip = grip.lerp(Vector2(26,-13),settle)
        pitch = lerpf(pitch,0.35+0.29*tired,settle)
        pull = smoothstep(0.09,0.45,p)*(1.0-smoothstep(0.45,0.53,p))*0.43*lift
        release = Vector2(-10,-5)*smoothstep(0.45,0.56,p)*(1.0-smoothstep(0.58,1,p))*lift
    else:
        grip.y += (0 if kind=="bow" else 3)*settle-6*flourish
        if kind not in ["staff","magic","dragon"]:
            pitch += 0.17*settle-0.42*flourish
