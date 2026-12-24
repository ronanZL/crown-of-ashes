extends RefCounted

const SHEET: Texture2D = preload("res://assets/portraits/portraits.png")
const MOODS := ["neutral", "tense", "smile", "grief", "angry", "resolve"]
const SIZE := Vector2i(96, 112)
const COUNT := 34
static var _regions: Dictionary = {}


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
