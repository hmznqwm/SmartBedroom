import bpy
import bmesh
import math
import os
import sys

print("=== Starting Smart Sleep Enclosure 3D Generator (v3 with MQ-2 Sensor) ===")

OUTPUT_DIR = r"C:\Semester 3\CS\SmartSleepDetectorWokwi\enclosure_3d"
RENDERS_DIR = os.path.join(OUTPUT_DIR, "renders")
os.makedirs(RENDERS_DIR, exist_ok=True)

# -------------------------------------------------------------
# 1. Clean Scene
# -------------------------------------------------------------
bpy.ops.wm.read_factory_settings(use_empty=True)

scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'
scene.unit_settings.scale_length = 1.0  # 1 unit = 1 meter standard (dimensions in mm display)
scene.unit_settings.length_unit = 'MILLIMETERS'

# -------------------------------------------------------------
# 2. Materials Setup
# -------------------------------------------------------------
def create_pbr_material(name, diffuse_color=(0.9, 0.9, 0.9, 1.0), roughness=0.3, metallic=0.0, transmission=0.0, emission_color=(0,0,0,1), emission_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.diffuse_color = diffuse_color  # Crucial for solid viewport color display!
    
    nodes = mat.node_tree.nodes
    nodes.clear()
    
    node_bsdf = nodes.new(type='ShaderNodeBsdfPrincipled')
    node_bsdf.location = (0, 0)
    
    if "Base Color" in node_bsdf.inputs:
        node_bsdf.inputs["Base Color"].default_value = diffuse_color
    if "Roughness" in node_bsdf.inputs:
        node_bsdf.inputs["Roughness"].default_value = roughness
    if "Metallic" in node_bsdf.inputs:
        node_bsdf.inputs["Metallic"].default_value = metallic
    if "Transmission Weight" in node_bsdf.inputs:
        node_bsdf.inputs["Transmission Weight"].default_value = transmission
    elif "Transmission" in node_bsdf.inputs:
        node_bsdf.inputs["Transmission"].default_value = transmission
        
    if emission_strength > 0:
        if "Emission Color" in node_bsdf.inputs:
            node_bsdf.inputs["Emission Color"].default_value = emission_color
        elif "Emission" in node_bsdf.inputs:
            node_bsdf.inputs["Emission"].default_value = emission_color
        if "Emission Strength" in node_bsdf.inputs:
            node_bsdf.inputs["Emission Strength"].default_value = emission_strength
            
    node_output = nodes.new(type='ShaderNodeOutputMaterial')
    node_output.location = (300, 0)
    mat.node_tree.links.new(node_bsdf.outputs['BSDF'], node_output.inputs['Surface'])
    return mat

mat_body_white   = create_pbr_material("Mat_Body_White",   diffuse_color=(0.92, 0.94, 0.96, 1.0), roughness=0.28, metallic=0.01)
mat_faceplate    = create_pbr_material("Mat_Faceplate",    diffuse_color=(0.13, 0.15, 0.19, 1.0), roughness=0.32, metallic=0.05)
mat_pir_bezel    = create_pbr_material("Mat_PIR_Bezel",    diffuse_color=(0.32, 0.36, 0.42, 1.0), roughness=0.25, metallic=0.25)
mat_pir_fresnel  = create_pbr_material("Mat_PIR_Fresnel",  diffuse_color=(0.88, 0.92, 0.98, 0.75), roughness=0.35, transmission=0.82)
mat_mq2_mesh     = create_pbr_material("Mat_MQ2_Mesh",     diffuse_color=(0.82, 0.84, 0.87, 1.0), roughness=0.20, metallic=0.92) # Stainless steel mesh
mat_mq2_rim      = create_pbr_material("Mat_MQ2_Rim",      diffuse_color=(0.28, 0.30, 0.35, 1.0), roughness=0.25, metallic=0.40)
mat_led_red      = create_pbr_material("Mat_LED_Red",      diffuse_color=(1.00, 0.08, 0.12, 1.0), roughness=0.1, emission_color=(1.0, 0.08, 0.10, 1.0), emission_strength=10.0)
mat_led_yellow   = create_pbr_material("Mat_LED_Yellow",   diffuse_color=(1.00, 0.78, 0.05, 1.0), roughness=0.1, emission_color=(1.0, 0.78, 0.05, 1.0), emission_strength=10.0)
mat_badge_blue   = create_pbr_material("Mat_Badge_Blue",   diffuse_color=(0.12, 0.60, 0.95, 1.0), roughness=0.3, metallic=0.15)
mat_rubber_feet  = create_pbr_material("Mat_Rubber_Feet",  diffuse_color=(0.06, 0.06, 0.08, 1.0), roughness=0.85, metallic=0.0)
mat_metal_brass  = create_pbr_material("Mat_Metal_Brass",  diffuse_color=(0.85, 0.68, 0.22, 1.0), roughness=0.25, metallic=0.95)
mat_metal_dark   = create_pbr_material("Mat_Metal_Dark",   diffuse_color=(0.18, 0.18, 0.22, 1.0), roughness=0.3, metallic=0.85)

# -------------------------------------------------------------
# 3. Parametric Geometry
# -------------------------------------------------------------
W = 0.128        # 128 mm width (X)
D = 0.094        # 94 mm depth (Y)
H_BACK = 0.048   # 48 mm back height (Z)
H_FRONT = 0.032  # 32 mm front height (Z)
WALL = 0.0028    # 2.8 mm wall thickness
LID_THICK = 0.0032 # 3.2 mm top lid thickness
CORNER_R = 0.012 # 12 mm fillet radius

def get_sloped_z(py):
    t = (py + D/2.0) / D
    return H_FRONT + t * (H_BACK - H_FRONT)

def generate_rounded_rect_pts(w, d, r, segments=10):
    hw = w / 2.0
    hd = d / 2.0
    rad = min(r, hw * 0.45, hd * 0.45)
    corners = [
        (hw - rad, -hd + rad, -math.pi/2, 0),
        (hw - rad,  hd - rad, 0, math.pi/2),
        (-hw + rad,  hd - rad, math.pi/2, math.pi),
        (-hw + rad, -hd + rad, math.pi, 3*math.pi/2)
    ]
    pts = []
    for cx, cy, start_ang, end_ang in corners:
        for i in range(segments):
            th = start_ang + (end_ang - start_ang) * (i / float(segments))
            pts.append((cx + rad * math.cos(th), cy + rad * math.sin(th)))
    return pts

# A. Build Base Shell
pts_outer = generate_rounded_rect_pts(W, D, CORNER_R, segments=12)
pts_inner = generate_rounded_rect_pts(W - 2*WALL, D - 2*WALL, max(0.004, CORNER_R - WALL), segments=12)

bm_base = bmesh.new()
n_pts = len(pts_outer)

v_out_bot = [bm_base.verts.new((x, y, 0.0)) for x, y in pts_outer]
v_out_top = [bm_base.verts.new((x, y, get_sloped_z(y))) for x, y in pts_outer]
v_in_bot  = [bm_base.verts.new((x, y, WALL)) for x, y in pts_inner]
v_in_top  = [bm_base.verts.new((x, y, get_sloped_z(y))) for x, y in pts_inner]
bm_base.verts.ensure_lookup_table()

for i in range(n_pts):
    nxt = (i + 1) % n_pts
    bm_base.faces.new([v_out_bot[i], v_out_bot[nxt], v_out_top[nxt], v_out_top[i]])
    bm_base.faces.new([v_in_top[i], v_in_top[nxt], v_in_bot[nxt], v_in_bot[i]])
    bm_base.faces.new([v_out_top[i], v_in_top[i], v_in_top[nxt], v_out_top[nxt]])

bm_base.faces.new(list(reversed(v_out_bot)))
bm_base.faces.new(v_in_bot)
bmesh.ops.recalc_face_normals(bm_base, faces=bm_base.faces[:])

mesh_base = bpy.data.meshes.new("Enclosure_Base_Mesh")
bm_base.to_mesh(mesh_base)
bm_base.free()

obj_base = bpy.data.objects.new("Enclosure_Base", mesh_base)
bpy.context.collection.objects.link(obj_base)
obj_base.data.materials.append(mat_body_white)

# B. Build Solid Sloped Top Lid
bm_lid = bmesh.new()
pts_lid = generate_rounded_rect_pts(W, D, CORNER_R, segments=12)
n_lid = len(pts_lid)

v_lid_bot = [bm_lid.verts.new((x, y, get_sloped_z(y))) for x, y in pts_lid]
v_lid_top = [bm_lid.verts.new((x, y, get_sloped_z(y) + LID_THICK)) for x, y in pts_lid]
bm_lid.verts.ensure_lookup_table()

for i in range(n_lid):
    nxt = (i + 1) % n_lid
    bm_lid.faces.new([v_lid_bot[i], v_lid_bot[nxt], v_lid_top[nxt], v_lid_top[i]])

bm_lid.faces.new(list(reversed(v_lid_bot)))
bm_lid.faces.new(v_lid_top)
bmesh.ops.recalc_face_normals(bm_lid, faces=bm_lid.faces[:])

mesh_lid = bpy.data.meshes.new("Enclosure_Lid_Mesh")
bm_lid.to_mesh(mesh_lid)
bm_lid.free()

obj_lid = bpy.data.objects.new("Enclosure_Lid", mesh_lid)
bpy.context.collection.objects.link(obj_lid)
obj_lid.data.materials.append(mat_faceplate)

# -------------------------------------------------------------
# 4. Sensor Features & Cutouts on Top Lid
# -------------------------------------------------------------
slope_tan = (H_BACK - H_FRONT) / D
slope_ang = math.atan(slope_tan)

# 1. PIR Motion Sensor (Center)
pir_x = 0.0
pir_y = -0.005
pir_z = get_sloped_z(pir_y) + LID_THICK / 2.0

bpy.ops.mesh.primitive_cylinder_add(
    radius=0.0118, depth=0.020, vertices=48,
    location=(pir_x, pir_y, pir_z), rotation=(slope_ang, 0, 0)
)
pir_cutter = bpy.context.active_object
pir_cutter.name = "PIR_Cutter"

# PIR Outer Bezel Ring
bpy.ops.mesh.primitive_cylinder_add(
    radius=0.0135, depth=0.0016, vertices=48,
    location=(pir_x, pir_y, pir_z + 0.0018), rotation=(slope_ang, 0, 0)
)
pir_bezel = bpy.context.active_object
pir_bezel.name = "PIR_Bezel"
pir_bezel.data.materials.append(mat_pir_bezel)

# PIR Dome (Translucent Fresnel Lens)
bpy.ops.mesh.primitive_uv_sphere_add(
    radius=0.0115, segments=32, ring_count=16,
    location=(pir_x, pir_y, pir_z + 0.004), rotation=(slope_ang, 0, 0)
)
pir_dome = bpy.context.active_object
pir_dome.name = "PIR_Fresnel_Dome"
pir_dome.scale = (1.0, 1.0, 0.72)
pir_dome.data.materials.append(mat_pir_fresnel)

# 2. MQ-2 Smoke/Gas Sensor (Upper Right: Round Ø 20.5 mm)
mq2_x = 0.038
mq2_y = 0.014
mq2_z = get_sloped_z(mq2_y) + LID_THICK / 2.0

bpy.ops.mesh.primitive_cylinder_add(
    radius=0.0103, depth=0.020, vertices=48, # Ø 20.6 mm
    location=(mq2_x, mq2_y, mq2_z), rotation=(slope_ang, 0, 0)
)
mq2_cutter = bpy.context.active_object
mq2_cutter.name = "MQ2_Cutter"

# MQ-2 Bezel Collar
bpy.ops.mesh.primitive_cylinder_add(
    radius=0.0118, depth=0.0016, vertices=48,
    location=(mq2_x, mq2_y, mq2_z + 0.0018), rotation=(slope_ang, 0, 0)
)
mq2_bezel = bpy.context.active_object
mq2_bezel.name = "MQ2_Bezel"
mq2_bezel.data.materials.append(mat_mq2_rim)

# MQ-2 Stainless Steel Mesh Cylinder Head
bpy.ops.mesh.primitive_cylinder_add(
    radius=0.0100, depth=0.009, vertices=48, # 20mm diam, 9mm tall
    location=(mq2_x, mq2_y, mq2_z + 0.0055), rotation=(slope_ang, 0, 0)
)
mq2_mesh_head = bpy.context.active_object
mq2_mesh_head.name = "MQ2_Sensor_MeshHead"
mq2_mesh_head.data.materials.append(mat_mq2_mesh)

# MQ-2 Top Cap Disc
bpy.ops.mesh.primitive_cylinder_add(
    radius=0.0101, depth=0.0010, vertices=48,
    location=(mq2_x, mq2_y, mq2_z + 0.0100), rotation=(slope_ang, 0, 0)
)
mq2_cap = bpy.context.active_object
mq2_cap.name = "MQ2_Top_Cap"
mq2_cap.data.materials.append(mat_mq2_rim)

# 3. Smart Sleep Badge Plate (Upper Left - Balanced Symmetry)
badge_x = -0.038
badge_y = 0.014
badge_z = get_sloped_z(badge_y) + LID_THICK + 0.0004
bpy.ops.mesh.primitive_cube_add(
    size=1.0, location=(badge_x, badge_y, badge_z), rotation=(slope_ang, 0, 0)
)
badge = bpy.context.active_object
badge.name = "Smart_Sleep_Badge"
badge.scale = (0.026, 0.014, 0.0008)
badge.data.materials.append(mat_badge_blue)

# 4. Microphone Acoustic Port (Lower Left)
mic_x = -0.038
mic_y = -0.014
mic_z = get_sloped_z(mic_y) + LID_THICK / 2.0
bpy.ops.mesh.primitive_cylinder_add(
    radius=0.0018, depth=0.020, vertices=24,
    location=(mic_x, mic_y, mic_z), rotation=(slope_ang, 0, 0)
)
mic_cutter = bpy.context.active_object
mic_cutter.name = "Mic_Cutter"

bpy.ops.mesh.primitive_cylinder_add(
    radius=0.0024, depth=0.0008, vertices=24,
    location=(mic_x, mic_y, mic_z + 0.0018), rotation=(slope_ang, 0, 0)
)
mic_bezel = bpy.context.active_object
mic_bezel.name = "Mic_Bezel"
mic_bezel.data.materials.append(mat_pir_bezel)

# 5. Dual Status LEDs (Lower Right)
led1_x = 0.034
led2_x = 0.045
led_y = -0.014
led_z = get_sloped_z(led_y) + LID_THICK / 2.0

bpy.ops.mesh.primitive_cylinder_add(radius=0.0017, depth=0.020, vertices=24, location=(led1_x, led_y, led_z), rotation=(slope_ang, 0, 0))
led1_cutter = bpy.context.active_object

bpy.ops.mesh.primitive_cylinder_add(radius=0.0017, depth=0.020, vertices=24, location=(led2_x, led_y, led_z), rotation=(slope_ang, 0, 0))
led2_cutter = bpy.context.active_object

bpy.ops.mesh.primitive_cylinder_add(radius=0.0016, depth=0.0016, vertices=24, location=(led1_x, led_y, led_z + 0.0015), rotation=(slope_ang, 0, 0))
led1_lens = bpy.context.active_object
led1_lens.name = "LED_Fan_Lens"
led1_lens.data.materials.append(mat_led_red)

bpy.ops.mesh.primitive_cylinder_add(radius=0.0016, depth=0.0016, vertices=24, location=(led2_x, led_y, led_z + 0.0015), rotation=(slope_ang, 0, 0))
led2_lens = bpy.context.active_object
led2_lens.name = "LED_Lamp_Lens"
led2_lens.data.materials.append(mat_led_yellow)

# 6. Top Exhaust Vents (Center Crest)
top_vent_cutters = []
for i in range(3):
    ty = 0.028 + i * 0.0055
    tz = get_sloped_z(ty) + LID_THICK / 2.0
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, ty, tz), rotation=(slope_ang, 0, 0))
    tvc = bpy.context.active_object
    tvc.scale = (0.040, 0.0022, 0.020)
    top_vent_cutters.append(tvc)

