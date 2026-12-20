# Track Rush Kart

A 100% offline 3D endless kart runner for Android (and desktop, for iteration).
Subway Surfers' three-lane dodge loop plus Mario Kart's item boxes, drift boost and
nitro, on hover-karts. No stages, no levels, no menus between runs: you go until you
crash, then you retry in one tap and chase a higher score.

Godot 4.3, GDScript, GL Compatibility renderer. Portrait 720x1280 design resolution.

There is not one network call, socket, HTTP request, account or store link in this
project. No asset files are shipped either: every mesh, material, sound effect and
music loop is generated in code at runtime.

---

## 1. Run it

Playable build, no editor needed, from this folder:

```bash
godot --path .            # desktop window (405x720), mouse acts as a finger
```

Editor: import `project.godot` in Godot 4.3+, press F5.

Touch controls (device):

| gesture | action |
|---|---|
| swipe left / right | change lane (3 lanes) |
| swipe up | jump (clears low barriers, ramp-launch at speed) |
| swipe down | slide / tuck (fits under overhead bars) |
| hold then release | drift, release fills nitro and gives a boost |
| tap | nitro (when the meter is full) |

Desktop keyboard mirror: arrows or WASD to move, Space nitro, Shift drift, Esc pause.

Android export:

```bash
# Editor: Project > Export > Add Android (Debug/Release) > Export Project
# or CLI once a preset exists:
godot --headless --path . --export-debug "Android" build/track-rush-kart.apk
```

Nothing needs downloading at runtime, so the exported APK is fully offline. Only the
Android export templates (a one-time SDK/editor install) are needed to sign it, in
the build environment, not on the phone.

---

## 2. Project structure

```
track_rush_kart/
  project.godot                portrait, GL Compatibility, 4 autoloads, no plugins
  Main.tscn                    the ONLY scene: one Node with Main.gd
  icon.svg                     generated placeholder icon
  README.md                    this file
  scripts/
    core/
      Main.gd                  builds world + all UI, wires signals, delegates run flow
      RunCoordinator.gd        run states (showcase, countdown, running, pause, crash,
                               summary), frame tick order, autopilot test helper
      Tuning.gd                every gameplay number + track pacing, lane spacing and
                               obstacle-density curves, rival rubber-band, camera feel
      ObjectPool.gd            generic node pool (acquire/release, balance stats)
      LockerLogic.gd           pure locker rules: unlock/equip/buy validation, preview
                               loadout (no UI nodes)
    autoload/
      Catalog.gd               wardrobe catalogue: slots, items, prices, achievements
      SaveManager.gd           local JSON save: schema versioning, sanitising, atomic
                               writes, backup fallback
      GameState.gd             the state machine + run ledger (score, distance, coins)
      AudioSys.gd              procedural SFX + two synth music loops, generated once
                               and cached to user://audio_cache
    audio/
      AudioMix.gd              Music/SFX buses, persisted bus volumes, toggle flags,
                               music crossfade levels (owned by AudioSys)
    player/
      PlayerKart.gd            lane lerp, jump/slide physics, drift, nitro, power-ups,
                               hitbox, crash handling, procedural kart animation
      SwipeInput.gd            touch gesture reader (swipe/tap/hold) + keyboard mirror
    world/
      TrackManager.gd          endless generator: road chunks, hazards, coins, boxes,
                               collision + scoring, difficulty ramp off distance
      Obstacle.gd              5 hazard kinds, built once, moved forever
      Coin.gd                  spinning coin, magnet pull
      ItemBox.gd               item crate -> four offline power-ups
      RivalManager.gd          3 AI rival karts, overtake bonuses, lane-weave beeps
      Rival.gd                 one rival: rubber-banded speed, telegraphed lane weave
      ChaserDrone.gd           inspector drone: clamped gap, eye/beep warning ramp
      CameraRig.gd             chase cam: speed + boost FOV kick, banking tilt,
                               near-miss / landing / crash shake, showcase orbit
      KartPreview.gd           locker turntable: binds an Appearance model + spin
      Appearance.gd            builds kart / rider / chaser / rivals from primitives,
                               applies the equipped outfit + character + kart + trail
      MeshFactory.gd           box / cylinder / sphere / torus / wedge + cached meshes
                               and shared materials
    ui/
      UI.gd                    code-only UI kit: frosted panels, neon buttons, springs
      MainMenuScreen.gd        title, best score, best distance, coins, runs
      HUDScreen.gd             run HUD: score, multiplier, coins, power-up slot, pause
      LockerScreen.gd          wardrobe rendering: turntable preview, 4 slots, detail
                               card (rules + validation come from LockerLogic)
      SettingsScreen.gd        music / sfx / haptics / shadows / effects toggles
      SummaryScreen.gd         crash card: score, NEW BEST, coins earned, retry
      PauseScreen.gd           pause card
      CountdownOverlay.gd      3-2-1-GO
      ToastLayer.gd            near miss / overtake / power-up ticker
    tools/
      HeadlessTest.gd          automated checks, see section 8
```

