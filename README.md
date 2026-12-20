# Track Rush Kart

A 100% offline 3D endless kart runner for Android (and desktop, for iteration).
Subway Surfers' three-lane dodge loop plus Mario Kart's item boxes, drift boost and
nitro, on hover-karts. No stages, no levels, no menus between runs: you go until you
crash, then you retry in one tap and chase a higher score.

Godot 4.3, GDScript, GL Compatibility renderer. Portrait 720x1280 design resolution.

**Current release: v1.1.0** (`versionName 1.1.0`, `versionCode 2`). Section 9 lists the
v1.1.0 fixes and the Android / headless verification checklist.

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

### v1.1.0 APK verification notes

`export_presets.cfg` holds the Android preset, and `HeadlessTest.gd` checks it against
`project.godot` and `Main.tscn` on every test run. A debug build made from this tree
with that preset has:

| property | value |
|---|---|
| output | `build/track-rush-kart.apk` (48,448,482 bytes) |
| package | `com.trackrush.kart` |
| version | `versionName 1.1.0`, `versionCode 2` |
| Android | minSdk 21, targetSdk / compileSdk 34 |
| ABIs | `arm64-v8a`, `armeabi-v7a` (no x86 / x86_64) |
| permissions | `VIBRATE` only (no `INTERNET`, custom permissions empty) |
| signing | Android debug keystore (debug APK) |
| SHA-256 | `b635998de9ec117d6980d696cc93a3c98ea76036033174683c1df0d6679838fc` |

The same preset is release-clean: `gradle_build/use_gradle_build=false`, APK expansion
off, no custom permissions and no secrets stored in the file. For a store build run
`--export-release "Android" build/track-rush-kart.apk` and configure your release
keystore in the editor or environment only. Never write keys into `export_presets.cfg`.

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
                               obstacle-density curves, HUD safe zones / callout timings,
                               fog and atmosphere, rival rubber-band clamps, camera feel
      ObjectPool.gd            generic node pool (acquire/release, balance stats)
      LockerLogic.gd           pure locker rules: unlock/equip/buy validation, preview
                               loadout (no UI nodes)
    autoload/
      Catalog.gd               wardrobe catalogue: slots, items, prices, achievements
      SaveManager.gd           local JSON save: schema versioning (v3), sanitising,
                               atomic writes, backup fallback, next_unlock() coin gap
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
      Obstacle.gd              5 hazard kinds, built once, moved forever; yellow low
                               gates, cyan overhead gates, red-rimmed tall barriers
      Coin.gd                  spinning coin, magnet pull
      ItemBox.gd               item crate -> four offline power-ups
      RivalManager.gd          3 AI rival karts, overtake bonuses, lane-weave beeps
      Rival.gd                 one rival: clamped rubber-band speed, telegraphed lane
                               weave (overhead blink + ground lane cue), grounded ring
      ChaserDrone.gd           inspector drone: clamped gap, eye/beep warning ramp
      CameraRig.gd             chase cam: speed + boost FOV kick, multiplier FOV
                               breathing + bank boost, near-miss shake / FOV pulse,
                               landing / crash shake, showcase orbit
      KartPreview.gd           locker turntable: binds an Appearance model + spin
      Appearance.gd            builds kart / rider / chaser / rivals from primitives,
                               applies the equipped outfit + character + kart + trail,
                               build_ground_marker() shadow + ring for kart and rivals
      MeshFactory.gd           box / cylinder / sphere / torus / wedge + cached meshes
                               and shared materials, flat ground shadow / ring decals
    ui/
      UI.gd                    code-only UI kit: frosted panels, pills, dark scrim,
                               neon buttons, springs, ignore_mouse()
      MainMenuScreen.gd        title over a translucent showcase backdrop + dark
                               vertical scrim, best score / distance, coins, runs
      HUDScreen.gd             run HUD in safe zones: score, multiplier, coins, power-up
                               badge, pause, one callout banner slot (IGNORE mouse)
      LockerScreen.gd          wardrobe rendering: turntable preview, 4 slots, detail
                               card (rules + validation come from LockerLogic)
      SettingsScreen.gd        music / sfx / haptics / shadows / effects toggles
      SummaryScreen.gd         crash card: score, NEW BEST pill, NEXT UNLOCK coin gap,
                               chips (distance, coins, near miss), retry
      PauseScreen.gd           pause card
      CountdownOverlay.gd      3-2-1-GO inside a dark center-upper pill, IGNORE mouse
      ToastLayer.gd            near miss / overtake ticker below the callout banner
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

