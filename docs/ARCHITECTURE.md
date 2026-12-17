# Architecture

How the app is put together, and where Qikr's AI tutor and a backend plug in.

## The idea

Lessons are data. The engine is small and shared, and it never names a lesson. Two services, one for hints and one for saving, are the only doors to the outside, so what is behind each door can change without the rest of the app knowing.

```
            data/lessons.json                 data/config.json
                   |                                 |
                   v                                 v
  +---------------------------------+     +--------------------+
  |  core                           |     |  services          |
  |  LessonCatalog   reads + checks |     |  TutorService -----+--> provider (local now, Qikr AI later)
  |  LessonRunner    steps, score   |<--->|  SaveService  -----+--> local file, plus a sync (API later)
  |  StepChecker     kinds of step  |     +--------------------+
  |  FitRules        "does it fit?" |
  |  LessonScene     wires a scene  |
  |  SnapZone, GrabbableObject      |
  +---------------------------------+
        ^                    ^
        |                    |
  +-----------+        +-----------+
  |  input    |        |  ui       |
  |  pointer  |        |  3D panels|
  |  grabbers |        |  one theme|
  +-----------+        +-----------+
        ^                    ^
        +---------+----------+
                  |
     lessons/<subject>/<lesson>/<lesson>.tscn
```

## Layers

### Data: `data/`

- `lessons.json` holds every lesson: id, title, subject, scene path, intro, goal, score rules, objects, steps, hints, and notes for a tutor.
- Ids are stable and dotted: `biology.heart` for a lesson, `biology.heart.fix_valve` for a step. Saves and a backend use the same ids.
- `config.json` picks the tutor provider and turns the backend on or off. It never holds keys, tokens or passwords.

### Core: `scripts/core/`

| Script | Job |
|---|---|
| `lesson_catalog.gd` | Reads `lessons.json` and checks it. A bad field is reported by name, and a lesson with a problem is left out so the others still load. |
| `lesson_runner.gd` | Runs one lesson with no scene: which steps are done, mistakes, hints, score, time, pauses. Its `result()` is what gets saved. Its `judge()` decides whether an object belongs on a step. |
| `step_checker.gd` | Knows the kinds of step. Today that is `place`, with `pass_through` and `decoys`. A new kind of task is added here. |
| `fit_rules.gd` | Rules written in the lesson data that say whether an object fits ("this part only fits that socket"). |
| `lesson_scene.gd` | The script on every lesson scene's root. It gives the scene's nodes their data, and turns grabs, drops and button presses into runner calls, tutor hints and panel updates. |
| `snap_zone.gd`, `grabbable_object.gd` | A place an object goes, and a thing the player can pick up. |
| `model_view.gd` | Holds an imported model and hides the parts of it a lesson doesn't want shown. |
| `sounds.gd` | A lesson's sounds, made in code from a few notes each (no audio files): a tick, a chime, a low note, an ending tune, and a beat that keeps time with a `pulse.gd`. A lesson adds its own as data. |
| `path_flow.gd` | Beads that travel a route through places in the scene, again and again, changing color at one of them and surging with a `pulse.gd`. The heart uses it for blood that keeps going round once the route is traced. |
| `cycle.gd` | One repeating cycle that many things keep time with: where it is (`phase`) and named tracks, each a number from 0 to 1 over the cycle. The heart's is one beat, with tracks for how squeezed the atria and ventricles are, how open each pair of valves is, and how fast blood moves on each stretch (`docs/HEART_BEHAVIOR.md`). A `pulse.gd` or `path_flow.gd` with `follow` set reads a track, so everything stays in step. |
| `exploded_view.gd` | Pulls a model apart and puts it back: parts and how far each goes, the things that ride along with a part (its label slot and label, its places, its valve), what is shown, hidden, put away or made solid while it is open, the room dimming first, each part's name and one line about it for the part pointed at. A lesson's control opens it with `set_value()`. It only adds to where a part is, so a part can beat and fly apart at once. |
| `tempo.gd` | One dial that sets the `rate` of the nodes it lists, easing between values, so a whole scene speeds up together (the heart rate). |
| `room.gd`, `pulse.gd` | The space the player is in (light, player, input) and a small "beat" animation (which can keep its own time or follow a `cycle.gd`, and can scale a part, swing it like a valve's flap, or drive a model's shape key). `room.gd` can also dim everything around the lesson (`set_dim()`). In the headset `room.gd` turns on passthrough and removes the virtual floor and sky, so only the lesson is drawn over the real room. |

