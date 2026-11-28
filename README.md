# DustRev

DustRev is a first-person 1v1 arena shooter built in Godot 4.7 with GDScript. You pick a callsign, equip an operator and two weapons, then fight an AI opponent or a friend on the same network. The first fighter to 10 eliminations wins. If the timer runs out with the score tied, the next elimination decides it.

The game is playable offline. Multiplayer does not require a dedicated server on a LAN.

## Play

1. Install [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/).
2. Open this folder in the Godot editor, or run the project with the Godot executable.
3. On the first launch, choose a username of 3–16 characters. Letters, numbers, `_`, and `-` are allowed. It is saved under the Godot user directory and is not asked for again.
4. Use **PLAY** to start a match.

### Controls

| Input | Action |
| --- | --- |
| W A S D | Move |
| Mouse | Look |
| Space | Jump |
| Shift | Sprint |
| Ctrl | Crouch |
| Left click | Shoot |
| Right click | Aim |
| R | Reload |
| 1 and 2 | Switch weapons |
| V | Inspect weapon |
| Esc | Pause |

Health is 100. Headshots use a separate hit volume and a per-weapon multiplier. The Longbow kills with one headshot inside its damage range. The Breach shotgun fires 8 pellets. Empty magazines reload automatically, and the Breach reloads one shell at a time.

### AI

**PLAY** starts a match against REVENANT. Difficulty changes reaction time, aim, strafing, dodging, and the bot's loadout:

- **EASY** — pistol, slow to react
- **NORMAL** — rifle and pistol
- **HARD** — rifle and shotgun, uses cover when hurt
- **INSANE** — sniper and SMG, tight tracking

The bot walks the arena, keeps a preferred range, strafes, reloads behind cover, and dodges after it hears a shot. It does not stand still and fire.

### Arenas

- **Dust Arena** — industrial yard, containers, a raised platform with two ramps, and explosive canisters.
- **Neon Facility** — enclosed metal hall, glass panels, side balconies, and green light.

Both maps have collision, two spawn sides, and a navigation graph built when the match loads.

## Locker, profile, and settings

**LOCKER** shows a 3D operator you can drag to inspect. Equipped skins and weapons are saved. Slot **1** is the primary weapon and slot **2** is the secondary. The five weapons are the MK-II rifle, Longbow sniper, Viper pistol, Ripple SMG, and Breach shotgun. Each has its own model, rate of fire, recoil, reload, muzzle flash, impact, casing, and shot sound.

**PROFILE** shows username, level, XP, matches, wins, losses, kills, deaths, K/D, and playtime. Match results are written when a round ends. Leaving from the pause menu records a loss.

**SETTINGS** covers graphics presets, resolution, window mode, VSync, FPS limit, shadows, textures, anti-aliasing, bloom, motion blur, ambient occlusion, screen-space reflections, volumetric fog, render scale, mouse sensitivity, field of view from 60 to 120, crosshair, camera shake, head bob, and master, music, SFX, and weapon volume. Values are stored in `user://settings.cfg` and applied again on the next launch. Motion blur defaults to off. Depth of field is used on the menu camera only.

If Forward+ does not start on a GPU, launch with:

```
godot --path . --rendering-method gl_compatibility
```

## Multiplayer

**HOST MATCH** opens a real ENet listen server on UDP port 7777 and shows a 6-character room code plus this machine's LAN addresses. **JOIN MATCH** connects with an IP, port, and that code. When the second player is accepted, both clients load the selected arena.

The host resolves hits. Each client sends its position and its shot directions. The host rejects shots that fire faster than the weapon, come from the wrong weapon, or originate too far from the last known position. Health, score, respawns, broken glass, and exploded canisters are sent by the host. A player who drops can reconnect with the same username within 25 seconds and return with their score.

This is LAN multiplayer. It is not a simulated lobby. For a match across the internet, one of these has to be true:

- The host forwards UDP 7777 to the machine running DustRev, and the friend joins the public IP with the room code.
- Or someone starts a dedicated server and both players join it:

```
DustRev.exe -- --server --port 7777 --map dust --code ABC123
```

`--map` is `dust` or `neon`. `--code` must be 6 characters from the room-code alphabet. The dedicated process is an authority only. It does not spawn a local player. Two clients join that IP and port. If no server is running, the AI match still works.

## Windows build

`build.bat` checks that Godot 4 is on `PATH`, checks that the matching export templates are installed, imports the project, runs `res://scenes/dev/validate.tscn`, exports the Windows release, and writes:

- `dist/DustRev.exe`
- `dist/DustRev.pck`
- `dist/DustRev-Windows.zip`

The repository does not contain a prebuilt executable. Export templates are large and are installed separately. For Godot 4.7.2 they belong in:

```
%APPDATA%\Godot\export_templates\4.7.2.stable\
```

Download `Godot_v4.7.2-stable_export_templates.tpz` from the Godot 4.7.2 release, rename it to `.zip`, and extract it into that folder. `windows_release_x86_64.exe` must be present before `build.bat` will export.

The pack file is separate from the executable (`binary_format/embed_pck` is off), so the zip is the portable copy. Run `DustRev.exe` from the same folder as `DustRev.pck`.

## Assets

Textures, weapon sounds, footsteps, impacts, UI sounds, and both music loops are original and generated by `tools/generate_assets.py`. Operator and weapon meshes are built in code from boxes and cylinders. No commercial asset packs are included.

Orbitron and Barlow are under the SIL Open Font License 1.1. The license and copyright lines are in `assets/fonts/OFL.txt`.

## Project layout

See `PROJECT_STRUCTURE.md`.
