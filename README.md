# Qikr VR Lessons

A mixed reality lesson for the Meta Quest 3, built in Godot 4.7.2 as a demo for [Qikr AI](https://www.qikr.ai/). Qikr makes AI tutors for schools. This shows what one of their lessons could be when a student can walk around it instead of reading about it.

![The heart coming apart into its parts and going back together, with the blood still moving](docs/media/heart-explode.gif)

[Run it on a laptop](#run-it-on-a-laptop) · [Run it on the Quest 3](#run-it-on-the-quest-3) · [Add a lesson](#add-a-lesson) · [Architecture](docs/ARCHITECTURE.md) · [Demo guide](docs/DEMO.md)

**Where it stands:** the heart lesson plays from start to finish on a laptop with a mouse. The Quest build exports, but the lesson has not been tested on a headset yet.

## What it shows

| Pick a lesson | Name the parts | Take the heart apart |
|---|---|---|
| ![The lesson menu with Inside the heart selected](docs/media/menu.jpg) | ![A see-through heart with empty label slots and the tutor panel](docs/media/whole.jpg) | ![The heart pulled apart into named pieces](docs/media/exploded.jpg) |

- **Learning by doing.** Students place labels, carry a drop of blood through the heart and replace a leaky valve.
- **A tutor that explains mistakes.** Every step has a hint and a reason. The tutor is a local one for now, behind an interface where a real AI tutor could plug in.
- **Lessons are data.** A new lesson is one entry in a JSON file and one scene. The engine code stays the same.

## The heart lesson

In the headset the student stays in their real room. The headset's cameras show the room around them, and only the lesson is drawn into it: the menu, the heart, the labels and the tutor's panel. There is no virtual room.

The first lesson is **Inside the heart**:

1. Walk around a beating heart, many times real size, and look inside. Its walls are see-through, so the valves and the blood show.
   Press **Explode heart** and the room dims a little, then the heart comes apart into its parts, each straight out from where it sits. Every part keeps working: the walls squeeze, the valves open and shut, and blood runs along its real routes in time with the beat. Point at a part to read what it does. **Whole** puts it back together.
2. Grab six labels and put each on the chamber or valve it names. Reach for one, or point at it from where you stand: hold and swing it to its place, or click it and then click the place. Panel buttons snap too: point just beside one and the click still lands on it.
3. Carry one drop of blood through the heart in order: body, right atrium, right ventricle, lungs, left atrium, left ventricle, body. It turns from blue to red at the lungs.
4. One valve leaks. Work out which, and fit a replacement.

A tutor panel explains every step and every mistake. At the end a success screen shows the score, the time, the mistakes and what the lesson taught, and the result is saved.

The heart is a model made for this lesson (`lessons/biology/heart/heart_exploded.glb`): 24 separate parts in their true places, from the chambers and valves to the heart strings and the coronary vessels. The lesson's slots, its explode layout and the blood's routes are placed from markers inside the model, so a new version of the model drops in by re-running one tool. If that file is missing or lacks what the lesson needs, the tool builds the lesson around the first heart (`heart.glb`, cut open at the front), and without that from simple shapes. What the heart does and when is written down, with sources, in [docs/HEART_BEHAVIOR.md](docs/HEART_BEHAVIOR.md).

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

OpenXR prints a few errors about not finding a runtime when no headset is attached. That's expected; the app runs in laptop mode.

## Run it on the Quest 3

One-time setup on the computer:

1. In Godot: **Editor > Manage Export Templates**, and install the 4.7.2 templates.
2. Install the Android SDK and a JDK 17, and point **Editor Settings > Export > Android** at them.
3. **Project > Install Android Build Template**.

Then:

1. Turn on developer mode on the headset, plug it in with USB, and allow USB debugging in the headset.
2. **Project > Export**, pick the **Quest** preset, keep **Export With Debug** on (there is no release keystore in the repo), and **Export Project** to `build/qikr-vr-lessons.apk`. Or press the remote deploy button in the editor's top right to build and launch in one step. Always export again after pulling new commits: an old APK is the old app.
3. From a terminal: `adb install -r build/qikr-vr-lessons.apk`. It appears in the headset under **Unknown Sources**.

| To do this | Do this |
|---|---|
| Press a button on a panel | Point at it with the right controller and pull the trigger |
| Pick something up | Reach to it and hold the grip or the trigger |
| Put it down | Move it onto a slot and let go |
| Walk around the heart | Walk. In a small room, flick a thumbstick left or right to turn the heart around you instead |

The app asks the headset for passthrough, so the real room shows behind the lesson. **Settings > Room > Black room** swaps it for a plain black room with nothing but the lesson in it. On a laptop there is no real room to show, so a dark floor and sky are drawn instead.

The OpenXR vendors plugin (`addons/godotopenxrvendors`) and the Quest export preset are in the repo. No keys or signing credentials are: release signing stays on your own machine (`export_credentials.cfg` is ignored by git).

## Add a lesson

A lesson is one data entry and one scene. No engine code changes.

1. **Write the entry.** Add an object to `"lessons"` in `data/lessons.json`.
   - The lesson needs an `id` like `subject.lesson`, `subject` (the first part of the id), `scene` (the `res://` path of step 2), a `title` and a `goal`. An `intro`, `learned` lines, `score` rules, `minutes` and an `image` (a cover picture; a color wash is used without one) are optional.
   - `objects` maps each grabbable thing's node path to its `type` and `name`.
   - Each step needs `id` (like `subject.lesson.step_name`), `title`, `type` (`"place"`), `zone` (a node path), `zone_name` and `accepts` (an object `type`). Give it a `hint` and a `why`.
   - The fields are listed in `scripts/core/lesson_catalog.gd`; a step's options (`pass_through`, `decoys`, `guide`) are in `scripts/core/step_checker.gd`.
   - If the lesson is listed under `"coming_soon"`, delete it there.
2. **Build the scene.** Make `lessons/<subject>/<lesson>/<lesson>.tscn`. Put `scripts/core/lesson_scene.gd` on the root and set its `lesson_id`. Instance `scenes/room.tscn` and name it exactly `Room`. Add two `Node3D`s named exactly `TutorPanel` and `SuccessScreen`, with the scripts of those names in `scripts/ui/`. Optional `Node3D`s named `PausePanel` (`scripts/ui/pause_panel.gd`) and, for lessons with questions, `QuizPanel` (`scripts/ui/quiz_panel.gd`) add the pause menu and the quick check. An optional `Label3D` named `Caption` shows the tutor's first sentence near the action, and an optional `Node3D` named `Sounds` with `scripts/core/sounds.gd` gives the lesson its sounds.
3. **Place the pieces.**
   - For every object in the entry, add a `RigidBody3D` with `scripts/core/grabbable_object.gd` at the node path the entry names.
   - For every step, add an `Area3D` with `scripts/core/snap_zone.gd` at the step's `zone` path, and one for each of its decoy paths.
   - Each needs a `CollisionShape3D`; meshes go in child nodes. The default collision layers work.
   - Zones that are alternatives to each other (all the label slots, all the valve seats) must be children of one parent node. That is how the lesson knows a drop on the wrong one is a mistake.
   - Optional children: a `Label3D` named `Name` on an object shows its name. On a zone, a `Marker3D` named `SnapPoint` sets where the object ends up, a node named `Marker` shows that a place is there, and a node named `Highlight` is the glow for "do this next".
4. **Run it.** The lesson appears in the menu. If it doesn't, look in the Output panel for lines starting `lessons.json:` (the entry is wrong, and says which field). Lines starting `Lesson <id>:` mean the scene and the entry disagree, and say exactly what is missing or extra.
5. **Check it.** `godot --headless --script res://tools/check_lessons.gd` reads the entry, opens the scene and prints one line for each thing that is wrong or unfinished. [docs/WRITING_A_LESSON.md](docs/WRITING_A_LESSON.md) explains every field and the mistakes that are easy to make.
6. **Test it.** Copy `tests/run_heart_tests.gd`, point it at your scene, and play the lesson through in code.

`tools/make_heart_scene.gd` builds the heart scene from code and is a worked example of steps 2 and 3. After changing it, or after a new `heart.glb`, run `godot --headless --script res://tools/make_heart_scene.gd` to rebuild `heart.tscn`.

## Tests

Headless suites cover the lesson data, the runner, saves, the tutor, grabbing, the panels, and the whole heart lesson played start to finish (by drops, by mouse, by clicks and by pointing a controller from afar).

```
GODOT=/path/to/godot tests/run_all.sh
```

Or one at a time: `godot --headless --script res://tests/run_heart_tests.gd`.

GitHub runs the same suites on every pull request (`.github/workflows/tests.yml`), so a red check on a PR means a suite failed.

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