# Apply all Cutouts to Lid
lid_cutters = [pir_cutter, mq2_cutter, mic_cutter, led1_cutter, led2_cutter] + top_vent_cutters
for c in lid_cutters:
    mod = obj_lid.modifiers.new(name=f"Cut_{c.name}", type='BOOLEAN')
    mod.operation = 'DIFFERENCE'
    mod.solver = 'EXACT'
    mod.object = c
    bpy.context.view_layer.objects.active = obj_lid
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(c, do_unlink=True)

# -------------------------------------------------------------
# 5. Base Cutouts (Side & Rear)
# -------------------------------------------------------------
base_cutters = []

# Left Side Vents (DHT22 Suhu & Kelembapan)
for i in range(4):
    vz = 0.010 + i * 0.0048
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(-W/2.0, 0.0, vz))
    sl = bpy.context.active_object
    sl.scale = (0.012, 0.034, 0.0022)
    base_cutters.append(sl)

# Right Side Vents (Auxiliary Flow)
for i in range(4):
    vz = 0.010 + i * 0.0048
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(W/2.0, 0.0, vz))
    sr = bpy.context.active_object
    sr.scale = (0.012, 0.034, 0.0022)
    base_cutters.append(sr)

# Rear Cutouts (+Y)
# USB-C Port
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, D/2.0, 0.010))
usb_cut = bpy.context.active_object
usb_cut.scale = (0.013, 0.012, 0.007)
base_cutters.append(usb_cut)

bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, D/2.0 - 0.002, 0.010))
usb_metal = bpy.context.active_object
usb_metal.name = "USB_Port_Internal"
usb_metal.scale = (0.011, 0.003, 0.005)
usb_metal.data.materials.append(mat_metal_dark)

# Relay Output Port
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.034, D/2.0, 0.011))
relay_cut = bpy.context.active_object
relay_cut.scale = (0.018, 0.012, 0.0085)
base_cutters.append(relay_cut)

bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.034, D/2.0 + 0.0004, 0.011))
relay_grommet = bpy.context.active_object
relay_grommet.name = "Relay_Grommet"
relay_grommet.scale = (0.020, 0.0012, 0.010)
relay_grommet.data.materials.append(mat_rubber_feet)

# Rear Exhaust
for i in range(3):
    vz = 0.016 + i * 0.0055
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(-0.034, D/2.0, vz))
    rv = bpy.context.active_object
    rv.scale = (0.024, 0.012, 0.0022)
    base_cutters.append(rv)

for c in base_cutters:
    mod = obj_base.modifiers.new(name=f"Cut_{c.name}", type='BOOLEAN')
    mod.operation = 'DIFFERENCE'
    mod.solver = 'EXACT'
    mod.object = c
    bpy.context.view_layer.objects.active = obj_base
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(c, do_unlink=True)

