import bpy
import bmesh
import math
import os
from mathutils import Vector, Euler

print("=== Starting Smart Sleep Japandi Bedroom Simulation Generator ===")

OUTPUT_DIR = r"C:\Semester 3\CS\SmartSleepDetectorWokwi\Box"
RENDERS_DIR = os.path.join(OUTPUT_DIR, "renders")
os.makedirs(RENDERS_DIR, exist_ok=True)
BLEND_PATH = os.path.join(OUTPUT_DIR, "smart_sleep_bedroom_simulation.blend")

# 1. Clean Scene
bpy.ops.wm.read_factory_settings(use_empty=True)

scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'
scene.unit_settings.scale_length = 1.0
scene.unit_settings.length_unit = 'MILLIMETERS'

# 2. Material Helper
def create_pbr_material(name, diffuse_color=(0.9, 0.9, 0.9, 1.0), roughness=0.35, metallic=0.0, emission_color=(0,0,0,1), emission_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.diffuse_color = diffuse_color
    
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

# Zen Japandi Palette (Option 3)
mat_wall        = create_pbr_material("Mat_Wall_Cream",       diffuse_color=(0.93, 0.90, 0.85, 1.0), roughness=0.65) # Warm Cream
mat_floor       = create_pbr_material("Mat_Floor_Birch",      diffuse_color=(0.82, 0.70, 0.55, 1.0), roughness=0.45) # Natural Birch Parquet
mat_wood_light  = create_pbr_material("Mat_Wood_LightOak",   diffuse_color=(0.74, 0.56, 0.39, 1.0), roughness=0.40) # Furniture Wood
mat_wood_dark   = create_pbr_material("Mat_Wood_Accent",     diffuse_color=(0.58, 0.42, 0.28, 1.0), roughness=0.45) # Frames / Accents
mat_linen_white = create_pbr_material("Mat_Linen_White",      diffuse_color=(0.96, 0.96, 0.97, 1.0), roughness=0.75) # Mattress & Pillow
mat_duvet_green = create_pbr_material("Mat_Duvet_Matcha",     diffuse_color=(0.36, 0.52, 0.28, 1.0), roughness=0.70) # Zen Matcha Green Duvet
mat_lamp_shade  = create_pbr_material("Mat_Lamp_Shade",       diffuse_color=(0.98, 0.95, 0.88, 1.0), roughness=0.25, emission_color=(1.0, 0.90, 0.65, 1.0), emission_strength=4.5)
mat_lamp_base   = create_pbr_material("Mat_Lamp_Base",        diffuse_color=(0.14, 0.14, 0.16, 1.0), roughness=0.25, metallic=0.7)
mat_device_body = create_pbr_material("Mat_Device_Body",      diffuse_color=(0.95, 0.95, 0.96, 1.0), roughness=0.28)
mat_device_face = create_pbr_material("Mat_Device_Face",      diffuse_color=(0.14, 0.16, 0.20, 1.0), roughness=0.32)
mat_pir_dome    = create_pbr_material("Mat_PIR_Dome",         diffuse_color=(0.88, 0.92, 0.98, 0.8), roughness=0.35)
mat_mq2_mesh    = create_pbr_material("Mat_MQ2_Mesh",         diffuse_color=(0.82, 0.84, 0.88, 1.0), roughness=0.20, metallic=0.92)
mat_led_red     = create_pbr_material("Mat_LED_Red",          diffuse_color=(1.00, 0.08, 0.12, 1.0), roughness=0.1, emission_color=(1.0, 0.08, 0.12, 1.0), emission_strength=12.0)
mat_led_yellow  = create_pbr_material("Mat_LED_Yellow",       diffuse_color=(1.00, 0.78, 0.05, 1.0), roughness=0.1, emission_color=(1.0, 0.78, 0.05, 1.0), emission_strength=12.0)
mat_book_blue   = create_pbr_material("Mat_Book_Blue",        diffuse_color=(0.38, 0.58, 0.72, 1.0), roughness=0.5)
mat_book_yellow = create_pbr_material("Mat_Book_Yellow",      diffuse_color=(0.88, 0.68, 0.26, 1.0), roughness=0.5)
mat_book_green  = create_pbr_material("Mat_Book_Green",       diffuse_color=(0.42, 0.62, 0.36, 1.0), roughness=0.5)
mat_art_canvas  = create_pbr_material("Mat_Art_Canvas",       diffuse_color=(0.95, 0.94, 0.92, 1.0), roughness=0.8)
mat_metal_brass = create_pbr_material("Mat_Metal_Brass",      diffuse_color=(0.85, 0.68, 0.22, 1.0), roughness=0.25, metallic=0.95)
mat_metal_dark  = create_pbr_material("Mat_Metal_Dark",       diffuse_color=(0.18, 0.18, 0.22, 1.0), roughness=0.30, metallic=0.85)

# -------------------------------------------------------------
# 3. Room Diorama Shell (L-Shaped Corner Walls & Planks Floor)
# -------------------------------------------------------------
ROOM_SIZE = 2.40  # 2.4m x 2.4m floor
WALL_H = 1.90     # 1.9m wall height
WALL_THICK = 0.08 # 80mm walls

# A. Base Foundation Platform
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, -0.04))
plat = bpy.context.active_object
plat.name = "Room_Base_Platform"
plat.scale = (ROOM_SIZE + 0.12, ROOM_SIZE + 0.12, 0.08)
plat.data.materials.append(mat_wood_dark)