One file, written atomically (`.tmp` then verify, previous file copied to `.bak`, then
rename over the real file):

`user://track_rush_kart_save.json` (`SAVE_VERSION = 3`; `_migrate()` upgrades v1 and
v2 saves by filling missing keys, coercing types and clamping values)

```json
{
  "version": 3,
  "profile": { "coins": 0, "best_score": 0, "best_distance": 0.0,
               "total_runs": 0, "total_distance": 0.0, "total_coins": 0,
               "best_coin_run": 0, "best_near_miss_run": 0 },
  "wardrobe": { "unlocked": ["outfit_hoodie", "char_visor", "kart_rail", "trail_sparks"],
                "equipped": { "outfit": "outfit_hoodie", "character": "char_visor",
                              "kart": "kart_rail", "trail": "trail_sparks" } },
  "settings": { "music": true, "sfx": true, "haptics": true, "shadows": true,
                "drift_camera": true, "sensitivity": 1.0,
                "music_volume": 0.0, "sfx_volume": 0.0 },
  "stats":    { "near_misses": 0, "overtakes": 0, "items_used": 0, "crashes": 0,
                "powerups_used": { "magnet": 0, "shield": 0, "emp": 0, "turbo": 0 } },
  "meta":    { "created_at": 0, "last_played": 0, "playtime_sec": 0.0 }
}
```

v1.1.0 adds `profile.best_near_miss_run` and returns `near_misses` +
`best_near_misses` in the run summary. `SaveManager.record_run()` writes and verifies
the save before the summary opens, so BEST SCORE, DISTANCE, COINS and NEAR MISS are
on disk even if Android force-closes the app right after a crash. `next_unlock()`
returns the locked coins item closest to being affordable (gap = price - coins), or
the nearest achievement goal once every coin item is owned.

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
  rubber-banded (far ahead = slower, far behind = faster) with a 6 m deadzone and hard
  clamps `RIVAL_RUBBER_MIN 0.92` .. `RIVAL_RUBBER_MAX 1.10`, so overtakes stay fair in
  both directions. Before a lane change a rival blinks a gold indicator above the kart,
  blinks a gold lane cue on the road in the target lane, and a nearby weave plays a
  short beep. Between the telegraph and the shift the rival holds its current lane for
  0.32 s, and no weave starts while it is within 6 m of the player. Passing one scores
  an overtake bonus. They never physically block the lane (endless runs must be losable
  only by your own mistakes and the drone).
* **Chaser drone:** starts 22 m back. Coins, clean runs and near misses push it
  back; every hit pulls it closer; if the gap closes to 2.6 m you are caught and the
  run ends exactly like a crash. Below 14 m the eye pulses faster and a beep speeds
  up as the gap shrinks. Close rate and gap are clamped.
* **Input feel:** swipe thresholds scale with screen DPI, jumps swiped within 140 ms
  of landing are buffered, lane shifts buffer behind a 70 ms steer lock, and a short
  window after a ramp landing swallows one hazard hit (ramp-exit forgiveness).
* **Camera feel:** speed FOV ramp, boost FOV kick, and multiplier juice: as the score
  multiplier climbs 1.0x -> 5.0x (e.g. 3.8x) the FOV opens slightly and breathes, the
  roll breathes, the bank limit grows and each climb adds a micro-shake. Near misses
  add micro-shake plus a short decaying FOV pulse; absorbed hits and landings shake;
  crashes shake hard.
* **HUD:** score, multiplier, coins, one live power-up badge, nitro meter, pause and
  one callout banner. The top 176 design px are reserved for the score block, coin
  chip, pause button and power badge. The countdown (`3 / 2 / 1 / GO!`) lives inside a
  dark center-upper pill starting at y = 196, strictly below that safe band. Transient
  callouts (power-up names such as `EMP SHOCKWAVE`, the gesture tutorial hint) appear in
  one banner slot (y = 848..~936) between the countdown and the toast ticker
  (y = 954..1044), above the nitro meter (y = 1102..1140). Every decorative node has
  `mouse_filter = IGNORE`. Callouts clear immediately when a run starts or ends.