# -------------------------------------------------------------
# 6. Internal Standoffs & Feet
# -------------------------------------------------------------
standoff_coords = [(0.042, 0.026), (-0.042, 0.026), (0.042, -0.026), (-0.042, -0.026)]
standoffs = []
for idx, (sx, sy) in enumerate(standoff_coords):
    bpy.ops.mesh.primitive_cylinder_add(radius=0.0035, depth=0.006, vertices=20, location=(sx, sy, WALL + 0.003))
    st = bpy.context.active_object
    st.name = f"PCB_Standoff_{idx+1}"
    st.data.materials.append(mat_body_white)
    
    bpy.ops.mesh.primitive_cylinder_add(radius=0.0016, depth=0.001, vertices=16, location=(sx, sy, WALL + 0.006))
    ins = bpy.context.active_object
    ins.name = f"Brass_Insert_{idx+1}"
    ins.data.materials.append(mat_metal_brass)
    standoffs.extend([st, ins])

foot_coords = [
    (W/2.0 - 0.012,  D/2.0 - 0.012), (-W/2.0 + 0.012,  D/2.0 - 0.012),
    (W/2.0 - 0.012, -D/2.0 + 0.012), (-W/2.0 + 0.012, -D/2.0 + 0.012)
]
for idx, (fx, fy) in enumerate(foot_coords):
    bpy.ops.mesh.primitive_cylinder_add(radius=0.0055, depth=0.0018, vertices=20, location=(fx, fy, -0.0009))
    foot = bpy.context.active_object
    foot.name = f"Rubber_Foot_{idx+1}"
    foot.data.materials.append(mat_rubber_feet)