### Input: `scripts/input/`

- `mouse_grabber.gd` and `vr_grabber.gd` have the same signals and only call `grab()` and `drop()`. The room picks one at start.
- Both can grab from afar (the `far_grab` setting, on by default). A controller that is near nothing points a ray; the mouse always does. Hold and drag, or click the object and then click its place: while the ray points at a SnapZone the object sits in it, so the player sees where it will land. `aim.gd` answers what a ray points at for both, and it is the zone whose snap point the ray comes closest to, not the first box it clips. The same setting makes the pointer snap onto a panel button it lands within 4 cm of (`snap_pixel()` in `screen_3d.gd`).
- `pointer.gd` is the one pointer for every panel: the mouse on a laptop, a controller ray in the headset.

### UI: `scripts/ui/`

- Every panel is a `screen_3d.gd`: normal Godot controls drawn in a SubViewport and shown on a quad in the room. There is no `CanvasLayer` anywhere.
- A panel is only redrawn when something on it changes, which keeps the Quest's frame rate up.
- `ui_theme.gd` is the one file with colors, sizes and styled controls.
- `name_tag.gd` and `tag_slot.gd` are the looks of a name card and the slot it goes in on a 3D model (rounded card, color edge by side, leader line, a dot that lights for the slot a held card would drop into, green when right, a shake when wrong). Their colors and sizes are the `TAG_*` constants in `ui_theme.gd`. An object's `fact` in the lesson data shows under its card once it is in place.
- `lesson_menu.gd`, `tutor_panel.gd` and `success_screen.gd` only display what they are given.

`settings_panel.gd` is the settings screen on the menu: one line of data per setting, saved per learner through SaveService the moment it is pressed. `room.gd` and `sounds.gd` listen for the change, so nothing needs a restart. The room setting picks what is behind the lesson (`show_room()` in `room.gd`): the real room through the headset, or a plain black one. The height and size settings move and scale the player, not the lesson (`place_lesson()` in `room.gd`), so every lesson gets them for free and no zone or label can drift out of line.

`pause_panel.gd` comes up on the room's menu button (Esc on a laptop) with Resume, a reminder of the step to do, Restart and All lessons. The lesson's clock stops while it is open.

`quiz_panel.gd` shows one question at a time for steps of type `"answer"`, and `choice_bar.gd` a row of choices for a lesson's `"controls"`. Both only show and report presses; `lesson_scene.gd` decides what a press means.

### Lessons: `lessons/<subject>/<lesson>/`

A lesson's scene and its pictures. The scene says where things are; the data says what they are.

## Where Qikr's AI tutor plugs in

Everything asks for hints through one call:

```gdscript
var text: String = await TutorService.get_hint(lesson_id, step_id, context)
```

`context` says what just happened: the event (`intro`, `next`, `ask`, `step_done`, `wrong_object`, `wrong_place`, `wrong_fit`, `too_early`, `lesson_done`), the object the student used, where they put it, why it doesn't fit, and what must come first.

Behind the call is a provider. `local_tutor_provider.gd` ships now and answers from the lesson data, so the demo works offline. To use a real AI tutor:

