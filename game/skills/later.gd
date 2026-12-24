extends RefCounted

# 首列为首次可选章节，其余列遵循 Catalog 的名称、说明、修正、武器、费用。
# 动态条件与对局数值在下方统一计算，所有倍率在伤害链中才取整。
const BOOK := {
    "rune_edge":[5,"符文刃","本击改用魔力对魔防",{},"sword",3],
    "point_blank":[5,"贴弦射","可贴身射击，贴身时回避+20",{},"bow",3],
    "second_wind":[5,"轻骑换步","移动后，若装备超重则抵消超重惩罚",{}],
    "outreach":[5,"长兵压制","自身够得着而敌人无法还击时暴击+12",{"crit":12}],

    "hero_blow":[6,"奋勇一击","每损失4生命伤害+1，最多+10",{},"",4],
    "breach":[6,"拆城锤","对建筑威力加倍并无视物防",{},"axe",4],
    "brace_charge":[6,"迎枪阵","受移动至少3格的敌人攻击时攻速+4、免遭速度追击",{"speed":4,"block":1},"lance"],
    "spare_blade":[6,"钝刃巧用","武器耐久耗尽时命中+15、暴击回避+10",{"hit":15,"dodge":10}],

    "ice_lock":[7,"冰牢","命中后敌方移动上限为0，持续一轮",{},"magic",2],
    "clean_cut":[7,"涤尘","开战前暂时压制自身异常，出手后解除",{},"",3],
    "poise":[7,"沉着","无视命中与回避降低的异常",{}],
    "read_spell":[7,"辨咒","受魔法攻击时，魔防的一半转为反击命中加成",{}],

    "palm":[8,"截脉掌","对魔法对手封反，否则忽略40%物防",{},"fist",4],
    "draw":[8,"拔刀术","首击伤害追加正攻速差，最多8",{},"sword",4],
    "brawler":[8,"徒手卸兵","敌重高于己重时，按重量差提升回避，每点+3",{},"fist"],
    "field_medic":[8,"护送伤员","有相邻濒危友军时暴击回避+100",{"dodge":100}],

    "rampart":[9,"城垣反冲","本击攻击追加自身物防的一半，回避-15",{"avoid":-15},"",4],
    "crossfire":[9,"交叉火网","若另有友军武器覆盖目标，必中且命中后破甲",{},"bow",4],
    "bodyguard":[9,"孤盾","无相邻友军时受远攻伤害-35%",{"reduce":35}],
    "raider":[9,"夺路","从道路向非道路发起攻击时，物防穿透35%、命中+10",{"pierce":35,"hit":10}],

    "nightfall":[10,"永夜","命中后敌方暴击与暴击回避各-20一轮",{"status":"eclipse"},"magic",2],
    "sunder":[10,"逆鳞枪","对龙族武器威力三倍，保留更高特效",{},"lance",4],
    "cinder":[10,"余烬","对燃烧目标的魔法攻击忽略魔防，禁止自身暴击",{"shred":100,"safe":1}],
    "unburden":[10,"破釜","有异常时将自身负重降至0并提高暴击10",{}],

    "avenge":[11,"雪恨","对上次伤害自己者增伤50%，禁止其反击",{},"",5],
    "rescue_fire":[11,"解围箭","每名紧邻目标的其他友军提供4伤害，最多12",{},"bow",3],
    "picket":[11,"背靠背","背后有友军时免受速度追击，反击命中+15",{}],
    "attrition":[11,"疲敌","对手每有一种异常，自身受伤减10%，最多30%",{}],

    "dive":[12,"俯冲突刺","飞行攻击地面目标时固定增伤5并降低敌人攻速4一轮",{},"lance",4],
    "dismount":[12,"落马斩","对地面骑乘必中，命中后攻击-3且移动上限为1一轮",{},"sword",4],
    "wings":[12,"翼阵","相邻飞行友军提供命中+10与双防+2",{"hit":10,"def":2,"res":2}],
    "intercept":[12,"截弦","被弓攻击时，若能反击则将反击提前",{"first":1}],

    "hallow":[13,"圣印","本击把自身魔防转为等量暴击率，命中后削弱魔防",{"status":"curse"},"magic",2],
    "reprisal":[13,"赎罪盾击","本战受伤减半，造成的伤害降至75%",{"reduce":50,"scale":75},"",4],
    "faith":[13,"同祷","两格内有另一名法术或杖使用者时，魔攻追加自身幸运的三分之一",{}],
    "rank_break":[13,"越阶挑战","对更高等级敌人，按等级差每级命中+3、暴击+1",{}],

    "grove":[14,"穿林箭","目标位于森林时抵消地面森林的回避与防御，并封反",{},"bow",4],
    "root_song":[14,"根脉回响","自身相邻每格森林提供3魔攻，命中后目标移动上限为1一轮",{},"magic",2],
    "ford":[14,"水岸伏击","紧邻河流时远攻射击暴击+15、命中+5",{"crit":15,"hit":5},"bow"],
    "weather_eye":[14,"识风","强风或雨雪中对远程攻击获得回避+15和魔防+3",{"avoid":15,"res":3}],

    "equalize":[15,"裁决","按目标基础双防中较低者选择物理或魔法，持平用物理",{},"",4],
    "lockstep":[15,"铁索","命中后本轮目标不可速度追击且物防-2",{"status":"chain"},"",4],
    "counterweight":[15,"借力","近战反击时，追加敌方超重值的伤害，最多8",{}],
    "twin_guard":[15,"折光","物防与魔防差值的一半补给较低项",{}],

    "banner":[16,"归乡旗","两格内每名受伤友军使自身双防+1，最多4",{}],
    "edict":[16,"威慑","主动攻击较低等级敌人时，禁止敌人反击",{"silence":1}],
    "free_step":[16,"自由之刃","移动至少两格且无相邻友军时无视敌人一半双防",{"pierce":50,"shred":50}],
    "chorus":[16,"和声","三格内每名A级以上伙伴使攻速+1，最多3",{}],

    "viper":[17,"蛇行剑","让命中率降低20，以100%物理穿透攻击",{"hit":-20,"pierce":100},"sword",5],
    "twin_spark":[17,"双极星","两次魔法攻击，各按50%伤害并无视40%魔防",{"double":1,"scale":50,"shred":40},"magic",3],
    "iron_oath":[17,"军纪","满血且相邻友军持同类武器时，本战免疫攻击与攻速下降",{}],
    "predator":[17,"孤猎","主动攻击无相邻援军的敌人时，速度追击门槛降为2",{"threshold":2}],
    "vigil":[17,"夜哨","敌方阶段首次受攻时回避+15且免遭追击",{"avoid":15,"block":1}],

    "last_arrow":[18,"绝响","按使用前剩余耐久追加伤害，至多10，不能暴击",{"safe":1},"bow",5],
    "hammerfall":[18,"山崩","伤害追加武器原重的一半，命中后敌双防-3一轮",{"status":"crushed"},"axe",5],
    "mirror":[18,"照心","对手武器暴击高于己方时，将差值转为暴击回避",{}],
    "reckless":[18,"舍盾","主动近战时把物防的一半转给攻击，同时扣除该物防",{}],

    "judgement":[19,"破誓","目标每有一种异常，增伤25%，最多三种",{},"",5],
    "unison":[19,"终曲","命中后目标一轮内无法反击，自身本战不可暴击",{"safe":1,"status":"mute"},"",6],
    "last_watch":[19,"余火长明","生命低于三成时，魔防的三分之一追加到武器威力后的伤害",{}],
    "balance_scale":[19,"均衡","力魔相差不超过2时，暴击+12且双防穿透20%",{"crit":12,"pierce":20,"shred":20}],
    "sunrise":[19,"破晓","目标满血且装备超重时，按其超重值每点追加5%暴击",{}],
}

