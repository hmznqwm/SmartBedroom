import bpy

blend_path = r"C:\Semester 3\CS\SmartSleepDetectorWokwi\enclosure_3d\smart_sleep_enclosure.blend"
bpy.ops.wm.open_mainfile(filepath=blend_path)

scene = bpy.context.scene

# 1. Create clean Collections
col_enclosure = bpy.data.collections.new("SmartSleep_Enclosure")
scene.collection.children.link(col_enclosure)

col_studio = bpy.data.collections.new("Studio_Lighting_And_Cameras")
scene.collection.children.link(col_studio)

# Categorize objects
studio_names = [
    "Studio_Backdrop", "Key_Light", "Fill_Light", "Rim_Light",
    "Cam_Hero", "Cam_Front", "Cam_Rear", "Cam_Exploded"
]

for obj in list(scene.collection.objects):
    # Unlink from root
    scene.collection.objects.unlink(obj)
    
    if obj.name in studio_names:
        col_studio.objects.link(obj)
    else:
        col_enclosure.objects.link(obj)

# 2. Hide studio collection from viewport so the user only sees the clean 3D model
col_studio.hide_viewport = True

# 3. Delete Studio_Backdrop or make it completely invisible in viewport
if "Studio_Backdrop" in bpy.data.objects:
    bpy.data.objects["Studio_Backdrop"].hide_viewport = True
    bpy.data.objects["Studio_Backdrop"].hide_render = False

# 4. Select the main enclosure and center the view
for obj in bpy.data.objects:
    obj.select_set(False)

if "Enclosure_Base" in bpy.data.objects:
    bpy.data.objects["Enclosure_Base"].select_set(True)
    bpy.context.view_layer.objects.active = bpy.data.objects["Enclosure_Base"]

if "Enclosure_Lid" in bpy.data.objects:
    bpy.data.objects["Enclosure_Lid"].select_set(True)

# 5. Set Viewport Shading to Material Preview in all 3D viewports
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type == 'VIEW_3D':
            for space in area.spaces:
                if space.type == 'VIEW_3D':
                    space.shading.type = 'MATERIAL'
                    # Set clip end and focus
                    space.clip_start = 0.005
                    space.clip_end = 50.0

# 6. Save back to main blend file
bpy.ops.wm.save_as_mainfile(filepath=blend_path)
print("=== Successfully cleaned and organized smart_sleep_enclosure.blend ===")