---

## 3. Core loop and state machine

`GameState` is the single authority. `Main` builds the nodes and wires signals;
`RunCoordinator` reacts to `state_changed` and toggles which screens and systems are
live; nothing else is allowed to invent a state.

```
BOOT -> MENU <-> LOCKER
        | ^     v
        | SETTINGS
        v
   COUNTDOWN -> RUNNING -> PAUSED (resume -> RUNNING)
                   |
                   v
                CRASHING -> SUMMARY --retry--> COUNTDOWN
                              |
                              +---> MENU / LOCKER
```

* `COUNTDOWN` resets the run ledger and the world, then waits 3 seconds while input
  stays locked. No loading, no level card.
* `RUNNING` is the only state that ticks gameplay.
* `CRASHING` is a ~0.9 s settle (camera shake, kart tumble) then `finish_run()`
  banks the score and coins, unlocks achievements and writes the save.
* `SUMMARY` shows the numbers. Retry starts a fresh run immediately.

Run tick order per frame (in `RunCoordinator._tick_running`): kart motion -> kart
animation -> track generation + collision -> rivals -> chaser -> camera -> HUD ->
speed vignette -> autopilot (test only) -> 10 km world rebase.

Difficulty is a pure function of distance, there is no level table:
speed rises `SPEED_START (26) -> SPEED_MAX (72)` m/s over ~6.4 km, obstacle density,
train frequency and required lanes all scale from the same value, and the score
multiplier grows with clean distance and drops when you clip something.

---

## 4. Save / unlock schema

One file, written atomically (`.tmp` then rename, plus a `.bak` copy):

`user://track_rush_kart_save.json` (`SAVE_VERSION = 2`, `_migrate()` upgrades v1 saves)

```json
{
  "version": 2,
  "profile": { "coins": 0, "best_score": 0, "best_distance": 0.0, "runs": 0,
               "total_coins": 0, "total_distance": 0.0 },
  "wardrobe": { "unlocked": ["outfit_rookie", "char_rookie", "kart_rookie", "trail_stock"],
                "equipped": { "outfit": "...", "character": "...",
                              "kart": "...", "trail": "..." } },
  "stats":    { "runs": 0, "crashes": 0, "overtakes": 0, "near_misses": 0,
                "best_distance": 0.0, "best_score": 0, "ramps": 0,
                "powerups": { "magnet": 0, "emp": 0, "shield": 0, "turbo": 0 } },
  "settings": { "music": true, "sfx": true, "haptics": true, "shadows": true,
                "motion_blur": true, "drift_camera": true, "sensitivity": 1.0,
                "music_volume": 0.0, "sfx_volume": 0.0 }
}
```

Unlock rules, all local: each item's `unlock` is one of

* `{"type": "free"}` - the starter item of a slot, owned from the first launch
* `{"type": "coins", "price": 1200}` - bought in the Locker with collected coins
* `{"type": "achievement", "stat": "best_distance", "value": 3000, "label": "..."}` -
  never purchasable; it flips the moment the stat passes the target, checked after
  every run in `SaveManager.check_achievement_unlocks()`

Schema safety: the version is checked on load. v1 saves are migrated and coerced to
the current types; out-of-range numbers are clamped; unknown wardrobe ids are
dropped and free starters re-added; an equipped item that is not owned or not in its
slot falls back to the default. A corrupt or empty save falls back to `.bak`, then to
defaults; a save written by a newer build falls back to safe defaults. A save that
cannot be parsed never blocks play. Writes go to `.tmp`, are read back and verified
as JSON, the previous good save is copied to `.bak`, then the `.tmp` is renamed over
the real file (direct verified write is the fallback if the rename fails).

---

## 5. Wardrobe data model

`Catalog.gd` holds four independent slots. Any combination is legal, so the
cosmetics space is 10 outfits x 8 characters x 6 karts x 6 thrusters = 2880 looks.

| slot | items | what changes visually |
|---|---|---|
| `outfit` | 10 (streetwear hoodies, jackets, retro tracksuit, cyber armor, festive set) | torso/arms/legs block colours, jacket emissive trim |
| `character` | 8 (faces, hair, visors, masks + colourways) | head shape, visor colour, hair plume, skin tone |
| `kart` | 6 (sleek rails, neon frames, heavy cruisers) | chassis width, nose shape, neon underglow, thruster pods |
| `trail` | 6 (sparks, glass ribbon, energy ribbon, dust) | trail colour, emission and particle shape behind the kart |

Each item:

```gdscript
{
  "id": "kart_neon",
  "slot": 2, "slot_key": "kart", "name": "NEON FRAME",
  "style": "rail",
  "main": "1B2A4A", "second": "38E8FF",       # colours used by Appearance.gd
  "unlock": {"type": "coins", "price": 4200}
}
```