* **Track readability:** subtle exponential fog in a dark slate / amber palette
  (`Tuning.FOG_DENSITY = 0.0065`, slate background, amber fog scatter). Objects at the
  210 m spawn limit keep ~25% transmission, so the far lane reads as atmosphere instead
  of vanishing into black. Low jump gates are bright yellow with a strong top rail,
  overhead slide gates are cyan with a bright lower lip, and tall barriers / trains are
  dark slabs with red corner rims, red skirts and red top caps. The player kart and
  rivals carry a soft blob shadow plus an accent ring that stay on the road while the
  kart bobs or jumps.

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
godot --headless --path . --quit-after 12000 -- --autotest
```

`HeadlessTest.gd` drives the real game with no window and asserts 168 things:

* Catalog integrity: 30 well-formed entries, one free starter per slot, valid default
  loadout, appearance fallback for junk input
* ObjectPool: acquire/release balance, double-release ignored, node reuse, coin and
  obstacle state reset on recycle, shared mesh/material caching
* Save safety: atomic write (no `.tmp` left, main + backup), JSON round-trip,
  corrupt main -> backup fallback, corrupt main + backup -> defaults, v1 migration
  with negative/typed junk, newer-version save -> defaults, volume settings
* Save round-trip for runs: `record_run` banks coins / near misses / bests, lower
  scores keep the best, `next_unlock()` picks the cheapest locked coins item and
  computes `gap = price - coins`, and a full disk reload (force-close simulation)
  restores BEST SCORE, DISTANCE, COINS and NEAR MISS
* Locker rules: buy + equip, achievement items refusing coins, preview swap, invalid
  selection fallback
* Release guardrails: `project.godot`, `Main.tscn` and `export_presets.cfg` agree on
  version 1.1.0 (code 2), main scene, 720x1280 portrait, GL Compatibility, ETC2/ASTC,
  autoload names / paths / order, package id, output path, ABIs, `VIBRATE` only, no
  network permission, plain APK export (no gradle build / expansion)
* Menu contrast: scrim exists, is layered behind the title / stats / buttons, ignores
  touches, and is darkest behind the mid / bottom content
* Fog + readability: `World/Env` fog enabled with Tuning density / colour / scatter,
  non-black slate background, 20-50% transmission at the spawn limit, yellow low gate
  vs red-rimmed tall barrier palette, player shadow + ring built and the ring stays on
  the road mid-jump
* Rivals: rubber-band deadzone, symmetry, hard clamps and fair range; telegraph
  indicator + ground lane cue exist and blink; lane changes only after the telegraph
  and the cue clears; ground ring stays on the road while bobbing
* HUD safe zones: countdown pill laid out below the top safe band and inside its dark
  pill, never intersecting score / multiplier; callout banner never intersects score,
  multiplier, coins, power badge, nitro or toast ticker; countdown + callout ignore the
  mouse; `clear_callouts` hides at once; tutorial hint uses the banner; power callouts
  use the banner; callouts clear on run end
* Camera juice: multiplier norm spans 1.0x .. MULT_MAX, bank limit grows with the
  multiplier, FOV opens and breathes at 3.8x compared with 1.0x
* Main init: world nodes, coordinator binding, UI screens, node paths, input actions,
  audio buses
* Game feel: mid-air jump buffer firing on landing, ramp-exit forgiveness + i-frames
* Run loop: countdown -> running, distance accrual, pooled spawning, pool/live count
  consistency, bounded node count, pause/resume, crash -> summary with NEW BEST pill
  and NEXT UNLOCK coin-gap readout, high score persistence, force-close reload,
  instant retry, no shield/model leak, drone catch -> summary

Last run on Godot 4.3 stable: `[test] ALL 168 CHECKS PASSED` (exit code 0).

Not verified here: on-device FPS, haptics, touch feel and the rendered pixels. This
build environment has no Android device and no GL context (headless dummy renderer),
so HUD overlap was proven with viewport rects, not with a screen recording. Rendering
quality, fog look, scrim contrast, frame pacing and vibration need one pass on the
phone.

---

## 9. v1.1.0 changes

Fixes driven by the Android screen recording of v1.0.0:

1. **HUD and countdown safe zones** - root UI controls now use
   `set_anchors_and_offsets_preset(PRESET_FULL_RECT)` (v1.0.0 left several overlay roots
   at zero size after `set_anchors_preset`, which is why the countdown and callouts
   landed on the score block). Countdown lives in a dark center-upper pill below the
   top HUD band. Transient callouts use one banner slot with `mouse_filter = IGNORE`
   and clear on run start / run end.
2. **Menu and summary contrast** - the menu backdrop is translucent so the showcase
   kart is visible, with a soft dark vertical scrim behind the title, stats and
   buttons. The summary shows NEW BEST as a gold pill under the score and adds a
   compact `NEXT UNLOCK: <item> · <n> COINS TO GO` readout.
3. **Track readability, fog and silhouettes** - exponential slate / amber fog from
   `Tuning`, lighter road surface and dividers, yellow low gates, cyan overhead gates,
   red-rimmed tall barriers and trains, plus grounded shadow / ring markers under the
   player kart and rivals.
4. **Rivals and camera** - deadzone + clamps on rubber-banding, lane-shift telegraph
   with an overhead blink and a ground lane cue (no weave starts within 6 m of the
   player), fixed overtake detection (before/after sign was sampled after the tick in
   v1.0.0), and multiplier-driven FOV breathing, bank-limit growth, micro-shake and
   near-miss FOV pulse.
5. **Architecture and guardrails** - HUD timings, fog values, camera constants and
   rival clamps all live in `Tuning.gd`; save schema v3 adds `best_near_miss_run`;
   `HeadlessTest.gd` grew from 80 to 168 checks; `project.godot`,
   `export_presets.cfg` and `Tuning.VERSION` are all `1.1.0` (code 2).

### Verification checklist

Headless (run from the project folder with Godot 4.3):

- [x] `--headless --path . --import` finishes with no script errors
- [x] `--headless --path . --quit-after 12000 -- --autotest` -> `ALL 168 CHECKS PASSED`
- [x] Zero HUD overlap: countdown pill and callout banner rects checked against score,
      multiplier, coins, power badge, nitro and toast rects; `mouse_filter = IGNORE`
- [x] Scrim contrast: menu scrim exists, is behind content and darkens the mid / bottom
- [x] Fog readability: fog enabled, density / colour from Tuning, 20-50% transmission at
      the spawn limit, silhouette palette checks
- [x] Save persistence after force-close: reload from disk restores BEST SCORE,
      DISTANCE, COINS and NEAR MISS (both in the save test and after the real run)
- [x] Clean `export_presets.cfg` release builds: preset / project / scene consistency,
      version 1.1.0 (code 2), arm64 + armv7, VIBRATE only, no network permission,
      no gradle build, no expansion
- [x] Debug APK exported and inspected with `aapt dump badging`: package
      `com.trackrush.kart`, versionName `1.1.0`, versionCode `2`, minSdk 21,
      targetSdk 34, arm64-v8a + armeabi-v7a, `VIBRATE` only

On a real Android phone (not done in this build environment - no device attached):

- [ ] Install the APK and boot to the menu; the showcase kart is dimmed behind the
      scrim and `TRACK RUSH KART`, stats and buttons stay readable
- [ ] Start a run: `3 / 2 / 1 / GO!` stays in the center-upper pill and never touches
      the score or multiplier, even at 2.5x-3.8x multiplier
- [ ] Pick up an EMP box and check `EMP SHOCKWAVE` appears in the banner slot, not on
      the score; it disappears when the run ends
- [ ] Watch the far track: lane blocks, low yellow gates, overhead cyan gates, red tall
      barriers / trains and rivals stay readable in fog up to top speed
- [ ] Confirm shadows / rings stay on the road under the kart when jumping and under
      rivals
- [ ] Check rival lane cuts: gold overhead blink + ground lane cue + beep before the
      shift; overtaking still feels fair
- [ ] Crash, force-close the app from recents, relaunch: BEST SCORE, DISTANCE, COINS
      and NEAR MISS are unchanged; the summary shows the NEXT UNLOCK coin gap
- [ ] Build a release APK with your own keystore and confirm it installs and boots

---

## 10. Where to iterate next

* `Tuning.gd` for feel (speed ramp, jump arc, lane switch time, spawn gaps)
* `Catalog.gd` for more cosmetics (add an item dict, it appears in the Locker)
* `Appearance.gd` for silhouette work, `MeshFactory.gd` for new primitives
* `AudioSys.gd` for patterns (each SFX is a small synth recipe, each loop a chord
  progression + drum pattern)