# -------------------------------------------------------------
# 7. Configure 3D Viewport Shading for Safe Solid Mode
# -------------------------------------------------------------
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type == 'VIEW_3D':
            for space in area.spaces:
                if space.type == 'VIEW_3D':
                    sh = space.shading
                    sh.type = 'SOLID'
                    sh.color_type = 'MATERIAL'
                    sh.show_shadows = True
                    sh.show_cavity = True
                    sh.cavity_type = 'BOTH'
                    space.clip_start = 0.005
                    space.clip_end = 50.0
                    rv3d = space.region_3d
                    if rv3d:
                        rv3d.view_distance = 0.28
                        rv3d.view_location = (0.0, 0.0, 0.02)
                        rv3d.view_rotation = (0.7804, 0.4835, -0.2087, -0.3369)

# -------------------------------------------------------------
# 8. Export 3D Models (.STL & .OBJ)
# -------------------------------------------------------------
blend_path = os.path.join(OUTPUT_DIR, "smart_sleep_enclosure.blend")
bpy.ops.wm.save_as_mainfile(filepath=blend_path)
print(f"Master .blend saved: {blend_path}")

for obj in bpy.data.objects:
    obj.select_set(False)

# Base STL
obj_base.select_set(True)
bpy.context.view_layer.objects.active = obj_base
base_stl = os.path.join(OUTPUT_DIR, "enclosure_base.stl")
bpy.ops.wm.stl_export(filepath=base_stl, export_selected_objects=True)
print(f"Base STL: {base_stl}")
obj_base.select_set(False)

