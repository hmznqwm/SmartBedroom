import bpy

blend_path = r"C:\Semester 3\CS\SmartSleepDetectorWokwi\enclosure_3d\smart_sleep_enclosure.blend"
bpy.ops.wm.open_mainfile(filepath=blend_path)

materials = bpy.data.materials

# 1. Configure Viewport Display Diffuse Colors
color_map = {
    "Mat_Body_White":   (0.92, 0.94, 0.96, 1.0),   # Crisp Matte Ceramic White
    "Mat_Faceplate":    (0.13, 0.15, 0.19, 1.0),   # Sleek Dark Slate / Charcoal Faceplate
    "Mat_PIR_Bezel":    (0.32, 0.36, 0.42, 1.0),   # Titanium / Gunmetal Bezel
    "Mat_PIR_Fresnel":  (0.88, 0.92, 0.98, 0.7),   # Translucent Fresnel Dome
    "Mat_LED_Red":      (1.00, 0.08, 0.12, 1.0),   # Vivid Glowing Red (Kipas)
    "Mat_LED_Yellow":   (1.00, 0.78, 0.05, 1.0),   # Vivid Glowing Amber (Lampu)
    "Mat_Metal_Brass":  (0.85, 0.68, 0.22, 1.0),   # Gold / Brass Standoffs
    "Mat_Metal_Dark":   (0.18, 0.18, 0.22, 1.0),   # Dark Metallic USB Port
    "Mat_Rubber_Feet":  (0.06, 0.06, 0.08, 1.0),   # Deep Matte Black Rubber
}

for mat_name, col in color_map.items():
    if mat_name in materials:
        m = materials[mat_name]
        m.diffuse_color = col
        # Also update Principled BSDF node if present
        if m.node_tree:
            for node in m.node_tree.nodes:
                if node.type == 'BSDF_PRINCIPLED':
                    if "Base Color" in node.inputs:
                        node.inputs["Base Color"].default_value = col

# Create special vibrant Accent Badge material
mat_badge = materials.new("Mat_Badge_Accent")
mat_badge.diffuse_color = (0.12, 0.60, 0.95, 1.0) # Modern Smart Tech Cyan/Blue
if mat_badge.node_tree:
    for node in mat_badge.node_tree.nodes:
        if node.type == 'BSDF_PRINCIPLED':
            if "Base Color" in node.inputs:
                node.inputs["Base Color"].default_value = (0.12, 0.60, 0.95, 1.0)

if "Smart_Sleep_Badge" in bpy.data.objects:
    obj_b = bpy.data.objects["Smart_Sleep_Badge"]
    obj_b.data.materials.clear()
    obj_b.data.materials.append(mat_badge)

# 2. Configure 3D Viewport Shading for Instant Rich Visuals in Solid Mode
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type == 'VIEW_3D':
            for space in area.spaces:
                if space.type == 'VIEW_3D':
                    sh = space.shading
                    sh.type = 'SOLID'
                    sh.color_type = 'MATERIAL'      # Use the vibrant material colors!
                    sh.light = 'STUDIO'
                    sh.studio_light = 'Default'
                    sh.show_shadows = True          # Enable soft viewport contact shadows
                    sh.show_cavity = True           # Enable cavity/ridge highlight for high detail
                    sh.cavity_type = 'BOTH'
                    sh.cavity_ridge_factor = 1.2
                    sh.cavity_valley_factor = 1.0
                    
                    # Ensure optimal camera distance & isometric perspective
                    rv3d = space.region_3d
                    if rv3d:
                        rv3d.view_distance = 0.28
                        rv3d.view_location = (0.0, 0.0, 0.02)
                        rv3d.view_rotation = (0.7804, 0.4835, -0.2087, -0.3369)

bpy.ops.wm.save_as_mainfile(filepath=blend_path)
print("=== Successfully applied vibrant colors and viewport cavity shading! ===")
