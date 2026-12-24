extends RefCounted

# 蓄力及接近、接触定帧、收势及回位、退距、镜头冲量、贴身间距。
const PROFILES := {
    "sword": [0.83, 0.105, 0.95, 51.0, 5.0, 286.0],
    "lance": [0.95, 0.135, 1.00, 78.0, 6.0, 346.0],
    "axe": [1.20, 0.195, 1.18, 88.0, 10.0, 236.0],
    "bow": [1.03, 0.090, 1.02, 32.0, 3.0, 607.0],
    "fist": [0.74, 0.130, 0.88, 59.0, 7.0, 164.0],
    "magic": [1.12, 0.115, 1.00, 47.0, 4.0, 614.0],
    "staff": [1.08, 0.11, 1.00, 42.0, 4.0, 614.0],
    "dragon": [1.19, 0.175, 1.16, 85.0, 8.0, 608.0],
}
const IMPACT := 0.47
const REVEAL := 0.92

var kind: String
var start: float
var cue: float
var contact: float
var release: float
var end: float
var recoil: float
var shake: float
var distance: float


func _init(weapon: String, event: Dictionary, offset: float) -> void:
    kind = weapon
    var spec: Array = PROFILES.get(kind, PROFILES.sword)
    var crit: bool = event.hit and event.crit
    start = offset
    cue = start + (REVEAL if crit else 0.0)
    contact = cue + spec[0] * (0.86 if crit else 1.0)
    release = contact
    if event.hit:
        release += spec[1] + (0.12 if crit else 0.0)
    end = release + spec[2] + (0.16 if crit else 0.0)
    recoil = spec[3] * (1.45 if crit else 1.0)
    shake = spec[4] * (1.4 if crit else 1.0)
    distance = spec[5]


func phase(now: float) -> float:
    if now < contact:
        return IMPACT * clampf((now - cue) / (contact - cue), 0.0, 1.0)
    return lerpf(IMPACT, 1.0, clampf((now - release) / (end - release), 0.0, 1.0))


func impulse(t: float) -> float:
    if t < IMPACT:
        return 0.0
    var kick := 0.16 + 0.84 * smoothstep(IMPACT, 0.56, t)
    if kind == "fist":
        kick += 0.27 * sin(PI * clampf((t - 0.56) / 0.08, 0, 1))
    return kick * (1.0 - smoothstep(0.64, 0.92, t))
