# M18-B 转身与收招

在仓库根目录运行。图集已提交，只有改动像素稿时才需安装 Pillow 并运行 `python tests/m18b_turn/bake.py`。

```powershell
$env:APPDATA = Join-Path $PWD 'builds/turn-data'
New-Item -ItemType Directory -Force $env:APPDATA | Out-Null
$godot = 'D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
& $godot --headless --path game --import
& $godot --headless --path game --fixed-fps 60 --script ../tests/m18b_turn/check.gd
& $godot --path game --windowed --resolution 1280x720 --fixed-fps 60 --script ../tests/m18b_turn/check.gd
```

实窗在日志所示用户目录生成 turn0 至 turn3，依次检查转身、五人收招、对侧胜利姿势、通用职业与骑乘。无头和实窗均检查握点、落地边界、姿势切换、减动终帧与单位数据。

`Puppet.draw` 在 `chain_mode` 后追加 `victory` 和 `victory_phase`。由时间轴传 `idle`、`stride=-1`、`link=0`，胜利类型选 `cool`、`critical`、`boss`、`tired`、`somber`。相位从 0 增到 1 后保持，减动直接取终帧，空串沿用待机。五人按图集行与武器类型匹配，跨职业换武器时用当前武器的通用收势。