# B. Floor Planks (Wood slats)
N_PLANKS = 10
plank_w = ROOM_SIZE / N_PLANKS
for i in range(N_PLANKS):
    px = -ROOM_SIZE/2.0 + (i + 0.5) * plank_w
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(px, 0.0, 0.008))
    pl = bpy.context.active_object
    pl.name = f"Floor_Plank_{i+1}"
    pl.scale = (plank_w - 0.003, ROOM_SIZE, 0.016)
    pl.data.materials.append(mat_floor)

# C. Back-Left Wall (Along X = -ROOM_SIZE/2)
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(-ROOM_SIZE/2.0 - WALL_THICK/2.0, 0.0, WALL_H/2.0))
wall_left = bpy.context.active_object
wall_left.name = "Wall_BackLeft"
wall_left.scale = (WALL_THICK, ROOM_SIZE + 2*WALL_THICK, WALL_H)
wall_left.data.materials.append(mat_wall)

# D. Back-Right Wall (Along Y = +ROOM_SIZE/2)
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, ROOM_SIZE/2.0 + WALL_THICK/2.0, WALL_H/2.0))
wall_right = bpy.context.active_object
wall_right.name = "Wall_BackRight"
wall_right.scale = (ROOM_SIZE, WALL_THICK, WALL_H)
wall_right.data.materials.append(mat_wall)

# Baseboard Skirting
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(-ROOM_SIZE/2.0 + 0.006, 0.0, 0.04))
skirt_l = bpy.context.active_object
skirt_l.scale = (0.012, ROOM_SIZE, 0.08)
skirt_l.data.materials.append(mat_wood_light)

bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, ROOM_SIZE/2.0 - 0.006, 0.04))
skirt_r = bpy.context.active_object
skirt_r.scale = (ROOM_SIZE, 0.012, 0.08)
skirt_r.data.materials.append(mat_wood_light)

# -------------------------------------------------------------
# 4. Furniture 1: Japanese Minimalist Bed
# -------------------------------------------------------------
# Positioned with headboard against Back-Right wall (Y=+ROOM_SIZE/2), extending towards -Y
BED_W = 0.90   # 90cm wide
BED_L = 1.45   # 145cm long
BED_H = 0.26   # 26cm base height
bed_cx = 0.35  # Offset to the right
bed_cy = ROOM_SIZE/2.0 - BED_L/2.0 - 0.04 # Snug near back wall

# Bed Frame
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(bed_cx, bed_cy, BED_H/2.0))
bed_frame = bpy.context.active_object
bed_frame.name = "Bed_Frame"
bed_frame.scale = (BED_W, BED_L, BED_H)
bed_frame.data.materials.append(mat_wood_light)

# 4 Corner Bed Legs
for lx in [-BED_W/2.0 + 0.03, BED_W/2.0 - 0.03]:
    for ly in [-BED_L/2.0 + 0.03, BED_L/2.0 - 0.03]:
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(bed_cx + lx, bed_cy + ly, (BED_H + 0.10)/2.0))
        post = bpy.context.active_object
        post.scale = (0.05, 0.05, BED_H + 0.10)
        post.data.materials.append(mat_wood_light)

# Headboard
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(bed_cx, bed_cy + BED_L/2.0 - 0.02, BED_H + 0.16))
headboard = bpy.context.active_object
headboard.name = "Bed_Headboard"
headboard.scale = (BED_W + 0.04, 0.04, 0.32)
headboard.data.materials.append(mat_wood_light)

