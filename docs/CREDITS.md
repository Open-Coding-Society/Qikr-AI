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
| BodyParts3D 4.0 | The anatomy under `lessons/biology/heart/heart_exploded.glb` | CC BY-SA 2.1 Japan, (c) The Database Center for Life Science. See Art below |
| Godot Engine 4.7.2 | the app itself | MIT ([godotengine.org/license](https://godotengine.org/license)). Its built-in font, used on every panel, is Open Sans, under the SIL Open Font License 1.1 |
| Godot OpenXR Vendors plugin 5.2.0 | `addons/godotopenxrvendors/` | From the [GodotVR project](https://github.com/GodotVR/godot_openxr_vendors). The plugin's own code is MIT. The Khronos OpenXR loader and the vendor loaders it bundles are Apache 2.0, and its Meta parts are under the Oculus SDK License (`meta/LICENSE-SDK`). The license files are in that folder |

## Art

- **The heart** (`lessons/biology/heart/heart.glb` and its three textures) is an OCS VR 3D model, made for the team for this lesson. Its geometry and textures are original and procedural, built in Blender from scripts; it uses no third-party models, scans, textures or logos. Source and notes are in the team Drive under `OCS VR/3D Models/heart/`.
- **The detailed heart** (`lessons/biology/heart/heart_exploded.glb`) is an OCS VR 3D model made for this lesson, built on anatomy from **BodyParts3D**: the four cavities, the atrial walls, the valve leaflets and cusps, the papillary muscles, the great vessels and the coronary arteries and veins. The ventricle walls, the septa and the heart strings were built by the team. Credit: *BodyParts3D, (c) The Database Center for Life Science, licensed under CC Attribution-Share Alike 2.1 Japan*. Because it is derived from BodyParts3D, **this one file is itself under CC BY-SA 2.1 Japan**, not the license of the rest of the repo: anyone may reuse and change it with the same credit and under the same license. (The archive's newer license page says CC BY 4.0; we follow the stricter statement.) The part IDs used and the build notes are in the team Drive under `OCS VR/3D Models/heart_exploded/`. Source: [BodyParts3D](https://lifesciencedb.jp/bp3d/?lng=en), [download and license](https://dbarchive.biosciencedbc.jp/en/bodyparts3d/download.html).
- The flat cusps that stand in for the valves' own flaps until the model can move them are made by `tools/make_heart_scene.gd`.
- The pink shape that stands in for the lungs, the labels, the blood drop and the replacement valve are Godot's own shapes, placed by `tools/make_heart_scene.gd`.
- `cover.png` is a picture of the lesson's scene taken with `tools/shoot.gd`.
- The pictures in `docs/media/` are taken from the running app. They show the detailed heart, so they carry the same credit: *BodyParts3D, (c) The Database Center for Life Science, licensed under CC Attribution-Share Alike 2.1 Japan*.
- The app adds no third-party models, textures, fonts or sounds of its own.

## About

Built by the Open Coding Society VR team as a demo for [Qikr AI](https://www.qikr.ai/). Qikr's name is used to say who the demo is for; this is not a Qikr product.