const ROUTES := {"banner":"A","edict":"B","free_step":"C","chorus":"S"}
const ROLES := {
    "brawler":["格斗士","拳术大师","武僧","狂战士"],
    "rampart":["重甲兵","将军","重装骑士","重装统帅","破城骑士"],
    "wings":["飞马骑士","苍翼骑士","圣翼骑士","龙骑士","龙骑统帅","黑龙骑统帅","龙枪骑士","狮鹫骑士","金翼骑士","圣裁骑士"],
    "viper":["剑士","剑圣","幻影剑士","刺客","侠盗","勇者","王族剑士","誓约领主"],
}


static func gate(u: Dictionary,id: String) -> String:
    var settings: Dictionary = u.arts if u.get("arts") is Dictionary else {}
    if ROUTES.has(id) and settings.get("route",u.get("route","")) != ROUTES[id]:
        return "需要%s路线" % ROUTES[id]
    if ROLES.has(id) and u.get("role","") not in ROLES[id]:
        return "限职业：" + "、".join(ROLES[id])
    if id in ["wings","dive"] and not u.get("flying",false):
        return "需要飞行状态"
    if id == "last_arrow" and (not u.has("durability") or u.get("infinite",false)):
        return "需要有限耐久的弓"
    return ""


static func _distance(u: Dictionary,v: Dictionary) -> int:
    var delta: Vector2i = (u.pos-v.pos).abs()
    return delta.x+delta.y


