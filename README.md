# Qikr VR Lessons

A mixed reality lesson for the Meta Quest 3, built in Godot 4.7.2 as a demo for [Qikr AI](https://www.qikr.ai/). Qikr makes AI tutors for schools. This shows what one of their lessons could be when a student can walk around it instead of reading about it.

In the headset the student stays in their real room. The headset's cameras show the room around them, and only the lesson is drawn into it: the menu, the heart, the labels and the tutor's panel. There is no virtual room.

The first lesson is **Inside the heart**:

1. Walk around a beating heart, many times real size, and look inside.
2. Grab six labels and put each on the chamber or valve it names.
3. Carry one drop of blood through the heart in order: body, right atrium, right ventricle, lungs, left atrium, left ventricle, body. It turns from blue to red at the lungs.
4. One valve leaks. Work out which, and fit a replacement.

A tutor panel explains every step and every mistake. At the end a success screen shows the score, the time, the mistakes and what the lesson taught, and the result is saved.

The heart is a model made for this lesson (`lessons/biology/heart/heart.glb`): the four chambers, the four valves and the great vessels, opened at the front so you can see inside. The lesson's slots and waypoints are placed from markers inside the model, so a new version of the model drops in by re-running one tool.

## Run it on a laptop

1. Install **Godot 4.7.2** (standard build, not .NET).
2. Clone this repo and open `project.godot` from Godot's project manager (**Import**).
3. Press **F5**.

| To do this | Do this |
|---|---|
| Press a button on a panel | Left click |
| Pick something up and carry it | Hold the left mouse button and drag |
| Put it down | Drag it over a slot (it jumps there) and let go |
| Walk around the heart | Hold the right mouse button and drag, or use the arrow keys |
| Move closer or back | Mouse wheel |

OpenXR prints a few "failed to start" lines when no headset is attached. That's expected; the app runs in laptop mode.

## Run it on the Quest 3

One-time setup on the computer:

1. In Godot: **Editor > Manage Export Templates**, and install the 4.7.2 templates.
2. Install the Android SDK and a JDK 17, and point **Editor Settings > Export > Android** at them.
3. **Project > Install Android Build Template**.

Then:

1. Turn on developer mode on the headset, plug it in with USB, and allow USB debugging in the headset.
2. **Project > Export**, pick the **Quest** preset, and **Export Project** to `build/qikr-vr-lessons.apk`. Or press the remote deploy button in the editor's top right to build and launch in one step.
3. From a terminal: `adb install -r build/qikr-vr-lessons.apk`. It appears in the headset under **Unknown Sources**.

| To do this | Do this |
|---|---|
| Press a button on a panel | Point at it with the right controller and pull the trigger |
| Pick something up | Reach to it and hold the grip or the trigger |
| Put it down | Move it onto a slot and let go |
| Walk around the heart | Walk. In a small room, flick a thumbstick left or right to turn the heart around you instead |

The app asks the headset for passthrough, so the real room shows behind the lesson. On a laptop there is no real room to show, so a dark floor and sky are drawn instead.

The OpenXR vendors plugin (`addons/godotopenxrvendors`) and the Quest export preset are in the repo. No keys or signing credentials are: release signing stays on your own machine (`export_credentials.cfg` is ignored by git).

## Add a lesson

A lesson is one data entry and one scene. No engine code changes.

1. **Write the entry.** Add an object to `"lessons"` in `data/lessons.json`. Give it an id like `subject.lesson`, a title, an intro, a goal, score rules, what was learned, its objects, and its steps. Each step has an id like `subject.lesson.step_name`, a hint, and a "why". `scripts/core/lesson_catalog.gd` lists every field.
2. **Build the scene.** Make `lessons/<subject>/<lesson>/<lesson>.tscn`. Put `scripts/core/lesson_scene.gd` on the root and set its `lesson_id`. Instance `scenes/room.tscn` as `Room`. Add a `TutorPanel` and a `SuccessScreen` (the scripts in `scripts/ui/`).
3. **Place the pieces.** For every object in the entry, add a `RigidBody3D` with `scripts/core/grabbable_object.gd` at the node path the entry names. For every step, add an `Area3D` with `scripts/core/snap_zone.gd` at the step's `zone` path. Each needs a collision shape; meshes go in child nodes.
4. **Run it.** The lesson appears in the menu. If the scene and the entry disagree, the lesson scene prints exactly what is missing or extra.
5. **Test it.** Copy `tests/run_heart_tests.gd`, point it at your scene, and play the lesson through in code.

`tools/make_heart_scene.gd` builds the heart scene from code and is a worked example of steps 2 and 3. After changing it, or after a new `heart.glb`, run `godot --headless --script res://tools/make_heart_scene.gd` to rebuild `heart.tscn`.

## Tests

Headless suites cover the lesson data, the runner, saves, the tutor, grabbing, the panels, and the whole heart lesson played start to finish (by drops and by mouse).

```
GODOT=/path/to/godot tests/run_all.sh
```

Or one at a time: `godot --headless --script res://tests/run_heart_tests.gd`.

## Where things are

| Path | What |
|---|---|
| `data/lessons.json` | Every lesson: steps, hints, score rules, tutor notes |
| `data/config.json` | Which tutor and which backend. No secrets, ever |
| `scripts/core/` | The engine: lesson catalog, runner, step checker, snap zones, grabbable objects, the lesson scene script |
| `scripts/ui/` | 3D panels: lesson menu, tutor panel, success screen, and the one theme file |
| `scripts/input/` | One pointer and grab layer for the mouse and the controllers |
| `scripts/save/` | SaveService and the local save file |
| `scripts/tutor/` | TutorService and the local tutor |
| `lessons/<subject>/<lesson>/` | A lesson's scene and pictures |
| `tests/`, `tools/` | Headless tests; scripts that build scenes and take pictures |
| `docs/` | [Architecture](docs/ARCHITECTURE.md), [demo day guide](docs/DEMO.md), [credits](docs/CREDITS.md) |

## Rules for this repo

- 3D panels only. A `CanvasLayer` doesn't show in a headset.
- In the headset, draw only the lesson. The real room is the room.
- Real scale: 1 unit is 1 meter.
- Everything must work with the mouse on a laptop and with controllers on the Quest.
- Nothing in `scripts/` may name a specific lesson. Lessons are data.
- All saving goes through `SaveService`; all hints go through `TutorService`.
- Work on a branch, open a pull request into `main`, and link the issue it closes.
