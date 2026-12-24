# 军团肖像

`res://assets/portraits/atlas.gd` 的静态方法 `portrait(id: int, mood: String = "neutral") -> Texture2D` 接受正式名册编号 1–34。未知编号、空表情名和其他未知表情返回 null，调用方可隐藏肖像或自行选用常态。返回共享的 AtlasTexture，请勿直接改写其区域或图集。

| 键 | 表情 | 面部变化 |
| --- | --- | --- |
| neutral | 常态 | 按人物保留眉形、嘴角和视线 |
| tense | 紧张 | 提眉、睁眼、微张嘴与汗滴 |
| smile | 微笑 | 弯眼、腮红、上扬嘴角 |
| grief | 悲痛 | 垂眼、泪痕与下弯嘴角 |
| angry | 愤怒 | 压眉、收紧眼睑与张口 |
| resolve | 决断 | 眉头下压、目光前移与抿唇 |

全员六种表情，单幅透明底 96×112，身体下缘对齐画框底边。原图 1200×1972，每行两人，从左至右按表中顺序，每幅四边各留 2 像素。建议使用最近邻采样，保持 6:7 比例，优先整数倍。整备示例缩至 72×84，个别细线会受采样影响。对话和特写示例分别为 192×224 和 384×448。

造型以名册年龄、初职及已有小精灵的标志色为依据，未指定细节为本次美术设计。埃里克佩桥纹盾，诺埃尔带镜框与卷轴，莉蒂亚佩白羽与封蜡信，伊芙有机械耳轮与胸前核心。肖像为静态半身像，无转职、换装或历史年龄切换。临时盟友和敌人没有对应编号。

## 本地复核

在仓库根目录运行。重建使用 Python 3.12、Pillow 13.0.0，运行游戏无需 Python。

```powershell
python tools/art/portraits/bake.py
Get-FileHash game/assets/portraits/portraits.png
$godot = 'D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
& $godot --headless --path game --import
& $godot --headless --path game --script ../tests/portraits/verify.gd
& $godot --path game --script ../tests/portraits/verify.gd
```

测试检查编号和表情边界、缓存、透明留边、衣装稳定、34 个常态轮廓以及 204 个面部裁切。真实窗口将 6 页角色表和 preview.png 存入本目录 captures，尺寸 1280×720。预览使用独立夹具，台词、编队和特写排版仅用于测试。
