# Training Range

Training Range is the Godot project's starting scene. Run the project, open `examples/fps_range.tscn`, or launch the standalone Windows executable in `build/export`. Keep its PCK and DLL alongside the executable.

| Control | Action |
| --- | --- |
| WASD | Move |
| Shift | Sprint |
| Mouse and left click | Aim and fire |
| R | Reload |
| Esc | Pause, resume, or open the difficulty selector |
| 1 through 4 | Start a new round on Recruit, Regular, Hardened, or Veteran |
| Enter | Restart after a win or loss |

The default range has two enemy operatives. Use the central wall and side cover to break their line of sight. Reaching zero health ends the round. Defeating both opponents clears it. Changing difficulty starts a fresh round. Launch with `-- --squad` for the six-enemy variant.

The bot logic in `gsc/arena/brain.gsc` handles patrol, chase and searching the last seen position. `gsc/arena/combat.gsc` reads the VM-local `training_difficulty` setting and configures sight, reaction time, shot cadence, accuracy, speed and damage. Both scripts run in the native GSC VM. Godot supplies collision geometry, sight rays, route following and damage application.

The default scene and Windows export use the original procedural carbine and armored characters in `examples/fps_models.gd`. The first-person view shows the carbine with an open sight and gloved forearms. A separate player body exists for world representation. The Service Yard presentation adds procedural concrete, daylight, marked lanes and maintenance buildings. The playable cover and navigation use the existing layout. Movement, recoil, muzzle flash and reload are procedural animations. The editor's `-- --local-assets` option only applies to authorized local assets. The runtime falls back when an optional model has invalid transforms. The export excludes the optional asset directory.
