# Sideways

A side-scrolling platformer for iPhone and iPad, built with SpriteKit. You play a dog on a trip across town: the suburbs first, then the park, then downtown.

## Run it

1. Open `Sideways.xcodeproj` in Xcode 16 or newer.
2. Select the **Sideways** target, open **Signing & Capabilities**, and pick your team.
3. Choose an iPhone or iPad (a real device or a Simulator) and press **Run**.

## Controls

- **Left side of the screen:** steer. Slide your thumb between the ◀︎ and ▶︎ buttons to change direction.
- **Right side of the screen:** jump. Hold for a higher jump, tap for a short hop.
- **Keyboard (Simulator or iPad keyboard):** arrow keys or A/D to run, Space, W or Up to jump.

## Where things live

| File | What it does |
| --- | --- |
| `Sideways/GameScene.swift` | The level, camera, collectibles, hazards, and the finish |
| `Sideways/Dog.swift` | The dog: movement physics, jump feel, and procedural animation. Tuning numbers are at the top |
| `Sideways/Level.swift` | Levels drawn as text. Edit the strings to change a level |
| `Sideways/Background.swift` | Parallax scenery (clouds, hills, houses) |
| `Sideways/TouchControls.swift` | On-screen buttons |

### Level key

```
.  sky      #  ground      =  floating ledge
b  bone     ^  thorny bush S  start            D  doghouse (finish)
```

## Status

Step 1 prototype: placeholder shapes for all art. Real artwork, more worlds, and sound come next.
