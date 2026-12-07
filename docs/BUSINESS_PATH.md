# Qikr-AI on the OCS business path

How this demo follows Mr. Mortensen's [OCS Business and/or Education path](https://pages.opencodingsociety.com/capstone/ocs-in-a-kit/business-path/): a 16-week project in four sprints, client reviews every four weeks, and a handoff toward independence.

## Roles

| Role | Who |
|---|---|
| Client, Product Owner and organizational Project Manager | Qikr AI, an ed-tech company that makes AI tutors for schools (a possible OCS partner) |
| OCS instructor (mediator between the client and the students) | Mr. Mortensen |
| Mentor | Yash |
| Scrum team | Aryan (lead), Jake |

## The 16 weeks

The dates come from the course calendar. They're a planning frame, to be confirmed with Mr. Mortensen and Qikr.

| Sprint | Weeks | Dates | Focus | Client Demo and Issues Review |
|---|---|---|---|---|
| 1. Discover | 15 to 18 | Nov 30 to Jan 8 | One mixed reality lesson (`biology.heart`): the lesson engine, the heart, the tutor panel, the quiz, settings and pause | First demo Dec 8 (office hours); review week 18 |
| 2. Model | 19 to 22 | Jan 11 to Feb 5 | With Qikr: which subjects and lessons, how their AI tutor plugs into the tutor interface, and what data to keep | Week 22 |
| 3. Develop | 23 to 26 | Feb 8 to Mar 12 | The agreed lessons and the tutor integration, tested on the Quest | Week 26 |
| 4. Transition | 27 to 30 | Mar 15 to Apr 9 | Docs for adding lessons ([WRITING_A_LESSON.md](WRITING_A_LESSON.md)), the build and install steps, and the handoff | Week 30 (final) |

**Ceremonies**
- **Every four weeks, Client Demo and Issues Review with Qikr:** demo on the headset, review the issues, set priorities.
- **After each review, Retrospective and Sprint Kickoff:** update the issues, prioritize and assign.
- **Every two weeks, OCS instructor checkpoint:** progress, scope, and the questions to take to Qikr.

## Independence

| Stage | Where it is |
|---|---|
| 1. OCS-assisted | **Now.** Students build the demo in the Open-Coding-Society org |
| 2. Organization-enabled | Qikr gets the docs (architecture, writing a lesson, the demo script) and the APK build steps |
| 3. Organization-independent | Qikr controls its own copy of the repository and its build, and adds lessons and connects its tutor itself |

**Operating option: Free (prototype).** Student development and open demo code. No hosting is involved: it's an APK installed on a Quest. Production support is not implied.

## Ownership and the handoff

- **License: needs review.** The business path says OCS-authored prototype code is intended to be MIT, but customer-specific deliverables need their own license review. This demo was built for Qikr, so the license is decided with Mr. Mortensen and Qikr before any LICENSE file is added.
- **Repository and accounts:** the Open-Coding-Society GitHub org for now. At the handoff, Qikr forks it or takes ownership.
- **Docs:** [ARCHITECTURE.md](ARCHITECTURE.md), [WRITING_A_LESSON.md](WRITING_A_LESSON.md), [DEMO.md](DEMO.md), [CREDITS.md](CREDITS.md).
- **Data:** the lesson keeps settings and progress only on the headset. If Qikr's tutor sends student data to its servers, that needs a data protection plan.
- **Building and installing:** the Godot Android export and `adb install`, both in the README.

## Checklist

- [x] The heart lesson merged, with tests on every PR
- [x] Architecture, lesson-writing and demo docs
- [ ] First Demo and Issues Review (Dec 8 office hours)
- [ ] Headset pass (DEMO.md rows 1 to 18) on a Quest 3
- [ ] License decided with Mr. Mortensen and Qikr
- [ ] Sprint 2 scope agreed with Qikr
- [ ] Handoff: Qikr's copy of the repo and the build steps (week 30)