1. Write a script with `get_hint(lesson, step, context) -> String`. It may `await` an HTTP request. It is handed the lesson's entry, including `tutor.notes` (who the students are and how to speak to them), which is ready to use in a prompt.
2. Optionally give it `setup(config, host)`. It receives the config and the TutorService node, to parent an `HTTPRequest` under.
3. Set `"tutor_provider": "res://path/to/your_provider.gd"` in `data/config.json`.
4. On the Quest, also set `permissions/internet=true` in the Quest export preset. The app ships without internet access, and a request that can't leave the headset just falls back to the local hint.

Nothing else changes. TutorService already handles the hard parts of a network tutor:

- A slow answer gets `tutor_timeout_s` seconds, then the lesson's own hint is used.
- An empty or failed answer falls back to the lesson's own hint.
- If a newer question is asked while an older one is still out, the older answer is not shown.

One thing to plan for: after a correct step the lesson asks twice in a row, for the praise and then for the next step's hint. With a network tutor that is two requests before any text shows, so a real provider should answer both from one call or keep the answers short.

## Where a backend plugs in

Everything saves through SaveService:

```gdscript
SaveService.record_result(lesson_id, step_results, score, duration_s, details)
SaveService.progress(lesson_id)
SaveService.setting(key) / SaveService.set_setting(key, value)
```

Saving has two layers:

1. **The local file, always.** `user://qikr_save.json`, with a `schema_version`, written to a temp file and then renamed, with the previous save kept as a backup. The app works with no network.
2. **A sync, when turned on.** After a result is saved locally it is handed to a sync script, which can take as long as it needs. Results it hasn't confirmed stay marked `synced: false` and are never dropped to make room. SaveService hands each result over once; retrying is the sync script's job: it reads `SaveService.pending_results()` (for example after sign-in, or when the network comes back) and calls `SaveService.mark_synced(id)` for each one the server takes.

To connect a backend (the Open Coding Society pattern is Flask with a JWT login):

1. Write a script with `push_result(result) -> bool` (it may `await`), and optionally `setup(config, host)`.
2. In `data/config.json` set `"api_enabled": true`, `"backend_url"`, and `"save_sync": "res://path/to/your_sync.gd"`.
3. On the Quest, also set `permissions/internet=true` in the Quest export preset.
4. Sign-in belongs in that script. Keep the token in memory or under `user://`, never in the repo. Call `SaveService.set_learner(id, name)` once the learner is known; each learner has their own progress and settings.

### What a saved result holds

Each run is stored with enough for a teacher view to read later:

```json
{
  "id": "a client-made UUID, so a server can ignore a repeat",
  "lesson_id": "biology.heart",
  "learner_id": "guest", "learner_name": "Guest",
  "started_at": "...", "at": "...",
  "completed": true, "score": 90, "duration_s": 184, "mistakes": 2, "hints": 1,
  "step_results": [
    {"step_id": "biology.heart.fix_valve", "done": true, "time_s": 181, "hints": 0,
     "mistakes": [{"kind": "wrong_place", "detail": "replacement valve on tricuspid valve", "at_s": 170}]}
  ],
  "synced": false
}
```

So a dashboard can answer: who did which lesson, how long each step took, which steps cause the most mistakes, and of what kind.

## Tests

`tests/run_all.sh` runs every suite headless.

| Suite | Covers |
|---|---|
| `run_core_tests.gd` | Config, lesson data checks, fit rules, the runner. Also checks that no engine script names a lesson. |
| `run_save_tests.gd` | The local save, upgrades, damaged files, learners, and a fake sync. |
| `run_tutor_tests.gd` | Hints for every event, a slow provider, a silent one, a stale answer. |
| `run_interaction_tests.gd` | Grabbing, snapping, the pointer, the panels, and the lesson scene script on made-up lessons. |
| `run_heart_tests.gd` | The heart lesson in its real scene, start to finish. |

The made-up lessons in `tests/fixtures/` are on purpose nothing like the real one, to show the engine doesn't depend on it.
