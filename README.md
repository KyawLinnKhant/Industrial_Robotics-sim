# Dobot Magician Pick and Place Simulation

**Author:** Kyaw Linn Khant

![CoppeliaSim](https://img.shields.io/badge/CoppeliaSim-Simulation-444444?style=flat-square)
![Lua](https://img.shields.io/badge/Lua-Scripts-2C2D72?style=flat-square&logo=lua)
![Dobot](https://img.shields.io/badge/Dobot-Magician-444444?style=flat-square)

A colour-sorting workcell in CoppeliaSim. Blocks ride a conveyor past a vision sensor, the conveyor stops when a block is centred, and a Dobot Magician with a suction cup picks it up and stacks it on the red or the green pile. A new block spawns once the previous one is released.

Portfolio page: [kyawlinnkhant.github.io/KyawLinnKhant/project.html?id=dobot-pickplace](https://kyawlinnkhant.github.io/KyawLinnKhant/project.html?id=dobot-pickplace)

---

## Scripts

| File | Attach to | What it does |
|------|-----------|--------------|
| `Sensor.lua` | Vision sensor / conveyor | Checks the centre pixel of the camera image for red or green, stops the conveyor on a match, publishes the colour on the `blockColor` signal, and spawns the next block (a 40 x 80 x 35 mm cuboid in the last colour) when `blockReleased` is set |
| `Dobot.lua` | Dobot Magician | Waits for `blockColor`, runs the pick-and-place sequence, and sets `blockReleased` when done |
| `Dobot SuctionCup.lua` | Suction cup | Standard CoppeliaSim suction-pad script, switched on and off through the `activity` custom data that `Dobot.lua` writes |

## Pick-and-place cycle

```
home ──► wait for blockColor ──► pick-up pose (suction on) ──► lift pose
                                                                   │
 home ◄── blockReleased ◄── suction off ◄── lower ◄── drop pose ◄──┘
```

- **Motion.** Joint-space moves with `sim.moveToConfig`, limited to 22 deg/s velocity, 40 deg/s² acceleration and 80 deg/s³ jerk on all four joints.
- **Sorting.** Red and green blocks each have their own list of drop poses. The script steps through the list for every block of that colour and wraps around when it reaches the end.
- **Conveyors.** `Dobot.lua` raises a signal for the red (`moveConveyorC1`) or green (`moveConveyorC2`) output conveyor on the 5th block of that colour and every 4th block after it. The conveyors' own scripts live in the scene, not in this repo.
- **Safety check.** Before the pick and before the drop, the script checks for a collision between the arm's motors and the suction cup and stops the cycle if one is found.

## Running

1. Open CoppeliaSim (4.x) and build or load a scene with a Dobot Magician named `/Dobot` (motors `/Dobot/motor1` to `motor4`, suction cup `/Dobot/suctionCup_link2`), a vision sensor `/sensor`, a conveyor `/efficientConveyor` and a dummy `/object_position` where blocks spawn.
2. Attach each Lua file as a child script to the matching object.
3. Start the simulation.

The scene file is not included in this repo, only the scripts.