# Mattress (White Linen)
MAT_H = 0.14
mat_z = BED_H + MAT_H/2.0
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(bed_cx, bed_cy - 0.02, mat_z))
mattress = bpy.context.active_object
mattress.name = "Bed_Mattress"
mattress.scale = (BED_W - 0.04, BED_L - 0.08, MAT_H)
mattress.data.materials.append(mat_linen_white)

# Pillow
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(bed_cx, bed_cy + BED_L/2.0 - 0.22, BED_H + MAT_H + 0.035))
pillow = bpy.context.active_object
pillow.name = "Bed_Pillow"
pillow.scale = (0.50, 0.28, 0.07)
pillow.data.materials.append(mat_linen_white)

# Matcha Green Duvet / Folded Blanket
duvet_l = BED_L * 0.62
duvet_cy = bed_cy - (BED_L/2.0) + (duvet_l/2.0) - 0.02
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(bed_cx, duvet_cy, BED_H + MAT_H + 0.025))
duvet = bpy.context.active_object
duvet.name = "Bed_Duvet_Matcha"
duvet.scale = (BED_W - 0.02, duvet_l, 0.05)
duvet.data.materials.append(mat_duvet_green)

# -------------------------------------------------------------
# 5. Furniture 2: Curved Sideboard / Nightstand Cabinet
# -------------------------------------------------------------
# Positioned along the left wall (X = -ROOM_SIZE/2)
CAB_W = 0.50   # Depth from left wall
CAB_L = 0.82   # Length along left wall
CAB_H = 0.44   # 44cm tall
cab_cx = -ROOM_SIZE/2.0 + CAB_W/2.0 + 0.06
cab_cy = 0.20

# Curved Sideboard Body (Rounded edges)
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(cab_cx, cab_cy, CAB_H/2.0))
cab = bpy.context.active_object
cab.name = "Sideboard_Cabinet"
cab.scale = (CAB_W, CAB_L, CAB_H)
cab.data.materials.append(mat_wood_light)

# Sliding Cabinet Front Doors
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(cab_cx + CAB_W/2.0 + 0.005, cab_cy - CAB_L/4.0, CAB_H/2.0 - 0.02))
door_l = bpy.context.active_object
door_l.scale = (0.012, CAB_L/2.0 - 0.03, CAB_H - 0.08)
door_l.data.materials.append(mat_wall) # Cream door panel

bpy.ops.mesh.primitive_cube_add(size=1.0, location=(cab_cx + CAB_W/2.0 + 0.005, cab_cy + CAB_L/4.0, CAB_H/2.0 - 0.02))
door_r = bpy.context.active_object
door_r.scale = (0.012, CAB_L/2.0 - 0.03, CAB_H - 0.08)
door_r.data.materials.append(mat_wall)

# Door finger-pull hole
for dy in [-CAB_L/4.0 + 0.10, CAB_L/4.0 - 0.10]:
    bpy.ops.mesh.primitive_cylinder_add(radius=0.016, depth=0.016, location=(cab_cx + CAB_W/2.0 + 0.01, cab_cy + dy, CAB_H/2.0 - 0.02), rotation=(0, math.radians(90), 0))
    pull = bpy.context.active_object
    pull.data.materials.append(mat_wood_dark)

# -------------------------------------------------------------
# 6. Actuator 1: Bedside Table Lamp (Relay 2 - Lampu Kamar)
# -------------------------------------------------------------
lamp_x = cab_cx + 0.04
lamp_y = cab_cy + 0.16
lamp_z = CAB_H

# Base
bpy.ops.mesh.primitive_cylinder_add(radius=0.055, depth=0.014, vertices=24, location=(lamp_x, lamp_y, lamp_z + 0.007))
lamp_b = bpy.context.active_object
lamp_b.data.materials.append(mat_lamp_base)

# Stem
bpy.ops.mesh.primitive_cylinder_add(radius=0.009, depth=0.18, vertices=16, location=(lamp_x, lamp_y, lamp_z + 0.10))
lamp_s = bpy.context.active_object
lamp_s.data.materials.append(mat_lamp_base)

# Lampshade (Cone / Umbrella diffuser)
bpy.ops.mesh.primitive_cone_add(radius1=0.11, radius2=0.04, depth=0.09, vertices=28, location=(lamp_x, lamp_y, lamp_z + 0.22))
lamp_shade = bpy.context.active_object
lamp_shade.name = "Lamp_Relay2_Shade"
lamp_shade.data.materials.append(mat_lamp_shade)

