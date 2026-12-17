# Hidden Ones: Sand People

Godot 4.8 vertical slice of **Hidden Ones G06 — Sand People**, a top-down desert stealth survival game for iOS (iPhone/iPad).

You are a surveyor crossing five nights of dunes. Each night has three zones. Collect three survey cores, reach the teal extraction beacon, and get out before the sand people hear you.

## Run locally

Requires Godot 4.8 (standard build). Open the folder in Godot or run headless:

```bash
godot --headless --path . --import
godot --headless --path . -s res://tests/test_rules.gd
godot --headless --fixed-fps 60 --path . -s res://tests/test_playthrough.gd -- --capture
```

Screenshots (needs Xvfb on Linux):

```bash
xvfb-run -a -s "-screen 0 720x1280x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy -s res://scripts/capture_shots.gd -- --capture
DEADMOND=1 SANDPEOPLE_SHOT_DIR=$PWD/shots-tall xvfb-run -a -s "-screen 0 1320x2868x24" godot --path . --resolution 1320x2868 --rendering-driver opengl3 --audio-driver Dummy -s res://scripts/capture_shots.gd -- --capture
SANDPEOPLE_SHOT_DIR=$PWD/shots-ipad xvfb-run -a -s "-screen 0 2100x2800x24" godot --path . --resolution 2064x2752 --rendering-driver opengl3 --audio-driver Dummy -s res://scripts/capture_shots.gd -- --capture
python3 tools/make_store_shots.py shots-tall shots-ipad store/shots
```

## How to play

- **Drag anywhere** on the dunes to move (WASD/arrows also work). Small drags creep quietly; full drags ring out.
- **LAMP**: reveals the ground and earns your way, but drains battery and extends sandman sight.
- **VISOR**: heat vision — sandmen become hollow outlines with their hearing circles; drains battery.
- **SALT**: drops a quiet cloud that suppresses noise, loses hunters and slows them inside it.
- **WATER** drains over time and faster while rushing; when empty you stagger.
- Gather **3 cores**, touch the beacon. Caught → night restarts with reduced supplies. Five nights total; from Night 4 the sandmen remember your route.

## Project layout

- `scripts/sand_data.gd` — tuning, night/zone content, palettes, night learning profile.
- `scripts/field_state.gd` — deterministic rules: movement, noise, resources, salt, cores, beacon, sandman AI, night/zone progression.
- `scripts/meta_state.gd` — JSON save v1: progress, stats, comfort settings.
- `scripts/main.gd` — scene shell: HUD, overlays, buttons, touch joystick, audio.
- `scripts/field_view.gd` — procedural pixel-art rendering (dunes, heat vision, lamp, clouds, characters).
- `scripts/hud_meter.gd` — custom meter widget.
- `scripts/capture_shots.gd` — deterministic screenshot lane.
- `tests/test_rules.gd` — 346 checks. `tests/test_playthrough.gd` — 208 checks driving the real scene.
- `tools/gen_assets.py` — icon + audio generator. `tools/make_store_shots.py` — store canvases.
- `index.html`, `privacy.html`, `support.html` — GitHub Pages site.

## iOS export

`export_presets.cfg` is configured for Godot 4.8 iOS: bundle `com.lixing.hiddenones.sandpeople`, team `98KA35Y747`, min iOS 16.0, arm64, export project only. Signing/archive/upload reuses the `xcode-27` archive workflow pattern used for Dead Mound.

## Design & scope

See [GDD.md](GDD.md). M0 delivered the full playable vertical slice (5 nights × 3 zones, all systems, tests, CI, store screenshots). M1 platform is complete: App Store Connect record 6848532520, metadata, $2.99 price, 174-region supply (mainland China excluded), App Privacy (No Data Collected), 12 screenshots, signed build 1 (`b134abee-c26f-441c-a438-4c19011e42ae`, VALID), internal TestFlight, and version 1.0 submitted for review on 2026-12-17 (`WAITING_FOR_REVIEW`, submission `89967161-73c8-4c40-85c1-f3ba36892ce3`).