static func _over(u: Dictionary) -> int:
    return maxi(0,u.wt-u.con)


static func _as(u: Dictionary) -> int:
    return maxi(0,u.spd-_over(u))


static func _tiles(u: Dictionary,rows: Array,tile: String) -> int:
    var n := 0
    for offset: Vector2i in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
        var pos: Vector2i = u.pos+offset
        if pos.y >= 0 and pos.y < rows.size() and pos.x >= 0 and pos.x < rows[pos.y].length():
            n += int(rows[pos.y][pos.x] == tile)
    return n


static func _near(u: Dictionary,allies: Array,condition: String) -> int:
    var n := 0
    for other: Dictionary in allies:
        var dist := _distance(u,other)
        match condition:
            "medic": n += int(dist == 1 and other.hp*10 < other.max_hp*3)
            "wings": n += int(dist == 1 and other.get("flying",false))
            "faith": n += int(dist <= 2 and other.kind in ["magic","staff"])
            "banner": n += int(dist <= 2 and other.hp < other.max_hp)
            "chorus":
                if dist <= 3 and other.id >= 1 and other.id <= 34 and u.battle.get("bonds") is Dictionary:
                    n += int(u.battle.bonds.get(str(other.id),0) in [3,4,5])
            "oath": n += int(dist == 1 and other.kind == u.kind)
    return n


static func passive(id: String,u: Dictionary,foe: Dictionary,attack: bool,rows: Array,
        allies: Array,army: Array,friends: int) -> Dictionary:
    var moved: int = u.battle.get("moved",0)
    var dist := _distance(u,foe)
    var magic: bool = u.kind == "magic" or u.get("magic",false)
    var res: int = u.get("res",0)
    var own: int = u.get("level",1)
    var enemy: int = foe.get("level",1)
    var statuses: Array = foe.get("battle",{}).get("ailments",[])
    var valid := false
    match id:
        "second_wind":
            if moved > 0 and _over(u) > 0:
                return {"weight":_over(u)}
        "outreach": valid = attack and (dist < foe.min_range or dist > foe.max_range)
        "brace_charge": valid = not attack and foe.get("battle",{}).get("moved",0) >= 3
        "spare_blade": valid = u.get("durability",1) == 0 and not u.get("infinite",false)
        "poise": return {"ignore_aim":1}
        "read_spell":
            if not attack and (foe.kind == "magic" or foe.get("magic",false)):
                return {"hit":floori(res/2.0)}
        "brawler":
            if foe.wt > u.wt:
                return {"avoid":3*(foe.wt-u.wt)}
        "field_medic": valid = _near(u,allies,"medic") > 0
        "bodyguard": valid = friends == 0 and dist > 1 and not attack
        "raider": valid = attack and rows[u.pos.y][u.pos.x] == "=" and rows[foe.pos.y][foe.pos.x] != "="
        "cinder": valid = magic and foe.get("battle",{}).get("burning",false)
        "unburden":
            if not u.battle.get("ailments",[]).is_empty():
                return {"weight":u.wt,"crit":10}
        "picket":
            for ally: Dictionary in allies:
                if ally.pos == u.pos*2-foe.pos and dist == 1:
                    return {"block":1,"hit":0 if attack else 15}
        "attrition":
            if not statuses.is_empty():
                return {"reduce":mini(3,statuses.size())*10}
        "wings": valid = _near(u,allies,"wings") > 0
        "intercept": valid = not attack and foe.kind == "bow"
        "faith":
            if magic and _near(u,allies,"faith") > 0:
                return {"atk":floori(u.luck/3.0)}
        "rank_break":
            if enemy > own:
                return {"hit":3*(enemy-own),"crit":enemy-own}
        "ford": valid = dist >= 2 and _tiles(u,rows,"r") > 0
        "weather_eye": valid = not attack and dist > 1 and u.battle.get("weather","") in ["wind","rain","snow"]
        "counterweight":
            if not attack and dist == 1 and _over(foe) > 0:
                return {"flat":mini(8,_over(foe))}
        "twin_guard":
            var half := floori(absi(u.def-res)/2.0)
            return {"def":half} if u.def < res else {"res":half}
        "banner":
            var n := mini(4,_near(u,allies,"banner"))
            if n > 0:
                return {"def":n,"res":n}
        "edict": valid = attack and own > enemy
        "free_step": valid = moved >= 2 and friends == 0
        "chorus":
            var n := mini(3,_near(u,allies,"chorus"))
            if n > 0:
                return {"speed":n}
        "iron_oath":
            if u.hp == u.max_hp and _near(u,allies,"oath") > 0:
                return {"ignore_power":1}
        "predator":
            if attack:
                for other: Dictionary in army:
                    if other.team == foe.team and other.hp > 0 and _distance(foe,other) == 1 \
                            and not other.get("rescued",false) and not other.get("battle",{}).get("absent",false):
                        return {}
                valid = true
        "vigil": valid = not attack and not u.battle.get("defended",false)
        "mirror":
            if foe.crit > u.crit:
                return {"dodge":foe.crit-u.crit}
        "reckless":
            if attack and dist == 1:
                var half := floori(u.def/2.0)
                return {"def":-half,"atk":half}
        "last_watch":
            if u.hp*10 < u.max_hp*3:
                return {"flat":floori(res/3.0)}
        "balance_scale": valid = absi(u.str-u.get("mag",0)) <= 2
        "sunrise":
            if foe.hp == foe.max_hp and _over(foe) > 0:
                return {"crit":5*_over(foe)}
    return BOOK[id][3] if valid else {}


