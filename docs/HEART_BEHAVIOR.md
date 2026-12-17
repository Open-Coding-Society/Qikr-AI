# Heart behavior spec

What the heart in the lesson does and when, so the animation, the model and the words agree. The numbers here are the ones in `tools/make_heart_scene.gd` (the `CYCLE` tracks). Anything marked **unverified** was not found stated in a source we could open; it is standard teaching but treat it as such.

## 1. The route blood takes

Blood moves one way, in this order [1][4][5]:

1. Body → **superior vena cava** and **inferior vena cava** (and the coronary sinus, from the heart's own muscle) → **right atrium**
2. → **tricuspid valve** (3 cusps) → **right ventricle**
3. → **pulmonary valve** (3 cusps) → **pulmonary trunk** → **left and right pulmonary arteries** → lungs
4. Lungs → **four pulmonary veins** (two from each lung; the side split is **unverified** in our sources) → **left atrium**
5. → **mitral valve** (2 cusps) → **left ventricle**
6. → **aortic valve** (3 cusps) → **aorta** (ascending, arch, descending) → body

The two sides are separate: the septum lets no blood across. Both ventricles push out the same amount each beat, on average [1].

## 2. Colors

| Oxygen-poor (drawn blue) | Oxygen-rich (drawn red) |
|---|---|
| venae cavae, coronary sinus, right atrium, right ventricle, pulmonary trunk, pulmonary arteries | pulmonary veins, left atrium, left ventricle, aorta |

- The pulmonary arteries are the only arteries with oxygen-poor blood; the pulmonary veins the only veins with oxygen-rich blood [1].
- The change from blue to red happens in the lungs, nowhere else.
- Blue is a drawing convention (**unverified** as a sourced convention). Real oxygen-poor blood is dark red, not blue [6]. The lesson says "drawn blue".

## 3. One beat, at 72 beats a minute

One beat takes 60 / 72 = 0.833 s. The phases, as a fraction of the beat [2][3]; seconds are the fraction times 0.833:

| # | Phase | From | To | Seconds | Atria | Ventricles | Tricuspid and mitral | Pulmonary and aortic |
|---|---|---|---|---|---|---|---|---|
| 1 | Atrial systole (OpenStax gives about 0.1 s; the 0.14 share is from [3]) | 0.00 | 0.14 | 0.12 | squeeze | relaxed, topping up | open | closed |
| 2 | Isovolumetric contraction | 0.14 | 0.20 | 0.05 | relaxing | squeezing, same volume | **closed** | **closed** |
| 3 | Ejection (fast, then slower) | 0.20 | 0.48 | 0.23 | relaxed, filling | squeezing, emptying | closed | **open** |
| 4 | Isovolumetric relaxation | 0.48 | 0.56 | 0.07 | filling | relaxing, same volume | **closed** | **closed** |
| 5 | Filling (fast, then slow) | 0.56 | 1.00 | 0.37 | filling, passing blood down | relaxed, filling | **open** | closed |

- Both atria squeeze together, then both ventricles together. (Standard teaching; our source describes the signal's spread, not the words "together": **unverified** as a quote.) The pause between them is the AV node's delay, about 0.1 s [7].
- Ventricular systole is phases 2 and 3 (about 0.27 to 0.28 s); diastole is the rest [2].
- About 70 to 80% of ventricular filling is passive, in phase 5. The atria's squeeze adds the last 20 to 30% [2].
- How phase 5 splits into fast filling and slow filling is **unverified**; the animation uses the first third as fast.
- At a faster rate (the lesson's "Exercising", 130) the whole table is run faster in the same proportions. A real heart shortens diastole more than systole; the lesson does not show that (**simplification**).

## 4. Valves

- Pressure alone opens and shuts every valve. Nothing pulls a valve open [1][2].
- **Tricuspid and mitral** open when the atrium's pressure is above the ventricle's, and shut when the ventricle's pressure rises above the atrium's. Their cusps swing **down into the ventricle**. Chordae tendineae tie the cusps to papillary muscles (3 on the right, 2 on the left), which tighten as the ventricle squeezes so the cusps can't flip up into the atrium [1].
- **Pulmonary and aortic** open when the ventricle's pressure is above the artery's, and shut when blood starts to fall back and fills their pocket-shaped cusps. Their cusps swing **up into the artery**. They have no chordae and no papillary muscles [1].
- The two pairs are never open at the same time. In phases 2 and 4 all four are shut.
- Sounds: "lub" (S1) is the tricuspid and mitral shutting at the start of phase 2. "Dub" (S2) is the aortic and pulmonary shutting at the start of phase 4 [2].

## 5. Where blood moves in each phase

| Stretch | Moves during | Still during |
|---|---|---|
| Veins into the atria (venae cavae → right atrium, pulmonary veins → left atrium) | the whole beat, a little less while the atria squeeze | never fully |
| Atrium → ventricle through the tricuspid or mitral | phase 5 (most, fastest at its start) and phase 1 (the atria's push) | phases 2, 3, 4 |
| Ventricle → artery through the pulmonary or aortic | phase 3 (fastest at its start) | phases 1, 2, 4, 5 |
| Coronary arteries (from just above the aortic valve) | mostly diastole (phases 4, 5, 1) [1] | never fully: reduced in phases 2 and 3, lowest in phase 2 when the wall is tightest (the phase 2 detail is **unverified**) |

Blood never goes backward through a healthy valve. The lesson's leaky mitral valve is the one exception, shown as arrows going up from the left ventricle into the left atrium during phases 2 and 3.

## 6. How the walls move

- Atria: a small squeeze. Ventricles: a big one; the wall thickens and the space inside shrinks [8].
- The left ventricle's wall is much thicker than the right's, because it pushes blood around the whole body [1].
- The ventricle also shortens (base pulled toward the apex, **unverified** as a quote) and wrings: seen from the apex, the apex turns counterclockwise while the base turns clockwise, and it unwinds as it relaxes [8][9]. The placeholder shows the squeeze only; the twist is asked of the real model.
- A relaxed ventricle is at its fullest at the end of phase 1; it never empties fully (about 50 to 60 mL of roughly 130 mL stays in) [2]. The animation's "fully squeezed" is therefore a modest shrink, not a collapse.

## 7. Where the parts sit

- In a person the right side faces mostly forward and the left side mostly back; the apex points down and to the person's left [1]. The lesson shows the heart from the front, opened like a textbook drawing: the heart's right on the viewer's left.
- Atria above, ventricles below. The interatrial septum is thin; the interventricular septum is thick [1].
- The tricuspid sits between the right atrium and right ventricle; the mitral between the left atrium and left ventricle; the pulmonary valve at the foot of the pulmonary trunk; the aortic valve at the foot of the aorta [1].
- The left and right coronary arteries leave the aorta just above the aortic valve. The heart's veins drain to the coronary sinus, which empties into the right atrium [1].

## 8. The animation's tracks

Each track is a number from 0 to 1 over one beat (0.00 to 1.00), eased between the points:

| Track | Points (time: value) | Meaning |
|---|---|---|
| `atria` | 0.00: 0, 0.09: 1, 0.20: 0, 1.00: 0 | how squeezed the atria are |
| `ventricles` | 0.00: 0.23, 0.14: 0, 0.20: 0.06, 0.32: 0.7, 0.48: 1, 0.56: 0.94, 0.71: 0.42, 0.85: 0.28, 1.00: 0.23 | how squeezed (emptied) the ventricles are |
| `av_valves` | 0.00: 1, 0.11: 1, 0.14: 0, 0.56: 0, 0.60: 1, 1.00: 1 | tricuspid and mitral, 1 is open |
| `outflow_valves` | 0.00: 0, 0.20: 0, 0.23: 1, 0.45: 1, 0.48: 0, 1.00: 0 | pulmonary and aortic, 1 is open |
| `filling` | 0.00: 0.15, 0.06: 0.6, 0.13: 0, 0.56: 0, 0.62: 1, 0.71: 0.5, 0.85: 0.18, 1.00: 0.15 | blood moving atrium → ventricle |
| `ejection` | 0.00: 0, 0.20: 0, 0.26: 1, 0.40: 0.45, 0.48: 0, 1.00: 0 | blood moving ventricle → artery |
| `return` | 0.00: 0.6, 0.07: 0.4, 0.20: 0.7, 0.48: 1, 0.62: 0.9, 1.00: 0.6 | blood moving veins → atria |

The small values of `ventricles` in phases 2 and 4 (0.06 and the drop from 1 to 0.94) stand for the wall tensing and letting go with no change in volume; they are there so the eye sees the ventricle start before the outflow valves open. Of the filling, 0.94 down to 0.23 happens in phase 5 (about three quarters) and 0.23 down to 0 in phase 1 (the atria's push), which matches section 3. `return` is simplified: real inflow from the veins also has a second, smaller peak just after the tricuspid and mitral open.

The spec was checked once by an independent reviewer; the five errors it found (the filling split, filling rising before the atria squeeze, vein inflow rising during the atria's squeeze, the tricuspid and mitral still part open in phase 2, and coronary timing) are corrected above.

## Sources

1. OpenStax, *Anatomy and Physiology 2e*, 19.1 Heart Anatomy. https://openstax.org/books/anatomy-and-physiology-2e/pages/19-1-heart-anatomy
2. OpenStax, *Anatomy and Physiology 2e*, 19.3 Cardiac Cycle. https://openstax.org/books/anatomy-and-physiology-2e/pages/19-3-cardiac-cycle
3. UTMB Pediatric Cardiology core curriculum, the cardiac cycle (phase lengths as a share of the beat). https://utmb.edu/pedi_ed/CoreV2/Cardiology/cardiologyV2/cardiologyV22.html
4. NHLBI, How Blood Flows through the Heart. https://www.nhlbi.nih.gov/health/heart/blood-flow
5. OpenStax, *Anatomy and Physiology 2e*, 20.5 Circulatory Pathways. https://openstax.org/books/anatomy-and-physiology-2e/pages/20-5-circulatory-pathways
6. Cleveland Clinic, What Color Is Blood? https://health.clevelandclinic.org/what-color-is-blood
7. OpenStax, *Anatomy and Physiology 2e*, 19.2 Cardiac Muscle and Electrical Activity. https://openstax.org/books/anatomy-and-physiology-2e/pages/19-2-cardiac-muscle-and-electrical-activity
8. Sengupta et al., left ventricular twist mechanics (review). https://pmc.ncbi.nlm.nih.gov/articles/PMC3461493
9. Review of left ventricular rotation and twist. https://pmc.ncbi.nlm.nih.gov/articles/PMC3781904

StatPearls (NCBI Bookshelf) and the American Heart Association pages could not be opened when this was written, so nothing here rests on them.
