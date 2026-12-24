"""CPU-only smoke test. No GPU or downloaded scene required."""
from pathlib import Path
import bpy

scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 2
scene.cycles.use_denoising = False
scene.camera.data.type = "ORTHO"
scene.camera.data.ortho_scale = 5
scene.render.resolution_x = scene.render.resolution_y = 64
scene.render.resolution_percentage = 100
scene.render.film_transparent = True
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
out = Path(__file__).resolve().parents[1] / "builds" / "blender-test.png"
out.parent.mkdir(exist_ok=True)
scene.render.filepath = str(out)
bpy.ops.render.render(write_still=True)
image = bpy.data.images.load(str(out))
alpha = list(image.pixels)[3::4]
assert min(alpha) == 0 and max(alpha) == 1
print("COA_BLENDER_OK", bpy.app.version_string)
