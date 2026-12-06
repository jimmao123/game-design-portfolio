# Run headless (no editor window):
#   UnrealEditor-Cmd.exe RE9CareCenter.uproject -run=pythonscript -script="<abs path>/Tools/make_level.py" -unattended -nullrhi -nosplash -nop4
# Creates /Game/RE9Whitebox/Maps/CareCenter_Whitebox with the whitebox builder, lights, fog and game mode.
import unreal

MAP = '/Game/RE9Whitebox/Maps/CareCenter_Whitebox'
log = unreal.log

builder_cls = unreal.load_class(None, '/Script/RE9CareCenter.WBLevelBuilder')
gm_cls = unreal.load_class(None, '/Script/RE9CareCenter.WBGameMode')
if builder_cls is None or gm_cls is None:
    raise RuntimeError('RE9CareCenter C++ classes not found - build the editor target first')

if unreal.EditorAssetLibrary.does_asset_exist(MAP):
    unreal.EditorAssetLibrary.delete_asset(MAP)

world = unreal.EditorLoadingAndSavingUtils.new_blank_map(False)
eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)

def spawn(cls, loc=(0, 0, 0), rot=(0, 0, 0), label=None):
    a = eas.spawn_actor_from_class(cls, unreal.Vector(*loc), unreal.Rotator(*rot))
    if label:
        a.set_actor_label(label)
    return a

b = spawn(builder_cls, label='RE9_CareCenter_Whitebox')
log('[RE9] builder: %s spawn=%s' % (b.get_editor_property('build_summary'), b.get_editor_property('spawn_location')))

sun = spawn(unreal.DirectionalLight, (0, 0, 3000), (-35, -30, 0), 'Moon')   # Rotator(roll, pitch, yaw) in python
try:
    sun.set_actor_rotation(unreal.Rotator(roll=0, pitch=-35, yaw=-30), False)
except Exception:
    pass
lc = sun.get_component_by_class(unreal.DirectionalLightComponent)
lc.set_editor_property('intensity', 0.6)
lc.set_light_color(unreal.LinearColor(0.7, 0.78, 1.0, 1.0))
try:
    lc.set_editor_property('atmosphere_sun_light', True)
except Exception:
    pass

sky = spawn(unreal.SkyLight, (0, 0, 3200), label='SkyLight')
sc = sky.get_component_by_class(unreal.SkyLightComponent)
sc.set_editor_property('real_time_capture', True)
sc.set_editor_property('intensity', 0.6)
spawn(unreal.SkyAtmosphere, label='SkyAtmosphere')
fog = spawn(unreal.ExponentialHeightFog, (0, 0, -600), label='Fog')
try:
    fc = fog.get_component_by_class(unreal.ExponentialHeightFogComponent)
    fc.set_editor_property('fog_density', 0.01)
except Exception as e:
    log('fog: %s' % e)
ppv = spawn(unreal.PostProcessVolume, label='PostProcess')
ppv.set_editor_property('unbound', True)

ws = world.get_world_settings()
ws.set_editor_property('default_game_mode', gm_cls)

ok = unreal.EditorLoadingAndSavingUtils.save_map(world, MAP)
log('[RE9] saved map %s: %s' % (MAP, ok))
