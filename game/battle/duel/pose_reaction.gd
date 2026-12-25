extends RefCounted

var hips := Vector2.ZERO
var front := Vector2.ZERO
var back := Vector2.ZERO
var lean := 0.0
var hand := Vector2.ZERO
var guard := Vector2.ZERO
var angle := 0.0
var shield := 0.0
var head := 0.0


func _init(mode: String, hit: float, block: float, dodge: float, fall: float, t: float) -> void:
    # 相对旧版默认反应的修正。格挡、闪避在接触前到位。
    match mode:
        "light":
            hips = Vector2(4,-3)*hit
            lean = 0.31*hit
            head = -0.18*hit
            hand = Vector2(5,-6)*hit
        "heavy":
            hips = Vector2(-4,3)*hit
            lean = -0.18*hit
            hand = Vector2(-9,7)*hit
            guard = Vector2(8,-11)*hit
            front = Vector2(-5,-7)*hit
        "armor":
            var brace := maxf(hit,block)
            hips = Vector2(3,2)*brace
            lean = 0.60*hit+0.12*block
            angle = -0.84*hit
            hand = Vector2(2,-12)*hit
            head = 0.23*brace
        "shield":
            shield = block
            hips = Vector2(-6,1)*shield
            hand = Vector2(-12,8)*shield
            guard = Vector2(10,-2)*shield
            angle = 0.88*shield
        "parry":
            var turn := smoothstep(0.21,0.68,t)
            hand = Vector2(6+5*turn,-12+18*turn)*block
            guard = Vector2(-16,12)*block
            angle = (-0.45+1.37*turn)*block
            lean = -0.38*block
        "duck":
            hips = Vector2(-1,7)*dodge
            lean = 1.24*dodge
            hand = Vector2(-8,-5)*dodge
            angle = 0.43*dodge
        "lean":
            lean = -0.41*dodge
            hand = Vector2(4,7)*dodge
            hips = Vector2(4,-5)*dodge
        "step","retreat":
            var step := maxf(dodge,fall) if mode=="step" else maxf(maxf(dodge,fall),hit)
            hips = Vector2(-10,-4)*step
            back = Vector2(-20,-5*sin(PI*step))*step
            lean = 0.39*dodge+0.65*fall+(0.23 if mode=="retreat" else 0.0)*step
            hand = Vector2(4,-9)*step
        "fall":
            hips = Vector2(-9,3)*fall
            lean = -0.36*fall
            front = Vector2(-7,-11)*fall
            hand = Vector2(-16,-9)*fall
            angle = -1.53*fall
