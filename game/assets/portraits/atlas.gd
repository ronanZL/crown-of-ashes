extends RefCounted

const SHEET: Texture2D = preload("res://assets/portraits/portraits.png")
const MOODS := ["neutral", "tense", "smile", "grief", "angry", "resolve"]
const SIZE := Vector2i(96, 112)
const COUNT := 34
static var _regions: Dictionary = {}
# 大图按需加载，最近使用的八人共用纹理。已挂在界面的 AtlasTexture 自持引用。
const CACHE_SIZE := 8
const BOTTOMS := [
    388,400,[393,397,403],394,386,
    404,395,410,414,[410,411,412],409,[397,395,403],
    406,407,407,396,398,408,404,
    404,401,400,394,398,400,393,
    ]
# 后八张的下缘与行间距略有不同，单独记录每行，避免相邻发梢串入。
const TOP := [[0,418,830], [0,418,836], [0,418,836], [0,418,836],
    [0,418,836], [0,402,820], [0,406,832], [0,418,830]]
const BOTTOM := [[393,808,1225], [406,824,1241], [395,814,1232], [403,821,1239],
    [401,819,1237], [393,807,1230], [395,813,1231], [401,820,1246]]
const EXPRESSIONS := MOODS + ["shock", "closed", "critical"]
const CRIES := ["我不能再失去任何人！","到此为止。","看准了！","给我让开！","找到破绽了。",
    "一步也别想越过！","这次，算准了！","正好验证一下。","躲到我身后！","把孩子还给我！",
    "借道了。","轮到我保护大家！","枪尖，别颤。","接稳了！","这一次，我看清了。",
    "这笔账，该结了。","听清最后一拍。","哥哥，我听见了。","雾散了。","全军，向前！",
    "随我俯冲！","只破城门！","谈判结束。","我还记得他们的名字。","看清你的选择。",
    "以龙眠之名。","茶还温着。","脉搏，我看得见。","锁定完成。","老狼的牙还在！",
    "风向正好！","这一剑是我自己的！","这笔算加班。","看清被你们逐出的力量。"]
static var _studies: Dictionary = {}


# 通用界面沿用 6:7 画框，补白只放在头顶。剧情和特写直接取原图。
static func display(id: int, mood: String = "neutral", framed := true) -> Texture2D:
    if id < 1 or id > COUNT:
        return portrait(id,mood)
    var frame := EXPRESSIONS.find(mood)
    if frame < 0:
        return null
    var key := frame+int(framed)*EXPRESSIONS.size()
    var cache: Dictionary = _studies.get(id,{})
    _studies.erase(id)
    _studies[id] = cache
    if _studies.size()>CACHE_SIZE:
        _studies.erase(_studies.keys()[0])
    if not cache.has(key):
        var part := AtlasTexture.new()
        part.atlas = load("res://assets/cast/hero%d.png"%id) as Texture2D
        if not part.atlas:
            return portrait(id,mood if mood in MOODS else "resolve")
        var cell := part.atlas.get_size()/3.0
        var start := (cell*Vector2(frame%3,floori(frame/3.0))).round()
        if frame==7:
            start.x -= float({16:4,17:12,19:4}.get(id,0))
        var row := floori(frame/3.0)
        var width := cell.x-1
        var bottom: int
        if id>=27:
            start.y = TOP[id-27][row]
            bottom = BOTTOM[id-27][row]-int(start.y)
            if frame==7: width = 412
        else:
            var heights: Variant = BOTTOMS[id-1]
            bottom = heights[row] if heights is Array else heights
        part.region = Rect2(start,Vector2(width,bottom))
        if id==7:
            part.region.position.x = 401*(frame%3)
            part.region.size.x = 451 if frame==8 else 400
        if framed:
            var pad := roundf(part.region.size.x*7.0/6.0)-bottom
            part.margin = Rect2(0,pad,0,pad)
        part.filter_clip = true
        cache[key] = part
    return cache[key]


static func portrait(id: int, mood: String = "neutral") -> Texture2D:
    var frame := MOODS.find(mood)
    if id < 1 or id > COUNT or frame < 0:
        return null
    var key := (id - 1) * MOODS.size() + frame
    if not _regions.has(key):
        # 每行两人，每帧四边各留两像素透明间距。
        var origin := Vector2i(key % 12, key / 12) * (SIZE + Vector2i(4, 4))
        var tile := AtlasTexture.new()
        tile.atlas = SHEET
        tile.region = Rect2i(origin + Vector2i(2, 2), SIZE)
        tile.filter_clip = true
        _regions[key] = tile
    return _regions[key]