`Appearance.build_kart(app, with_rider, with_trail)` is the single consumer. The
menu turntable, the locker preview and the racing kart all call it with
`SaveManager.appearance()`, so what the locker shows is exactly what you race.

Purchases: `SaveManager.buy_item(id)` returns `"ok" | "owned" | "poor" | "goal"`;
`equip(id)` only succeeds for an owned item. Coins come only from runs.

---

## 6. Gameplay systems

* **Power-ups (offline, from item boxes):** Magnet Shell (pulls coins for 8 s),
  EMP Shockwave (pushes rivals and the drone back, dims their lights), Shield Bubble
  (absorbs exactly one crash), Hover Turbo (speed burst, score multiplier up).
* **Drift boost:** hold then release. Boost length scales with how long the drift
  lasted; fills nitro.
* **Rivals:** three karts weaving ahead of you around your speed. Speed is
  rubber-banded (far ahead = slower, far behind = faster) and clamped. Before a lane
  change a rival blinks a gold indicator above the kart and a nearby weave plays a
  short beep. Passing one scores an overtake bonus. They never physically block the
  lane (endless runs must be losable only by your own mistakes and the drone).
* **Chaser drone:** starts 22 m back. Coins, clean runs and near misses push it
  back; every hit pulls it closer; if the gap closes to 2.6 m you are caught and the
  run ends exactly like a crash. Below 14 m the eye pulses faster and a beep speeds
  up as the gap shrinks. Close rate and gap are clamped.
* **Input feel:** swipe thresholds scale with screen DPI, jumps swiped within 140 ms
  of landing are buffered, lane shifts buffer behind a 70 ms steer lock, and a short
  window after a ramp landing swallows one hazard hit (ramp-exit forgiveness).
* **Camera feel:** speed FOV ramp, extra boost FOV kick, banking roll into lane
  changes, and micro-shake on near misses, absorbed hits and landings.
* **HUD:** score, multiplier, coins, one live power-up badge, nitro meter, pause.
  Nothing else.

---

## 7. Performance notes

* Object pooling everywhere: `TrackManager` spawns hazards, coins, boxes and road
  chunks from `ObjectPool` and never instantiates or destroys during a run.
* Materials are cached by colour+emission and meshes are cached per shape + size +
  material, so repeated boxes, coins, road pieces and hazards share one Mesh and one
  `StandardMaterial3D`. Caches are released when the scene exits.
* Pooled coins, boxes and hazards reset tweens, timers, spin/bob, rotation, scale and
  collision flags on release/acquire; the player reuses one shield bubble and swaps
  its Appearance model cleanly on every run setup.
* Distant road chunks and hazards beyond 210 m are culled by the generator, and
  everything behind 24 m is recycled.
* World coordinates are rebased every 10 km so hour-long runs keep float precision.
* Dynamic shadows come from one directional light and can be turned off in Settings
  for weaker phones; baked-look ambient light makes the tunnel read even without it.
* All numbers live in `Tuning.gd`. If a device drops frames, lower `SPEED_MAX`
  spawn density or turn shadows off before touching anything else.
* Audio is generated once, then cached to `user://audio_cache` so later launches
  skip the synth pass.

---

## 8. Headless test (what was actually verified)

```bash
godot --headless --path . --quit-after 4000 -- --autotest
```

`HeadlessTest.gd` drives the real game with no window and asserts 80 things:

* Catalog integrity: 30 well-formed entries, one free starter per slot, valid default
  loadout, appearance fallback for junk input
* ObjectPool: acquire/release balance, double-release ignored, node reuse, coin and
  obstacle state reset on recycle, shared mesh/material caching
* Save safety: atomic write (no `.tmp` left, main + backup), JSON round-trip,
  corrupt main -> backup fallback, corrupt main + backup -> defaults, v1 migration
  with negative/typed junk, newer-version save -> defaults, volume settings
* Locker rules: buy + equip, achievement items refusing coins, preview swap, invalid
  selection fallback
* Main init: world nodes, coordinator binding, UI screens, node paths, input actions,
  audio buses
* Game feel: mid-air jump buffer firing on landing, ramp-exit forgiveness + i-frames
* Run loop: countdown -> running, distance accrual, pooled spawning, pool/live count
  consistency, bounded node count, pause/resume, crash -> summary, high score
  persistence, instant retry, no shield/model leak, drone catch -> summary

Last run on Godot 4.3 stable: `[test] ALL 80 CHECKS PASSED`.

Not verified here: on-device FPS, haptics and touch feel. This build environment
has no Android device and no GL context (headless dummy renderer), so rendering
quality, frame pacing and vibration need one pass on the phone.

---

## 9. Where to iterate next

* `Tuning.gd` for feel (speed ramp, jump arc, lane switch time, spawn gaps)
* `Catalog.gd` for more cosmetics (add an item dict, it appears in the Locker)
* `Appearance.gd` for silhouette work, `MeshFactory.gd` for new primitives
* `AudioSys.gd` for patterns (each SFX is a small synth recipe, each loop a chord
  progression + drum pattern)