# Lid STL (including MQ-2 cut-out)
obj_lid.select_set(True)
bpy.context.view_layer.objects.active = obj_lid
lid_stl = os.path.join(OUTPUT_DIR, "enclosure_lid.stl")
bpy.ops.wm.stl_export(filepath=lid_stl, export_selected_objects=True)
print(f"Lid STL: {lid_stl}")
obj_lid.select_set(False)

# Full Assembly OBJ
all_parts = [
    obj_base, obj_lid, pir_bezel, pir_dome,
    mq2_bezel, mq2_mesh_head, mq2_cap,
    mic_bezel, led1_lens, led2_lens, badge, usb_metal, relay_grommet
] + standoffs
for o in all_parts:
    o.select_set(True)
bpy.context.view_layer.objects.active = obj_base
assembly_obj = os.path.join(OUTPUT_DIR, "enclosure_assembly.obj")
bpy.ops.wm.obj_export(filepath=assembly_obj, export_selected_objects=True)
print(f"Assembly OBJ: {assembly_obj}")

# -------------------------------------------------------------
# 9. Render Studio Shots (Temporary Studio Setup)
# -------------------------------------------------------------
# Create temporary Studio Lighting & Backdrop for high-res render
bm_floor = bmesh.new()
vf1 = bm_floor.verts.new((-1.2, -1.0, -0.002))
vf2 = bm_floor.verts.new(( 1.2, -1.0, -0.002))
vf3 = bm_floor.verts.new(( 1.2,  0.4, -0.002))
vf4 = bm_floor.verts.new((-1.2,  0.4, -0.002))
vf5 = bm_floor.verts.new(( 1.2,  1.1,  0.8))
vf6 = bm_floor.verts.new((-1.2,  1.1,  0.8))
bm_floor.faces.new([vf1, vf2, vf3, vf4])
bm_floor.faces.new([vf4, vf3, vf5, vf6])
bmesh.ops.recalc_face_normals(bm_floor, faces=bm_floor.faces[:])

mesh_floor = bpy.data.meshes.new("Studio_Floor_Mesh")
bm_floor.to_mesh(mesh_floor)
bm_floor.free()

floor = bpy.data.objects.new("Studio_Backdrop", mesh_floor)
bpy.context.collection.objects.link(floor)
mat_floor = create_pbr_material("Mat_Floor", diffuse_color=(0.76, 0.79, 0.83, 1.0), roughness=0.45)
floor.data.materials.append(mat_floor)

