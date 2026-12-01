# Demo day guide

What to check on the Quest 3 before Friday, and a script for the short headset video for Qikr.

**Nothing in this repo has run on a headset yet.** Everything is tested headless and on a laptop. The list below is what only a headset can show, most likely problems first.

## Put it on the headset

1. Build and install: see "Run it on the Quest 3" in the [README](../README.md).
2. Stand in a clear space of about 2 by 2 meters with a roomscale boundary. A stationary boundary is too small: you step toward the heart and to both sides.
3. Start **Qikr VR Lessons** from **Unknown Sources**.

## Headset checklist

| # | Check | If it is wrong |
|---|---|---|
| 1 | The real room shows behind the menu (passthrough), with no black sky or floor | In `project.godot` check `openxr/extensions/meta/passthrough` and `openxr/environment_blend_mode`; in the export preset check `meta_xr_features/passthrough` |
| 2 | The menu is in front of you at a comfortable distance and its text is sharp | Its place and size are in `scenes/main.tscn` |
| 3 | A thin ray shows from the right controller only when it is on a panel; the trigger presses **Start lesson** | Controller actions are in `openxr_action_map.tres`; the pointing hand is the `pointer_hand` setting |
| 4 | The heart is about a step in front of you, between waist and head height, open at the front, and its chambers beat | `HEART_AT` and `MODEL_SCALE` in `tools/make_heart_scene.gd`, then rebuild the scene with that tool |
| 5 | The six labels are in two rows in front of the heart at waist height and you can grab each one with grip or trigger | The label shelf is set in `_labels()` in the same tool |
| 6 | A held label sits in your hand and turns with your wrist; letting go on its slot snaps it in with a tap you can feel | `scripts/input/vr_grabber.gd` |
| 7 | A wrong label goes back to the shelf and the tutor explains | |
| 8 | After the labels, seven blue rings appear. The drop can be carried to the top ring by the vena cava without stretching | Lower `HEART_AT` if a shorter person can't reach |
| 9 | The drop turns red at the pink lung, on your right | |
| 10 | After the full trip, yellow arrows pulse at the mitral valve and four rings light up at the four valves | |
| 11 | The replacement valve on the mitral valve stops the arrows. About three seconds later the success screen comes up in front of you, wherever you are standing | `finish_delay` and `success_distance` on the lesson scene |
| 12 | Flicking a thumbstick left or right turns the heart around you | `SNAP_TURN` in `scripts/core/room.gd` |
| 13 | It stays smooth (72 frames per second) the whole way through | Lower `pixels_per_meter` on the panels first; they are the heaviest thing drawn |
| 14 | Taking the headset off and putting it back on does not add to the lesson's time | |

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
| 1:20 | The success screen | "Score, time, mistakes, and what I learned. Every step and every mistake is saved, so a teacher can see where a class gets stuck." |
| 1:28 | Back to the menu, showing the three lessons marked coming soon | "Each lesson is one data file and one scene. The same engine runs any subject." |

## What to tell Qikr it is, and is not

- **It is** one working lesson, a general lesson engine, a tutor that any AI can sit behind, and results a teacher view can read.
- **The heart is our own model**, made for this lesson. The lungs are a simple stand-in shape beside it.
- **The tutor is not AI yet.** It answers from the lesson's own text. Plugging in a real tutor is one script and one line of config (see [ARCHITECTURE.md](ARCHITECTURE.md)).
- **Results are saved on the headset only.** Sending them to a server is built for, and off.
