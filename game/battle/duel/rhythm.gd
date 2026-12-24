extends RefCounted

# 首击准备、命中停顿、末击收势、受击幅度、震屏、近战间距、贴身准备。
const PROFILES := {
    "sword": [0.59, 0.075, 0.50, 24.0, 4.0, 222.0, 0.255],
    "lance": [0.68, 0.095, 0.53, 29.0, 5.0, 260.0, 0.32],
    "axe": [0.91, 0.145, 0.66, 41.0, 9.0, 191.0, 0.49],
    "bow": [0.79, 0.090, 0.49, 18.0, 3.0, 0.0, 0.47],
    "fist": [0.49, 0.060, 0.43, 26.0, 6.0, 136.0, 0.19],
    "magic": [0.81, 0.115, 0.55, 24.0, 4.0, 0.0, 0.49],
    "staff": [0.76, 0.045, 0.54, 12.0, 1.0, 0.0, 0.44],
    "dragon": [0.94, 0.175, 0.65, 43.0, 8.0, 0.0, 0.55],
}
const IMPACT := 0.47
const REVEAL := 0.51
const BOW_LOOSE := 0.365

var feet := Vector2.ZERO
var planted := Vector2.ZERO
var follow := false
var counter := false
var chained := false
var tier := 0
var exhausted := false
var kind: String
var start: float
var cue: float
var contact: float
var release: float
var end: float
var recoil: float
var shake: float
var distance: float


func _init(weapon: String, event: Dictionary, offset: float, default_tier := 1,
        previous: Dictionary = {}, has_next := false, positions := Vector2(325,955),
        team := 0, mounted := false) -> void:
    kind = weapon
    var spec: Array = PROFILES.get(kind, PROFILES.sword)
    var crit: bool = event.hit and event.crit
    if crit:
        tier = clampi(int(event.get("crit_tier",default_tier)),1,3)
    start = offset
    feet = positions
    planted = feet
    chained = has_next
    if not previous.is_empty():
        follow = previous.source==event.source and previous.target==event.target
        counter = previous.target==event.source
    var gap: float = spec[5]*(0.78 if mounted else 1.0)
    if gap>0:
        var advance := maxf(0,feet.y-feet.x-gap)
        planted[team] += advance*(1.0 if team==0 else -1.0)
    distance = absf(planted[team]-feet[team])
    cue = start + (REVEAL + (tier-1)*0.035 if crit else 0.0)
    var prep: float = spec[0]
    if not previous.is_empty() and distance<110:
        prep = spec[6]*(0.84 if follow else 1.0)
    contact = cue + prep
    release = contact
    if event.hit:
        release += spec[1] + (0.12 + (tier-1)*0.035 if crit else 0.0)
    var recover: float = spec[2]
    if chained:
        recover = 0.22 if kind=="axe" else 0.155
    end = release + recover
    recoil = spec[3] * (1.25 + 0.1*tier if crit else 1.0)
    shake = spec[4] * (1.4 if crit else 1.0)


func phase(now: float) -> float:
    if now < contact:
        var p := clampf((now-cue)/(contact-cue),0.0,1.0)
        if kind=="axe":
            # 高点停住，随后迅速落斧。命中停顿仍单独由 release 控制。
            if p<0.55:
                return 0.295*p/0.55
            return lerpf(0.295,IMPACT,clampf((p-0.77)/0.23,0,1))
        return IMPACT*p
    return lerpf(IMPACT, 1.0, clampf((now - release) / (end - release), 0.0, 1.0))


func advance(t: float) -> float:
    if distance<=0.0:
        return 0.0
    # 先踩稳再出手，斧头在举到最高处时已结束迈步。
    var plant := 0.28 if kind=="axe" else (0.42 if kind=="sword" else 0.40)
    var p := clampf(inverse_lerp(0.035,plant,t),0,1)
    return lerpf(p,smoothstep(0,1,p),0.48)


func impulse(t: float) -> float:
    if t < IMPACT:
        return 0.0
    var kick := smoothstep(IMPACT,0.56,t)
    if kind == "fist":
        kick += 0.27 * sin(PI * clampf((t - 0.56) / 0.08, 0, 1))
    return kick * (1.0 - smoothstep(0.64, 0.92, t))
