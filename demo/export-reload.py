"""Run with Blender 4.3 --background --python demo/export-reload.py or Python with bpy 4.3."""
from pathlib import Path
import bpy

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.mesh.primitive_cube_add(location=(0, -1, 0))
block = bpy.context.object
block.name = 'Forward (-Y) block'
paint = bpy.data.materials.new('Ochre')
paint.use_nodes = True
paint.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (0.8, 0.3, 0.1, 1)
block.data.materials.append(paint)
for depth in (1, 3):
    block.dimensions = (2, depth, 0.5)
    bpy.context.view_layer.update()
    target = Path(__file__).parent / f'block-{depth}.glb'
    bpy.ops.export_scene.gltf(filepath=str(target.resolve()), export_format='GLB', export_yup=True)
