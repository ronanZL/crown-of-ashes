extends RefCounted

const Orders = preload("res://campaign/orders.gd")
const Kit = preload("res://campaign/field_kit.gd")
const Magic = preload("res://spells/grimoire.gd")
const Duos = preload("res://skills/duos.gd")
const Personal = preload("res://personal/map_commands.gd")
const Maps = preload("res://core/contracts/campaign_maps.gd")


static func _ready_actor(game: Node) -> bool:
    if game.mode not in ["selected","moved"] or game.team != 0 or game.selected.is_empty():
        return false
    var u: Dictionary = game.selected
    return u.team == 0 and not u.acted and Magic.Arts.Catalog.ready(u) and not u.get(
        "battle",{}).get("absent",false) and is_same(Personal.Battle.find(game.army,u.id),u)


# 复用射程、视线、地形与战区规则，找到首个目标即停。此处不做伤害预测，
# 避免每件武器和战技都复制整支军队。正式预览仍由 Match.predict 负责。
static func _attack(game: Node, u: Dictionary, art: String = "") -> bool:
    var advanced: bool = game.campaign.chapter >= 2
    var reach := Vector2i(u.min_range,u.max_range)
    var field: Dictionary = game.campaign.flags.get("spell_field",{}) if advanced else {}
    if not Magic.Field.valid(u.pos,game.rows,field):
        return false
    if advanced:
        if Magic.Book.active(u) == "" and u.battle.get("spell_uses",1) <= 0:
            return false
        if art != "" or u.kind == "magic":
            reach = Magic.range_for(u,art)
    var region := Magic.Field.region(u.pos,field)
    for enemy: Dictionary in game.army:
        if enemy.team != 1 or enemy.hp <= 0 or enemy.get("rescued",false) or enemy.get("battle",{}).get("absent",false):
            continue
        var distance := Magic.Field.distance(u.pos,enemy.pos)
        if distance < reach.x or distance > reach.y or distance == 0:
            continue
        if not Magic.Field.valid(enemy.pos,game.rows,field) or Magic.Field.region(enemy.pos,field) != region:
            continue
        if u.kind == "magic" and not Magic.Field.sight(u.pos,enemy.pos,game.rows):
            continue
        return true
    return false


static func _arts(game: Node, first_only: bool = false) -> Array:
    if game.campaign.chapter < 2:
        return []
    var actions := Magic.art_actions(game.selected)
    for action: Dictionary in actions:
        if action.reason != "":
            continue
        if not _attack(game,game.selected,action.id):
            action.reason = "当前没有可攻击的目标"
        elif first_only:
            return [action]
    return actions


static func available_arts(game: Node) -> Array:
    if not _ready_actor(game):
        return []
    return _arts(game).filter(func(a: Dictionary) -> bool: return a.reason == "")


static func _kit(game: Node) -> Array:
    if game.campaign.chapter < 0:
        return []
    var result := []
    for item: Dictionary in Kit.options(game.selected,game.army,game.campaign.chapter,game.campaign.flags):
        if item.id == "return" or item.get("weapon",false) or item.reason != "":
            continue
        if item.has("target"):
            var u: Dictionary = game.selected
            if u.kind != "staff" and u.staff.get("kind") != "staff":
                continue
            if item.target.get("rescued",false) or item.target.get("battle",{}).get("absent",false):
                continue
        result.append(item)
    return result


# 保留原始 bag 下标和治疗对象引用，便于直接交给 Kit.apply。
static func items(game: Node) -> Array:
    if not _ready_actor(game):
        return []
    return _kit(game).filter(func(item: Dictionary) -> bool: return not item.has("target"))


static func heals(game: Node) -> Array:
    if not _ready_actor(game):
        return []
    return _kit(game).filter(func(item: Dictionary) -> bool: return item.has("target"))


static func _spell_reason(game: Node, spell: Dictionary) -> String:
    if spell.reason != "":
        return spell.reason
    var field: Dictionary = game.campaign.flags.get("spell_field",{})
    var u: Dictionary = game.selected
    if spell.effect in ["heal","purify","ward","swap"]:
        var rows := Magic.terrain(game.rows,field)
        for ally: Dictionary in game.army:
            if ally.team != u.team or ally.hp <= 0 or ally.get("battle",{}).get("absent",false):
                continue
            if Magic.Field.distance(u.pos,ally.pos) > spell.range.y:
                continue
            if Magic.Field.plan(u,spell.id,ally.pos,rows,game.army,field,Magic.NONE).ok:
                return ""
    else:
        for cell: Vector2i in Magic.targets(u,spell.id,game.rows,game.army,field):
            if spell.effect != "attack" or not game.at(cell).get("battle",{}).get("absent",false):
                return ""
    return "当前没有施法目标"