# -------------------------------------------------------------
# 7. Actuator 2: Modern Room Cooling Fan (Relay 1 - Kipas)
# -------------------------------------------------------------
# Placed on the floor near foot of the bed
fan_x = bed_cx + BED_W/2.0 + 0.16
fan_y = bed_cy - BED_L/2.0 + 0.15
fan_z = 0.0

# Fan Round Base
bpy.ops.mesh.primitive_cylinder_add(radius=0.10, depth=0.025, vertices=24, location=(fan_x, fan_y, 0.012))
fan_base = bpy.context.active_object
fan_base.data.materials.append(mat_device_body)

# Fan Upright Column
bpy.ops.mesh.primitive_cylinder_add(radius=0.018, depth=0.48, vertices=16, location=(fan_x, fan_y, 0.26))
fan_pole = bpy.context.active_object
fan_pole.data.materials.append(mat_wood_light)

# Fan Motor & Cage Housing
bpy.ops.mesh.primitive_cylinder_add(radius=0.12, depth=0.06, vertices=28, location=(fan_x, fan_y, 0.52), rotation=(math.radians(90), 0, math.radians(-35)))
fan_head = bpy.context.active_object
fan_head.name = "Fan_Relay1_Housing"
fan_head.data.materials.append(mat_device_body)

# Fan Front Aerodynamic Grille
bpy.ops.mesh.primitive_cylinder_add(radius=0.115, depth=0.008, vertices=28, location=(fan_x - 0.02, fan_y - 0.02, 0.52), rotation=(math.radians(90), 0, math.radians(-35)))
fan_grill = bpy.context.active_object
fan_grill.data.materials.append(mat_device_face)

# -------------------------------------------------------------
# 8. HERO OBJECT: CCTV-Style Wall-Mounted Smart Sleep Detector
# -------------------------------------------------------------
# Mounted on an L-shaped steel bracket on the back wall, elevated beside the bookshelf,
# aiming diagonally downward across the entire bed with zero blind spots!

brk_x = 0.46
brk_y = ROOM_SIZE/2.0 - 0.004 # Attached to Back-Right wall (Y = 1.196)
brk_z = 1.42

mat_bracket = create_pbr_material("Mat_Bracket_Steel", diffuse_color=(0.14, 0.14, 0.16, 1.0), roughness=0.35, metallic=0.88)

# A. L-Bracket Vertical Wall Baseplate
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(brk_x, brk_y - 0.004, brk_z))
brk_wall_plate = bpy.context.active_object
brk_wall_plate.name = "L_Bracket_WallPlate"
brk_wall_plate.scale = (0.055, 0.008, 0.11)
brk_wall_plate.data.materials.append(mat_bracket)

# Wall Mounting Screws
for sz in [-0.038, 0.038]:
    bpy.ops.mesh.primitive_cylinder_add(radius=0.004, depth=0.006, vertices=16, location=(brk_x, brk_y - 0.008, brk_z + sz), rotation=(math.radians(90), 0, 0))
    sc = bpy.context.active_object
    sc.data.materials.append(mat_metal_brass)

# B. L-Bracket Horizontal Extension Arm (extends forward into room)
arm_len = 0.18
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(brk_x, brk_y - arm_len/2.0, brk_z - 0.045))
brk_arm = bpy.context.active_object
brk_arm.name = "L_Bracket_Arm"
brk_arm.scale = (0.036, arm_len, 0.008)
brk_arm.data.materials.append(mat_bracket)

# Diagonal Support Gusset (Stiffener)
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(brk_x, brk_y - 0.042, brk_z - 0.022), rotation=(math.radians(45), 0, 0))
brk_strut = bpy.context.active_object
brk_strut.scale = (0.024, 0.065, 0.006)
brk_strut.data.materials.append(mat_bracket)

# C. Swivel Ball-Joint Head at Arm Tip
tip_x = brk_x
tip_y = brk_y - arm_len + 0.015
tip_z = brk_z - 0.045

bpy.ops.mesh.primitive_uv_sphere_add(radius=0.012, location=(tip_x, tip_y, tip_z - 0.012))
swivel = bpy.context.active_object
swivel.name = "Bracket_Swivel_Ball"
swivel.data.materials.append(mat_metal_dark)

