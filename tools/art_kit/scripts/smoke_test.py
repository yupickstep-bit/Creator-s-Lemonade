import bpy
bpy.ops.wm.read_factory_settings(use_empty=True)
s=bpy.context.scene
bpy.ops.mesh.primitive_uv_sphere_add(segments=64,ring_count=32)
o=bpy.context.object; bpy.ops.object.shade_smooth()
m=bpy.data.materials.new("Rust"); m.use_nodes=True; nt=m.node_tree; N=nt.nodes; L=nt.links
b=N["Principled BSDF"]
n=N.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value=6; n.inputs["Detail"].default_value=12
r=N.new("ShaderNodeValToRGB"); r.color_ramp.elements[0].position=0.45; r.color_ramp.elements[1].position=0.55
L.new(n.outputs["Fac"],r.inputs["Fac"])
mix=N.new("ShaderNodeMix"); mix.data_type='RGBA'
mix.inputs[6].default_value=(0.75,0.76,0.78,1); mix.inputs[7].default_value=(0.35,0.12,0.04,1)
L.new(r.outputs["Color"],mix.inputs[0]); L.new(mix.outputs[2],b.inputs["Base Color"])
L.new(r.outputs["Color"],b.inputs["Roughness"])
inv=N.new("ShaderNodeMath"); inv.operation='SUBTRACT'; inv.inputs[0].default_value=1
L.new(r.outputs["Color"],inv.inputs[1]); L.new(inv.outputs[0],b.inputs["Metallic"])
bm=N.new("ShaderNodeBump"); bm.inputs["Strength"].default_value=0.3
L.new(n.outputs["Fac"],bm.inputs["Height"]); L.new(bm.outputs["Normal"],b.inputs["Normal"])
o.data.materials.append(m)
bpy.ops.object.camera_add(location=(0,-4,0.6),rotation=(1.42,0,0)); s.camera=bpy.context.object
bpy.ops.object.light_add(type='AREA',location=(3,-3,4)); bpy.context.object.data.energy=800
w=bpy.data.worlds.new("W"); s.world=w; w.use_nodes=True; w.node_tree.nodes["Background"].inputs[0].default_value=(0.05,0.05,0.06,1)
s.render.engine='CYCLES'; s.cycles.samples=24; s.cycles.use_denoising=False
s.render.resolution_x=s.render.resolution_y=512
s.render.image_settings.file_format='PNG'; s.render.filepath='/home/claude/test_render.png'
bpy.ops.render.render(write_still=True)
