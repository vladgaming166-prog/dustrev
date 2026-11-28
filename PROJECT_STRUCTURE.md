# DustRev project structure

```
DustRev/
├── project.godot              Main scene, autoloads, Forward+, physics layers
├── export_presets.cfg         Windows Desktop preset, separate .pck
├── build.bat                  Import, validate, export, zip
├── README.md
├── assets/
│   ├── audio/                 Original WAV shots, foley, and music
│   ├── brand/                 Icon, slider, and checkbox art
│   ├── fonts/                 Orbitron, Barlow, OFL.txt
│   ├── shaders/               Motion blur, hurt vignette, sniper scope
│   └── textures/              Procedural PBR maps
├── scenes/
│   ├── boot/boot.tscn         Starts a dedicated server or opens the menu
│   ├── menu/menu_shell.tscn   Main menu, locker, settings, profile, multiplayer
│   ├── maps/dust_arena.tscn
│   ├── maps/neon_facility.tscn
│   ├── dev/validate.tscn      Headless checks used by build.bat
│   └── dev/net_probe.tscn     Two-process lobby and match smoke test
├── scripts/
│   ├── autoload/              Input, settings, profile, audio, scene flow, match state, ENet
│   ├── net/                   Mode rules and the HTTP directory client
│   ├── boot/
│   ├── menu/
│   ├── match/                 Rounds, score, HUD hooks, explosions
│   ├── maps/                  Level kit, both arenas, glass, canisters
│   ├── player/                Movement, camera, weapon rig
│   ├── ai/                    Navigation graph and REVENANT
│   ├── characters/            Skins and the humanoid mesh
│   ├── weapons/               Stats, viewmodel, mesh factory
│   ├── combat/                Health, hurtboxes, hitscan
│   ├── graphics/              Materials, environment, post effects
│   ├── vfx/
│   ├── ui/                    Glass theme, HUD, pause, results, settings
│   └── dev/
├── server/directory.py        HTTP server list, room codes, heartbeats
└── tools/generate_assets.py   Rebuilds textures and audio
```

Autoload order is InputSetup, SettingsManager, ProfileManager, AudioManager, SceneFlow, GameState, NetworkManager.

Physics layers: 1 world, 2 actor body, 3 hurtbox. Weapon rays hit world and hurtboxes, not the actor capsule.

`user://profile.json` stores the callsign, level progress, match stats, and equipped skin and weapons. `user://settings.cfg` stores the settings menu.