# D. Device Placement (Tilted downward ~45° and angled diagonally across bed)
dev_x = tip_x
dev_y = tip_y - 0.01
dev_z = tip_z - 0.04

DW = 0.13
DD = 0.095
DH = 0.042

# Vector pointing directly from device to mattress center
target_bed = Vector((bed_cx, bed_cy - 0.05, BED_H + MAT_H + 0.02))
dev_pos = Vector((dev_x, dev_y, dev_z))
aim_dir = (target_bed - dev_pos).normalized() # Aiming downward & forward onto bed!

# Calculate exact orientation quaternion
q_rot = Vector((0, -1, 0)).rotation_difference(aim_dir)

# Base Enclosure
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(dev_x, dev_y, dev_z))
dev_base = bpy.context.active_object
dev_base.name = "Hero_SmartSleep_Base"
dev_base.scale = (DW, DD, DH)
dev_base.rotation_mode = 'QUATERNION'
dev_base.rotation_quaternion = q_rot
dev_base.data.materials.append(mat_device_body)

# Top Lid / Faceplate (Dark Slate)
lid_offset = q_rot @ Vector((0, 0, DH/2.0 + 0.003))
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(dev_x + lid_offset.x, dev_y + lid_offset.y, dev_z + lid_offset.z))
dev_lid = bpy.context.active_object
dev_lid.name = "Hero_SmartSleep_Lid"
dev_lid.scale = (DW, DD, 0.006)
dev_lid.rotation_mode = 'QUATERNION'
dev_lid.rotation_quaternion = q_rot
dev_lid.data.materials.append(mat_device_face)

# PIR Motion Sensor Dome
pir_offset = q_rot @ Vector((0, 0, DH/2.0 + 0.012))
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.015, location=(dev_x + pir_offset.x, dev_y + pir_offset.y, dev_z + pir_offset.z))
dev_pir = bpy.context.active_object
dev_pir.name = "Hero_PIR_Dome"
dev_pir.scale = (1.0, 1.0, 0.75)
dev_pir.rotation_mode = 'QUATERNION'
dev_pir.rotation_quaternion = q_rot
dev_pir.data.materials.append(mat_pir_dome)

# MQ-2 Smoke Sensor Cylinder
mq2_offset = q_rot @ Vector((0.038, 0.020, DH/2.0 + 0.010))
bpy.ops.mesh.primitive_cylinder_add(radius=0.013, depth=0.015, vertices=24, location=(dev_x + mq2_offset.x, dev_y + mq2_offset.y, dev_z + mq2_offset.z))
dev_mq2 = bpy.context.active_object
dev_mq2.name = "Hero_MQ2_SmokeSensor"
dev_mq2.rotation_mode = 'QUATERNION'
dev_mq2.rotation_quaternion = q_rot
dev_mq2.data.materials.append(mat_mq2_mesh)

# Dual Status LEDs (Glowing Red & Yellow)
led1_offset = q_rot @ Vector((0.032, -0.022, DH/2.0 + 0.006))
bpy.ops.mesh.primitive_cylinder_add(radius=0.003, depth=0.005, vertices=16, location=(dev_x + led1_offset.x, dev_y + led1_offset.y, dev_z + led1_offset.z))
led_fan = bpy.context.active_object
led_fan.name = "Hero_LED_Fan"
led_fan.data.materials.append(mat_led_red)

led2_offset = q_rot @ Vector((0.044, -0.018, DH/2.0 + 0.006))
bpy.ops.mesh.primitive_cylinder_add(radius=0.003, depth=0.005, vertices=16, location=(dev_x + led2_offset.x, dev_y + led2_offset.y, dev_z + led2_offset.z))
led_lamp = bpy.context.active_object
led_lamp.name = "Hero_LED_Lamp"
led_lamp.data.materials.append(mat_led_yellow)

# E. CCTV-Style Top-Down PIR Detection Coverage Cone (Full Mattress Coverage)
mat_beam = create_pbr_material("Mat_Detection_Beam", diffuse_color=(0.18, 0.72, 1.0, 0.18), roughness=0.1, emission_color=(0.18, 0.72, 1.0, 1.0), emission_strength=0.7)

cone_dist = (target_bed - (dev_pos + pir_offset)).length
cone_mid = (dev_pos + pir_offset) + aim_dir * (cone_dist / 2.0)
q_cone = Vector((0, 0, 1)).rotation_difference(aim_dir)