static func source(u: Dictionary,foe: Dictionary,id: String) -> Dictionary:
    if id not in ["rune_edge","equalize","point_blank","clean_cut"]:
        return u
    var copy := u.duplicate(true)
    match id:
        "point_blank": copy.min_range = 1
        "clean_cut": copy.battle.erase("ailments")
        "rune_edge": copy.magic = true
        "equalize":
            copy.magic = foe.get("res",0) < foe.def
            if not copy.magic and copy.kind == "magic":
                copy.kind = "physical"
    return copy


static func active(id: String,u: Dictionary,d: Dictionary,rows: Array,army: Array) -> Dictionary:
    var mods: Dictionary = BOOK[id][3].duplicate()
    var grounded: bool = not d.get("flying",false)
    match id:
        "point_blank":
            if _distance(u,d) == 1:
                mods.avoid = 20
        "hero_blow": mods.flat = clampi(floori((u.max_hp-u.hp)/4.0),0,10)
        "breach":
            if d.get("building",false):
                mods.atk = u.mt
                mods.pierce = 100
        "palm":
            if d.kind == "magic" or d.get("magic",false):
                mods.silence = 1
            else:
                mods.pierce = 40
        "draw": mods.flat = clampi(_as(u)-_as(d),0,8)
        "rampart": mods.atk = floori(u.def/2.0)
        "crossfire","rescue_fire":
            var nearby := 0
            for other: Dictionary in army:
                if other.id == u.id or other.team != u.team or other.hp <= 0 or other.get("disabled",false) \
                        or other.get("rescued",false) or other.get("battle",{}).get("absent",false):
                    continue
                var dist := _distance(other,d)
                nearby += int(dist == 1)
                if id == "crossfire" and dist >= other.min_range and dist <= other.max_range \
                        and other.get("battle",{}).get("spell_uses",1) > 0:
                    mods.sure = 1
                    mods.status = "broken"
            if id == "rescue_fire":
                mods.flat = mini(3,nearby)*4
        "sunder":
            if d.kind == "dragon" or d.get("dragon",false):
                mods.atk = u.mt*(1 if d.mounted and grounded else 2)
        "avenge":
            if u.battle.get("last_attacker",-1) == d.id:
                mods.scale = 150
                mods.silence = 1
        "dive":
            if grounded:
                mods.flat = 5
                mods.status = "slow"
        "dismount":
            if d.mounted and grounded:
                mods.sure = 1
                mods.status = "weak"
        "hallow": mods.crit = u.get("res",0)
        "grove":
            if rows[d.pos.y][d.pos.x] == "f":
                mods.silence = 1
                if grounded:
                    mods.hit = 20
                    mods.atk = 1
        "root_song": mods.atk = 3*_tiles(u,rows,"f")
        "last_arrow": mods.flat = mini(10,u.durability)
        "hammerfall": mods.flat = floori(u.wt/2.0)
        "judgement": mods.scale = 100+25*mini(3,d.get("battle",{}).get("ailments",[]).size())
    return mods