static func _duo_reason(game: Node, pair: Dictionary) -> String:
    if pair.reason != "":
        return pair.reason
    var u: Dictionary = game.selected
    var partner := Personal.Battle.find(game.army,pair.partner)
    var camp: Dictionary = game.campaign.company.camp
    if pair.self:
        return Duos.reason(u,partner,u,game.rows,game.army,camp)
    if u.battle.get("spell_uses",1) <= 0:
        return "法术次数不足"
    var reason := "当前没有双人战技目标"
    for foe: Dictionary in game.army:
        if foe.team == u.team or foe.hp <= 0 or foe.get("battle",{}).get("absent",false) or not Duos._reachable(u,foe):
            continue
        reason = Duos.reason(u,partner,foe,game.rows,game.army,camp)
        if reason == "":
            break
    return reason


static func _personal(game: Node) -> Dictionary:
    var u: Dictionary = game.selected
    var info := Personal._active(game,u)
    if info.is_empty():
        return {}
    if u.id == 21:
        info.reason = "仅限主动攻击后折返"
    elif info.reason == "":
        var options := Personal._options(game,u,info,[])
        if options.is_empty() or (info.id == "S" and options.size() < 2):
            info.reason = "没有可以存取的物品" if u.id == 16 else "当前没有合适的目标"
    return info


static func learned(u: Dictionary, spell: Dictionary) -> bool:
    return spell.school == "staff" or spell.id == "bolt" or spell.id in u.get("spells",[])


# 详情页按需查询全部失败原因。菜单只需找到每类首个合法选项。
static func _skills(game: Node, explain: bool) -> Array:
    var result := []
    if game.campaign.chapter < 2:
        return result
    for art: Dictionary in _arts(game,not explain):
        if explain and art.reason != "":
            result.append(art)
        elif not explain and art.reason == "":
            result.append({"id":"art","text":"战技" if game.art_id == "" else "切换战技"})
            break
    for spell: Dictionary in Magic.actions(game.selected):
        if not learned(game.selected,spell):
            continue
        spell.reason = _spell_reason(game,spell)
        if explain and spell.reason != "":
            result.append(spell)
        elif not explain and spell.reason == "":
            result.append({"id":"magic","text":"法术"})
            break
    if game.campaign.contemporary():
        for pair: Dictionary in Duos.options(game.selected,game.army,game.campaign.company.camp):
            pair.reason = _duo_reason(game,pair)
            if explain and pair.reason != "":
                result.append(pair)
            elif not explain and pair.reason == "":
                result.append({"id":"duo","text":"双人技"})
                break
        var star := _personal(game)
        if not star.is_empty():
            if explain and star.reason != "":
                result.append(star)
            elif not explain and star.reason == "":
                result.append({"id":"personal","text":"觉醒"})
    return result


static func unavailable(game: Node) -> Array:
    return _skills(game,true) if _ready_actor(game) else []


static func _wait(game: Node) -> String:
    var u: Dictionary = game.selected
    var site: String = game.campaign.markers().get(u.pos,"")
    if site == "":
        return "待机"
    if game.campaign.chapter == 0:
        if u.pos == Maps.EXIT:
            return "撤离" if u.id == 1 else "待机"
        if u.pos == Maps.CIVILIAN:
            return "救援平民"
    if game.campaign.chapter == 1:
        return "访问" + site if u.pos in [Maps.FORGE,Maps.HUT] else "待机"
    # 后续章节含动态标记，事件条件由章节脚本在结束行动时判定。
    return "行动 · " + site


static func entries(game: Node) -> Array:
    if not _ready_actor(game):
        return []
    if game.campaign.chapter < 0:
        return [{"id":"wait","text":"待机"}]
    var u: Dictionary = game.selected
    var strike := _attack(game,u)
    var weapons := false
    for slot in Orders.slots(u):
        if slot < 0 or Orders.usable(u,slot) != "":
            continue
        weapons = true
        if strike or _attack(game,Orders.compare(u,slot)):
            strike = true
            break
    var result := []
    if strike:
        result.append({"id":"strike","text":"攻击" if game.art_id == "" else "普通攻击"})
    result.append_array(_skills(game,false))
    if weapons and game.mode=="selected":
        result.append({"id":"weapons","text":"武器"})
    var bag := false
    var heal := false
    for item: Dictionary in _kit(game):
        if item.has("target"):
            heal = true
        else:
            bag = true
    if bag:
        result.append({"id":"bag","text":"道具"})
    if heal:
        result.append({"id":"heal","text":"治疗"})
    if game.mode=="selected":
        result.append({"id":"inspect","text":"详情"})
    result.append({"id":"wait","text":_wait(game)})
    return result