bpy.ops.mesh.primitive_cone_add(
    radius1=0.020, radius2=0.52, depth=cone_dist, vertices=32,
    location=cone_mid
)
cone = bpy.context.active_object
cone.name = "PIR_CCTV_Detection_Coverage_Cone"
cone.rotation_mode = 'QUATERNION'
cone.rotation_quaternion = q_cone
cone.data.materials.append(mat_beam)

# -------------------------------------------------------------
# 9. Wall Decor: 4 Frames (Left Wall) & Shelf with Books (Right Wall)
# -------------------------------------------------------------
# A. 4 Picture Frames on Back-Left Wall (X = -ROOM_SIZE/2)
fw_x = -ROOM_SIZE/2.0 + 0.012

# 1. Large Vertical Frame
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(fw_x, cab_cy - 0.16, 1.25))
fr1 = bpy.context.active_object
fr1.scale = (0.018, 0.32, 0.44)
fr1.data.materials.append(mat_wood_dark)

bpy.ops.mesh.primitive_cube_add(size=1.0, location=(fw_x + 0.006, cab_cy - 0.16, 1.25))
art1 = bpy.context.active_object
art1.scale = (0.008, 0.28, 0.40)
art1.data.materials.append(mat_art_canvas)

# 2. Top Small Square Frame
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(fw_x, cab_cy + 0.16, 1.35))
fr2 = bpy.context.active_object
fr2.scale = (0.018, 0.18, 0.18)
fr2.data.materials.append(mat_wood_dark)

# 3. Top-Right Small Square Frame
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(fw_x, cab_cy + 0.36, 1.35))
fr3 = bpy.context.active_object
fr3.scale = (0.018, 0.16, 0.18)
fr3.data.materials.append(mat_wood_dark)

# 4. Bottom Horizontal Frame
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(fw_x, cab_cy + 0.26, 1.12))
fr4 = bpy.context.active_object
fr4.scale = (0.018, 0.36, 0.16)
fr4.data.materials.append(mat_wood_dark)

# B. Floating Wall Shelf on Back-Right Wall (Y = +ROOM_SIZE/2)
sh_y = ROOM_SIZE/2.0 - 0.014
sh_x = bed_cx + 0.38
sh_z = 1.20

bpy.ops.mesh.primitive_cube_add(size=1.0, location=(sh_x, sh_y - 0.08, sh_z))
shelf = bpy.context.active_object
shelf.name = "Floating_Wall_Shelf"
shelf.scale = (0.42, 0.16, 0.024)
shelf.data.materials.append(mat_wood_light)

# Books on Shelf (Standing & Stacked)
book_mats = [mat_book_green, mat_book_yellow, mat_book_blue]
for idx, bm in enumerate(book_mats):
    bx = sh_x - 0.14 + idx * 0.038
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(bx, sh_y - 0.08, sh_z + 0.08))
    bk = bpy.context.active_object
    bk.scale = (0.028, 0.12, 0.14)
    bk.data.materials.append(bm)

# Stacked horizontal books
for h in range(2):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(sh_x + 0.09, sh_y - 0.08, sh_z + 0.02 + h * 0.032))
    hbk = bpy.context.active_object
    hbk.scale = (0.12, 0.11, 0.026)
    hbk.data.materials.append(mat_book_blue if h == 0 else mat_duvet_green)

# -------------------------------------------------------------
# 10. Configure 3D Viewport Shading for Safe Solid Mode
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
                    space.clip_start = 0.05
                    space.clip_end = 100.0
                    rv3d = space.region_3d
                    if rv3d:
                        rv3d.view_distance = 4.2
                        rv3d.view_location = (0.0, 0.0, 0.6)
                        # Classic Isometric View
                        rv3d.view_rotation = (0.7804, 0.4835, -0.2087, -0.3369)

# -------------------------------------------------------------
# 11. Render Studio Setup & High-Res Cycles Capture
# -------------------------------------------------------------
# Isometric Orthographic Camera
cam_data = bpy.data.cameras.new(name="Camera_Isometric")
cam_data.type = 'ORTHO'
cam_data.ortho_scale = 4.4 # Captures the whole 2.4m room, floor platform and ceiling with elegant breathing room
cam_data.clip_start = 0.1
cam_data.clip_end = 50.0

