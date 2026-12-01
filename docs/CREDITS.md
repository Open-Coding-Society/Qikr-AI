# Credits

## Code reused from the OCS VR game

These files started as copies from [Open-Coding-Society/vr-game](https://github.com/Open-Coding-Society/vr-game) and were made general here ("part" and "mission" became "object" and "lesson"). The two repos are not linked; nothing is shared at build time.

| File here | From Open-Coding-Society/vr-game |
|---|---|
| `scripts/core/grabbable_object.gd` | `scripts/grabbable_part.gd` |
| `scripts/core/snap_zone.gd` | `scripts/snap_zone.gd` |
| `scripts/core/lesson_scene.gd` | ideas from `scripts/missions/mission.gd` |
| `scripts/core/room.gd`, `scenes/room.tscn` | `scripts/room.gd`, `scenes/room.tscn` |
| `scripts/input/mouse_grabber.gd` | `scripts/input/mouse_grabber.gd` |
| `scripts/input/vr_grabber.gd` | `scripts/input/vr_grabber.gd` |
| `scripts/input/pointer.gd` | `scripts/input/menu_pointer.gd` |
| `scripts/ui/screen_3d.gd` | `scripts/ui/menu_screen_3d.gd` |
| `scripts/ui/ui_theme.gd` | the helper layout of `scripts/ui/menu_theme.gd` (the look is new) |
| `scripts/save/save_service.gd`, `local_save_backend.gd` | `scripts/save/` |
| `tests/suite.gd` | the test style of `tests/run_save_tests.gd` |
| `openxr_action_map.tres` | `openxr_action_map.tres` |

## Third-party

| What | Where | License |
|---|---|---|
| Godot Engine 4.7.2 | the app itself | MIT ([godotengine.org/license](https://godotengine.org/license)). Its built-in font, used on every panel, is Open Sans, under the SIL Open Font License 1.1 |
| Godot OpenXR Vendors plugin 5.2.0 | `addons/godotopenxrvendors/` | From the [GodotVR project](https://github.com/GodotVR/godot_openxr_vendors). The plugin's own code is MIT. The Khronos OpenXR loader and the vendor loaders it bundles are Apache 2.0, and its Meta parts are under the Oculus SDK License (`meta/LICENSE-SDK`). The license files are in that folder |

## Art

- **The heart** (`lessons/biology/heart/heart.glb` and its three textures) is an OCS VR 3D model, made for the team for this lesson. Its geometry and textures are original and procedural, built in Blender from scripts; it uses no third-party models, scans, textures or logos. Source and notes are in the team Drive under `OCS VR/3D Models/heart/`.
- The pink shape that stands in for the lungs, the labels, the blood drop and the replacement valve are Godot's own shapes, placed by `tools/make_heart_scene.gd`.
- `cover.png` is a picture of the lesson's scene taken with `tools/shoot.gd`.
- The app adds no third-party models, textures, fonts or sounds of its own.

## About

Built by the Open Coding Society VR team as a demo for [Qikr AI](https://www.qikr.ai/). Qikr's name is used to say who the demo is for; this is not a Qikr product.
