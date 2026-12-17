# Demo day guide

What to check on the Quest 3 before Friday, and a script for the short headset video for Qikr.

**Nothing in this repo has run on a headset yet.** Everything is tested headless and on a laptop. The list below is what only a headset can show, most likely problems first.

## Put it on the headset

1. Build and install: see "Run it on the Quest 3" in the [README](../README.md). Always export again before installing: an APK older than the last commit is the wrong app.
2. Use a roomscale boundary with about 3 by 3 meters clear. A stationary boundary is too small.
3. Stand at the back edge of the space and face into it. Then start **Qikr VR Lessons** from **Unknown Sources**. The lesson appears in front of where you were standing and looking when it started.
4. If it is in the wrong place, hold the Meta button on the right controller to recenter. In a smaller room, stay put and turn the heart with a thumbstick instead of walking.

To see the app's own errors while it runs: `adb logcat -s godot`.

## Headset checklist

| # | Check | If it is wrong |
|---|---|---|
| 1 | The real room shows behind the menu (passthrough), with no black sky or floor | In `project.godot` check `openxr/extensions/meta/passthrough` and `openxr/environment_blend_mode`; in the export preset check `meta_xr_features/passthrough` |
| 2 | The menu is in front of you at a comfortable distance and its text is sharp | Its place and size are in `scenes/main.tscn` |
| 3 | A thin ray shows from the right controller only when it is on a panel; the trigger presses **Start lesson** | Controller actions are in `openxr_action_map.tres`. The pointing hand is in **Settings** on the menu |
| 4 | The heart is about a step in front of you, between waist and head height, see-through so the valves and blood inside show, and its chambers beat | `HEART_AT` (set in `_read_model()`) and `MODEL_SCALE` in `tools/make_heart_scene.gd`, then rebuild the scene with that tool |
| 5 | The six labels are in two rows in front of the heart at waist height and you can grab each one with grip or trigger | The label shelf is set in `_labels()` in the same tool |
| 6 | A held label sits in your hand and turns with your wrist; letting go on its slot snaps it in with a tap you can feel | `scripts/input/vr_grabber.gd` |
| 6a | From where you stand, point a controller at a label out of reach: a thin ray shows. **Hold** trigger or grip and swing the ray to its slot: the label jumps into the slot while you point at it, and letting go leaves it there. Then **click** another label (press and let go) and it follows the ray with no button held; click its slot and it snaps in. Clicking at nothing sends it back. **Settings > Snap from afar > Off** takes the ray away and leaves only grabbing by hand. With it on, a ray that lands just beside a button on any panel (within 4 cm) snaps onto it: the dot jumps onto the button and the trigger presses it | `try_grab_from_afar()` and `carry_along()` in `scripts/input/vr_grabber.gd`; which place a ray points at is `zone_on_ray()` in `scripts/input/aim.gd` |
| 7 | A wrong label goes back to the shelf and the tutor explains | |
| 8 | After the labels, seven blue rings appear. The drop can be carried to the highest ring (the lungs, about 1.8 m up on your right) without stretching | First try **Settings > Lesson height > Lower** or **Lesson size > Smaller**: they are there for short or seated learners. If it is too high for everyone, lower `HEART_AT` in `_read_model()` in `tools/make_heart_scene.gd` and rebuild |
| 9 | The drop turns red at the pink lung, on your right | |
| 10 | After the full trip, yellow arrows pulse at the mitral valve and four rings light up at the four valves. Small beads now travel the whole route by themselves, blue to the lungs and red after, moving in pushes with the beat | |
| 11 | The replacement valve on the mitral valve stops the arrows. About two seconds later a question comes up in front of you, wherever you are standing: three questions, one at a time. A wrong answer is crossed out and the tutor nudges; the right one turns green with a **Next question** button. After the third, the success screen comes up in the same place | The questions are the `"answer"` steps in `data/lessons.json`. `finish_delay`, `question_delay` and `success_distance` are set in `_build()` in `tools/make_heart_scene.gd`; then rebuild |
| 12 | Flicking a thumbstick left or right turns the heart around you | `SNAP_TURN` in `scripts/core/room.gd` |
| 13 | It stays smooth the whole way through. To measure, watch `adb logcat -s VrApi` (each line has `FPS=`) or use the OVR Metrics Tool; it should hold 72 | First set `anti_aliasing/quality/msaa_3d=0` in `project.godot`. Then lower `pixels_per_meter` (menu: `scenes/main.tscn`; lesson panels: `_panels()` in the tool) |
| 14 | Taking the headset off and putting it back on does not add to the lesson's time | |
| 15 | You hear a soft heartbeat coming from the heart, in time with the squeeze. A tick when you grab, a chime for a right place, a low note for a wrong one. | Check the headset volume. The sounds are in `scripts/core/sounds.gd` |
| 16 | A small **Heart rate** panel is up and to the left of the heart. Pointing at **Exercising** and pressing the trigger speeds the beat up over a second or two, the heartbeat sound keeps time with it, and the tutor says why. **Resting** slows it again | The panel's place and size are in `_pace()` in `tools/make_heart_scene.gd`; the rates and the words are under `"controls"` in `data/lessons.json` |
| 16a | Under **Heart rate** is **Heart view**. Press **Explode heart**: you hear a low thump and a rising sweep, the room around you dims a little, then the heart comes apart, each part straight out from where it sat, and turns solid. Nothing overlaps badly and you can tell which part is which. The label cards you haven't placed and the empty slots are out of sight; a label you placed has gone with its part | The layout is `EXPLODE_DETAILED` in `tools/make_heart_scene.gd`; the timing and the dimming are on `Heart/Explode` (`scripts/core/exploded_view.gd`) |
| 16b | With the heart apart: the atria squeeze, then the ventricles; the two valves between the chambers are open while the ventricles fill and shut while they squeeze, and the two exit valves do the opposite. They are never open together. Blue beads run from the venae cavae through the right side out along both pulmonary arteries, red beads from the pulmonary veins through the left side out along the aorta, and they only pass a valve while it is open | The beat is `CYCLE` in `tools/make_heart_scene.gd`, from `docs/HEART_BEHAVIOR.md` |
| 16c | Point at a part (the ray, or the mouse on a laptop): its name grows and a line says what it does. A part you haven't labeled yet shows **?** | The words are under `"explore"` in `data/lessons.json` |
| 16d | Press **Whole**: the parts fly back the way they came, the room brightens, the cards and slots return and the lesson carries on. Press the two buttons fast many times: nothing ends up out of place | |
| 16e | **Settings** > **Motion** > **Gentle**, then open the lesson again: the heart comes apart slowly, all parts together, with no swing past their places; the squeeze is half as big and the beads move slower | |
| 17 | **Settings** on the menu swaps it for the settings panel. Each choice takes effect at once: **Black room** shuts the real room out and leaves only the lesson on black (**Real room** brings it back), **Seated** lowers the view, **Lesson height** moves the whole lesson down 20 cm or up 15 cm, **Lesson size Smaller** shrinks it to four fifths and brings its far parts nearer, **Left** moves the ray to the left controller, **Snap from afar Off** leaves only grabbing by hand (on a laptop, only dragging), **Turning Off** stops the thumbstick turning you, **Sound Off** silences the lesson. **Done** brings the menu back, and the choices are still there after restarting the app | The rows are `ROWS` in `scripts/ui/settings_panel.gd`; `apply_settings()` in `scripts/core/room.gd` reads them |
| 18 | During the lesson, the left controller's menu button (or **B** / **Y**) brings up a **Paused** panel in front of you: **Resume**, **What do I do next?**, **Restart lesson** (press twice) and **All lessons**. The same button closes it. Time spent paused is not counted | `MENU_ACTIONS` in `scripts/core/room.gd`; the panel's size is in `_quiz()` in `tools/make_heart_scene.gd` |

