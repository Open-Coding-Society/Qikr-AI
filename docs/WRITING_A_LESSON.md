# Writing a lesson

A lesson is one entry in `data/lessons.json` and one scene. This page is about the entry: what to write, in what order, and how to check it. The README's **Add a lesson** section covers building the scene.

## Start from the smallest lesson that works

```json
{
  "id": "space.planets",
  "title": "The inner planets",
  "subject": "space",
  "scene": "res://lessons/space/planets/planets.tscn",
  "goal": "Put each planet on its orbit.",
  "objects": {
    "Planets/Earth": {"type": "earth", "name": "Earth"}
  },
  "steps": [
    {
      "id": "space.planets.place_earth",
      "title": "Place Earth",
      "type": "place",
      "zone": "Orbits/Third",
      "zone_name": "third orbit",
      "accepts": "earth",
      "hint": "Earth is the third planet from the Sun.",
      "why": "Earth sits where water can stay liquid."
    }
  ]
}
```

- `id` is `subject.lesson`, and each step's id is `subject.lesson.step_name`. Lowercase letters, digits and `_` only. Saves and a backend use these ids, so don't rename one after students have played it.
- `objects` maps a node path in the scene to what the thing is. `type` is what steps ask for; `name` is how the tutor says it in a sentence.
- A step's `zone` is the node path of the place, `zone_name` is how the tutor says it, and `accepts` is the object `type` that belongs there.

## Then add the words

| Field | Where the student sees it |
|---|---|
| `description`, `image`, `minutes` | The lesson picker |
| `intro` | The tutor's first words |
| step `hint` | The Hint button, and after a wrong try |
| step `why` | When the step is done |
| `learned` | The success screen |
| object `label`, `fact` | On a name card, and under it once it is in place |

Write the `hint` so it helps without giving the answer away, and the `why` as the one thing to remember from the step.

## Options for a step

| Option | What it does |
|---|---|
| `requires` | Ids of earlier steps that must be done first. Steps without it can be done in any order. |
| `optional` | The lesson can finish without it. |
| `pass_through` | The object only has to touch the place, then moves on. Use it for a route (the blood drop through the heart). |
| `decoys` | Other places that look just as likely: `{"node/path": "its name"}`. A drop there is a mistake. |
| `guide` | `false` turns off the glow on the right place, when finding it is the task. |
| `rule` | The name of a fit rule in the lesson's `rules`, for parts that must match (see `scripts/core/fit_rules.gd`). |
| `effects` | What changes when the step is done: `{"node": "path", "tint": "#E5484D"}` or `{"node": "path", "show": true}`. |
| `tutor` | This step's own wording for an event, such as `{"step_done": "Cube sorted."}`. |

## Questions

A step of type `"answer"` asks a question on the quiz panel instead of asking for an object:

```json
{
  "id": "space.planets.quiz_third",
  "title": "Check: the third planet",
  "type": "answer",
  "question": "Which planet is third from the Sun?",
  "choices": ["Venus", "Earth", "Mars"],
  "answer": 1,
  "requires": ["space.planets.place_earth"],
  "hint": "Count out from the Sun.",
  "why": "Earth is third, after Mercury and Venus."
}
```

- `choices` has two to four answers. `answer` is the place of the right one, counting from 0. Don't put it in the same place every time.
- A wrong answer is a mistake (`wrong_answer`), is crossed out, and the tutor says the `hint`. Write the hint so it points at something the student did, not at the answer.
- The right answer shows the `why` and a Next button.
- The scene needs a `Node3D` named `QuizPanel` with `scripts/ui/quiz_panel.gd`.
- Put questions at the end, each requiring the one before, so they come one at a time after the hands-on steps.

## Controls

A control is something the student can switch that isn't scored, such as the heart's pace. In the entry:

```json
"controls": [
  {
    "id": "pace",
    "title": "Heart rate",
    "node": "PaceBar",
    "target": "Heart/Tempo",
    "unit": "beats a minute",
    "options": [
      {"id": "rest", "label": "Resting", "value": 60, "say": "At rest, a healthy heart beats about 60 to 100 times a minute."},
      {"id": "exercise", "label": "Exercising", "value": 130, "say": "The heart beats faster to send the muscles more blood."}
    ]
  }
]
```

In the scene, `node` is a `Node3D` with `scripts/ui/choice_bar.gd` and `target` is anything with `set_value(number)`, such as a `scripts/core/tempo.gd` that lists the scene's `pulse.gd` nodes. The first option is the one in use when the lesson opens. When the student picks another, the target gets its `value` and the tutor says its `say`.

An option can carry a `"note"`, the short line shown beside the title while it is picked; without one the panel shows the value and the unit.

## A model that comes apart

A lesson whose scene has a `scripts/core/exploded_view.gd` can give each part of the model a name and a line about what it does:

```json
"explore": {
  "node": "Heart/Explode",
  "locked": "Put its label on first, then you will see what it does.",
  "parts": {
    "right_atrium": {"name": "Right atrium", "about": "Collects blood from the body.", "after": "biology.heart.label_right_atrium"},
    "aorta": {"name": "Aorta", "about": "The body's biggest artery."}
  }
}
```

A part is named by its node's name in the model, in snake_case. `after` is a step: until it is done the part shows `?` and the `locked` line, so pulling the model apart never gives away an answer the student is still working on. A control opens and closes the view; its `target` is the same node, with values 0 and 1.

## Scoring

`"score": {"start": 100, "per_mistake": 10, "per_hint": 0, "min": 0}`. Leave out what you don't change.

## Check it

```
godot --headless --script res://tools/check_lessons.gd
```

It reads the file, opens each lesson's scene, and prints one line per problem:

```
error    space.planets: zone "Orbits/Third" isn't a SnapZone in res://lessons/space/planets/planets.tscn
warning  space.planets: no intro, so the tutor opens with nothing to say
1 lesson checked: 1 error, 1 warning
```

- A line starting `error    data:` means the entry itself is wrong, and names the field.
- Other errors mean the scene and the entry disagree: a node path that isn't in the scene, a grabbable thing the entry doesn't list, a scene made for a different lesson.
- Warnings are things a student would notice: a step with no hint, a missing picture.

Errors fail the check on a pull request. Warnings don't.

## Mistakes that are easy to make

- **A node path with a typo.** Paths are from the scene's root, like `Heart/Seats/Mitral`, and capital letters matter.
- **Two places that are a choice, under different parents.** All the slots a student picks between must share one parent node. That is how a drop on the wrong one counts as a mistake.
- **A step that waits for a later step.** `requires` can only name steps above it.
- **Renaming an id.** Old saves keep the old id. Add a new step instead.
- **A `{slot}` the tutor can't fill.** The shared sentences in `"messages"` may use `{title}`, `{intro}`, `{step}`, `{hint}`, `{why}`, `{object}`, `{zone}`, `{problem}`, `{missing}`, `{score}`, `{time}` and `{mistakes}`.
