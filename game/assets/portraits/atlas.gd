extends RefCounted

const SHEET: Texture2D = preload("res://assets/portraits/portraits.png")
const MOODS := ["neutral", "tense", "smile", "grief", "angry", "resolve"]
const SIZE := Vector2i(96, 112)
const COUNT := 34
static var _regions: Dictionary = {}
const STUDIES := [
    preload("res://assets/cast/hero1.png"), preload("res://assets/cast/hero2.png"),
    preload("res://assets/cast/hero3.png"), preload("res://assets/cast/hero4.png"),
    preload("res://assets/cast/hero5.png")]
const EXPRESSIONS := MOODS + ["shock", "closed", "critical"]
const CRIES := ["我不能再失去任何人！","到此为止。","看准了！","给我让开！","找到破绽了。"]
static var _studies: Dictionary = {}


# 通用界面沿用 6:7 画框，补白只放在头顶。剧情和特写直接取原图。
static func display(id: int, mood: String = "neutral", framed := true) -> Texture2D:
    if id < 1 or id > STUDIES.size():
        return portrait(id,mood)
    var frame := EXPRESSIONS.find(mood)
    if frame < 0:
        return null
    var key := Vector3i(id,frame,int(framed))
    if not _studies.has(key):
        var part := AtlasTexture.new()
        part.atlas = STUDIES[id-1]
        var cell := part.atlas.get_size()/3.0
        var start := (cell*Vector2(frame%3,floori(frame/3.0))).round()
        var bottom: int = [388,400,[393,397,403][floori(frame/3.0)],394,386][id-1]
        part.region = Rect2(start,Vector2(cell.x-1,bottom))
        if framed:
            var pad := roundf(part.region.size.x*7.0/6.0)-bottom
            part.margin = Rect2(0,pad,0,pad)
        part.filter_clip = true
        _studies[key] = part
    return _studies[key]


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