Write down anything that is off, with the row number.

## The video (about 90 seconds)

Record in the headset: **Camera > Record video**, or cast to a phone or laptop and record there. Passthrough shows in recordings only if the recording setting allows it; check one short clip first.

| Time | What to show | What to say |
|---|---|---|
| 0:00 | The menu floating in the real room. Point at **Inside the heart** | "This is a lesson you can walk around. The room is real; only the lesson is added." |
| 0:08 | Press **Start lesson**. Walk a half circle around the beating heart | "A heart, eight times real size. From the front it's open, so you can see the four chambers." |
| 0:20 | Turn to the tutor panel on the right | "The tutor explains each step. Today its words come from the lesson itself. This is where Qikr's AI tutor plugs in." |
| 0:28 | Place two labels correctly | "First, name the parts." |
| 0:36 | Place one label wrong on purpose. Let the tutor's correction show over the heart | "When I get one wrong, the tutor tells me what that spot is, not the answer." |
| 0:44 | Place the rest (speed this part up in the edit) | |
| 0:50 | Carry the blood drop through the seven rings. Pause at the lung as it turns red | "Then follow one drop of blood: in from the body, to the lungs for oxygen, and out again." |
| 1:08 | The leak arrows appear. Try the wrong valve once, then the mitral valve | "One valve is leaking. I have to work out which." |
| 1:20 | The success screen | "Score, time, mistakes, and what I learned. Every step and every mistake is saved, so a teacher view could show where a class gets stuck." |
| 1:28 | Back to the menu, showing the three lessons marked coming soon | "Each lesson is one data entry and one scene. The same engine runs any subject." |

## What to tell Qikr it is, and is not

- **It is** one working lesson, a general lesson engine, a tutor that any AI can sit behind, and results a teacher view can read.
- **The heart is our own model**, made for this lesson. The lungs are a simple stand-in shape beside it.
- **The tutor is not AI yet.** It answers from the lesson's own text. Plugging in a real tutor is one script, one line of config and one export permission (see [ARCHITECTURE.md](ARCHITECTURE.md)).
- **There is no teacher view yet.** The data for one is saved with every run.
- **Results are saved on the headset only.** Sending them to a server is built for, and off.