key_data = bpy.data.lights.new(name="Key_Light", type='AREA')
key_data.energy = 14.0
key_data.size = 0.45
key_data.color = (1.0, 0.98, 0.95)
key_light = bpy.data.objects.new("Key_Light", key_data)
key_light.location = (0.24, -0.28, 0.32)
key_light.rotation_euler = (math.radians(50), math.radians(10), math.radians(35))
bpy.context.collection.objects.link(key_light)

fill_data = bpy.data.lights.new(name="Fill_Light", type='AREA')
fill_data.energy = 7.0
fill_data.size = 0.55
fill_data.color = (0.92, 0.96, 1.0)
fill_light = bpy.data.objects.new("Fill_Light", fill_data)
fill_light.location = (-0.28, -0.22, 0.25)
fill_light.rotation_euler = (math.radians(45), math.radians(-10), math.radians(-50))
bpy.context.collection.objects.link(fill_light)

rim_data = bpy.data.lights.new(name="Rim_Light", type='AREA')
rim_data.energy = 10.0
rim_data.size = 0.35
rim_light = bpy.data.objects.new("Rim_Light", rim_data)
rim_light.location = (0.0, 0.32, 0.35)
rim_light.rotation_euler = (math.radians(-50), 0, math.radians(180))
bpy.context.collection.objects.link(rim_light)

scene.render.engine = 'CYCLES'
scene.cycles.samples = 24
scene.cycles.use_denoising = True
scene.render.resolution_x = 1600
scene.render.resolution_y = 900
scene.render.image_settings.file_format = 'PNG'

def create_camera(name, location, rotation_euler, fov_deg=38.0):
    cam_data = bpy.data.cameras.new(name=name)
    cam_data.angle = math.radians(fov_deg)
    cam_data.clip_start = 0.01
    cam_data.clip_end = 20.0
    cam_obj = bpy.data.objects.new(name, cam_data)
    cam_obj.location = location
    cam_obj.rotation_euler = rotation_euler
    bpy.context.collection.objects.link(cam_obj)
    return cam_obj

cam_hero = create_camera("Cam_Hero", location=(0.22, -0.26, 0.18), rotation_euler=(math.radians(58), 0, math.radians(40)), fov_deg=38.0)
cam_front = create_camera("Cam_Front", location=(0.0, -0.28, 0.12), rotation_euler=(math.radians(68), 0, 0), fov_deg=36.0)

render_jobs = [
    (cam_hero,  "render_01_hero_isometric.png"),
    (cam_front, "render_02_front_sensors.png"),
]

for cam, fname in render_jobs:
    scene.camera = cam
    scene.render.filepath = os.path.join(RENDERS_DIR, fname)
    print(f"Rendering {fname}...")
    bpy.ops.render.render(write_still=True)
    print(f"Done: {fname}")

# Exploded View Render
lid_group = [obj_lid, pir_bezel, pir_dome, mq2_bezel, mq2_mesh_head, mq2_cap, mic_bezel, led1_lens, led2_lens, badge]
for item in lid_group:
    item.location.z += 0.040

cam_exploded = create_camera("Cam_Exploded", location=(0.25, -0.30, 0.24), rotation_euler=(math.radians(56), 0, math.radians(40)), fov_deg=40.0)
scene.camera = cam_exploded
scene.render.filepath = os.path.join(RENDERS_DIR, "render_04_exploded_view.png")
print("Rendering Exploded View...")
bpy.ops.render.render(write_still=True)
print("Done: render_04_exploded_view.png")

# Now REMOVE all temporary lights, cameras, and backdrop so the saved .blend file remains 100% clean and crash-proof!
for item in lid_group:
    item.location.z -= 0.040  # Restore assembly position

temp_studio = [floor, key_light, fill_light, rim_light, cam_hero, cam_front, cam_exploded]
for t in temp_studio:
    bpy.data.objects.remove(t, do_unlink=True)

# Save the pristine .blend file (clean of any studio items, safe for user's GPU)
bpy.ops.wm.save_as_mainfile(filepath=blend_path)
print(f"Final clean .blend file saved: {blend_path}")

print("=== Completed successfully with MQ-2 Sensor added! ===")