cam_obj = bpy.data.objects.new("Camera_Isometric", cam_data)
# True isometric position: X = +dist, Y = -dist, Z = dist + Z_target
dist = 5.0
z_target = 0.65 # Center of the room diorama
cam_obj.location = (dist, -dist, dist + z_target)
cam_obj.rotation_euler = (math.radians(54.736), 0, math.radians(45))
bpy.context.collection.objects.link(cam_obj)
scene.camera = cam_obj

# World Background: Cozy warm dark brown vignette (matching the reference photo mood!)
if scene.world and scene.world.node_tree:
    nodes = scene.world.node_tree.nodes
    bg_node = nodes.get("Background")
    if bg_node:
        bg_node.inputs["Color"].default_value = (0.14, 0.10, 0.08, 1.0) # Warm dark cozy background
        bg_node.inputs["Strength"].default_value = 0.6

# Cozy Lighting Setup for Rendering
# Key Ambient Sunlight from Open Front
sun_data = bpy.data.lights.new(name="Sun_Ambient", type='SUN')
sun_data.energy = 3.2
sun_data.color = (1.0, 0.95, 0.88) # Warm sunlight
sun = bpy.data.objects.new("Sun_Ambient", sun_data)
sun.rotation_euler = (math.radians(50), math.radians(15), math.radians(-30))
bpy.context.collection.objects.link(sun)

# Soft Fill Light from Front
fill_data = bpy.data.lights.new(name="Fill_Soft", type='AREA')
fill_data.energy = 45.0
fill_data.size = 2.5
fill_data.color = (0.94, 0.96, 1.0)
fill = bpy.data.objects.new("Fill_Soft", fill_data)
fill.location = (3.0, -3.0, 3.2)
fill.rotation_euler = (math.radians(55), 0, math.radians(45))
bpy.context.collection.objects.link(fill)

# Bedside Lamp Point Light (Warm Cozy Glow inside the room)
point_data = bpy.data.lights.new(name="Lamp_Warm_Glow", type='POINT')
point_data.energy = 28.0
point_data.color = (1.0, 0.82, 0.50) # Sunset amber
point_lamp = bpy.data.objects.new("Lamp_Warm_Glow", point_data)
point_lamp.location = (lamp_x, lamp_y, lamp_z + 0.22)
bpy.context.collection.objects.link(point_lamp)

# Cycles Render Configuration
scene.render.engine = 'CYCLES'
scene.cycles.samples = 28
scene.cycles.use_denoising = True
scene.render.resolution_x = 1600
scene.render.resolution_y = 1200
scene.render.image_settings.file_format = 'PNG'

# Camera 2: Close-Up Sensor View (Focused on the L-Bracket Wall Mount & CCTV Angle)
cam_close_data = bpy.data.cameras.new(name="Camera_Closeup")
cam_close_data.type = 'PERSP'
cam_close_data.angle = math.radians(45)
cam_close_data.clip_start = 0.05
cam_close_data.clip_end = 20.0
cam_close = bpy.data.objects.new("Camera_Closeup", cam_close_data)
cam_close.location = (0.05, 0.42, 1.20)
bpy.context.collection.objects.link(cam_close)

# Track camera directly to the device on the wall bracket
track = cam_close.constraints.new(type='TRACK_TO')
track.target = dev_base
track.track_axis = 'TRACK_NEGATIVE_Z'
track.up_axis = 'UP_Y'

# 1. Render Bedside Sensor Close-Up
scene.camera = cam_close
render_close_out = os.path.join(RENDERS_DIR, "bedroom_sensor_closeup.png")
scene.render.filepath = render_close_out
print("Rendering Bedside Sensor Close-Up...")
bpy.ops.render.render(write_still=True)
print(f"Close-up saved: {render_close_out}")

# 2. Render Full Isometric Diorama
scene.camera = cam_obj
render_out = os.path.join(RENDERS_DIR, "bedroom_simulation_japandi.png")
scene.render.filepath = render_out
print("Rendering Japandi Isometric Bedroom Diorama...")
bpy.ops.render.render(write_still=True)
print(f"Render saved: {render_out}")

# Remove lights & camera before final save to ensure .blend opens 100% crash-proof on user's GPU!
temp_rigs = [sun, fill, point_lamp, cam_obj, cam_close]
for rig in temp_rigs:
    bpy.data.objects.remove(rig, do_unlink=True)

# Save Master .blend File
bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
print(f"Master simulation .blend saved: {BLEND_PATH}")

print("=== Japandi Isometric Bedroom Simulation Complete! ===")
