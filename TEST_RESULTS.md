# Test results

Verified with Godot 4.8.stable Steam, matching Windows x64 export templates, Windows MinGW GCC 16.2.0, Python 3.13.11, Git 2.47.1 and project-local SCons 4.10.1.

| Verification | Result |
| --- | --- |
| Windows x64 debug and release SCons builds | Both DLLs built |
| `run_tests.bat` native test executable | Passed language and core native functions, including VM-local dvars, cyclic structs and arrays, assertions and vector helpers. Existing switch, foreach, events, lifecycle and execution limit tests also passed. |
| `run_tests.bat` Godot integration smoke | Passed. Native GSC returned 36, then an event changed the score to 42. The test exercised Node3D entity registration and destruction and inspected suspended threads. |
| Independent T6 PC compiler | gsc-tool 1.6.2 accepted the authored score demo scripts and both patrol and combat GSC files |
| Bot Arena smoke test | GSC changed from chase to last-seen search, then returned to patrol. The Godot agent followed the chase goal and walked a detour around the center wall. |
| Training Range smoke test | A wall stopped a player shot, the two Recruit bots returned fire and were defeated, reloading transferred ammo, and all four difficulty settings changed bot movement speed. |
| `tools/export_test.ps1` | Windows release executable loaded both GSC files from its PCK and passed the Training Range smoke test. |
| Custom fixture compatibility scan | 2 discovered, 2 compiled, 2 linked |
| Bot Arena and Training Range compatibility scan | 2 discovered, 2 compiled, 2 linked |
| Bot Warfare compatibility scan | 2 discovered, 2 compiled, 0 linked. The scanner returned its expected incompatibility exit code. |
| BO2 official bot scripts scan (`gsc/original/bo2_bots/decompiled`) | 11 discovered, 11 compiled (0 compile errors after adding `#"..."` / `&"..."` literals, 18 BO2 math/vector/conversion natives, entity-method native linking, and 27 BO2 entity/bot host built-ins tested in `bo2_natives` and `bo2_entity_natives`), 0 linked (remaining gametype/engine host APIs open). |
| Nuketown dusk scene (`sunset/play.tscn`) | 6 `T6Runtime`-driven BO2 bots with 3D NavMesh, cover retreat, `scr_help_dist` callouts, physical spread raycasts, frag grenades, melee, and 4-way animations ran headlessly for 90 frames with exit code 0 and zero errors. |
| Combined mod and local dependency scan | 29 discovered, 24 compiled, 0 linked. The scanner read both roots in place. |
| Windows rebuild with Godot open | The new content-addressed debug DLL published without replacing the DLL held open by the editor. |
| Export boundary | The release passed the range smoke test with exactly two Recruit opponents and the original fallback models. The export log contains no paths under either local assets or original reference scripts. |

The T6 compiler comparison validates source acceptance. Reference VM behavioral comparison remains open. The native and packaged scene assertions ran headlessly. Both the overhead arena and first-person range were rendered with Godot's Forward+ D3D12 renderer.

## Native scheduler benchmark

One run of `build/t6_tests.exe --benchmark` with 120 explicit cooperative yields per thread, the default scheduler budget and no Godot rendering or game simulation.

| Initial threads | Scheduler ticks | Wall time (ms) | CPU clock (ms) | Slowest tick (ms) | Process peak working set (KiB) |
| --- | --- | --- | --- | --- | --- |
| 100 | 121 | 4.98 | 4 | 0.272 | 4,732 |
| 500 | 121 | 22.80 | 23 | 0.582 | 5,060 |
| 1,000 | 135 | 49.36 | 48 | 0.741 | 5,516 |

Peak working set is for the whole test process and is cumulative across scenarios. These numbers characterize a synthetic scheduler workload.

## 2026-12-15 local regression

Godot 4.8 Steam loaded the existing debug GDExtension. tests/fixture_trace.gd passed all four score checks (36, 36, 36, 42) at delta seconds 0, 0, 0.125, 0. tests/godot_smoke.gd passed including entity lifecycle. These expectations come from gsc/custom and the existing smoke test. No original-engine comparison was run.

## 2026-12-15 requested gameplay and presentation fixes

- Corrected the shared sunset bot VM clock to advance once per physics frame rather than by bot count on each round-robin turn. Recruit reaction window is now 1300–1750 ms, Regular 700–950 ms, Hardened 500–800 ms; Veteran remains 40–70 ms.
- Corrected Honey Badger magazine/reload-part translation offsets and added neutral-pose reset tracks for interrupted/completed reloads.
- Restored the missing Z channel in packed Honey Badger and Magpul sight normal maps in both viewmodel and world model. Original albedo textures remain intact.
- Replaced the red-tinted generic damage image with the existing MW2 blood splatter texture, preserving its colors and smoothing recovery fades.
- `tests/requested_changes.gd` passed: all four reaction windows prevent immediate fire and allow firing after their deadline; magazine returns to rest after both reload clips. Sunset gameplay ran headlessly for 120 frames without logged errors. Forward+ D3D12 render with Honey Badger and MW2 overlay was inspected (`build/requested-changes-preview.png`).
- Editor reimport completed; it still logged two zero-determinant basis warnings while loading the editor layout. Gameplay/test runs did not log these warnings.

## HUD and grounded death pose verification

Godot 4.8 Forward+ D3D12, fixed 60 fps, 1152x648 and 1280x720. Inspected six menu screens, gameplay and pause. In a live bot death cycle the body and head showed zero measured position and rotation drift over 25 frames starting 2.5 seconds after death. The bot respawned with its fall modifier disabled. Headless tests/tdm_spawns.gd passed TDM side swap, FFA and Domination after the HUD changes.

## Domination, radar and prone

BO2 Nuketown Domination uses 18 team starts, 37 respawn sites and the three flag_primary triggers from the local map. The BO1 neutral, allies_1 and axis_1 GLBs use their original color maps converted from DDS, without the incompatible packed normal textures. The objective logic is an adaptation of the original script behavior.
Godot headless regression passed all three modes. Six-bot 20-second trials confirmed home captures, B movement and scoring. Forward+ verified neutral and captured C models, map arrows and radar. With the standing player going prone at 60 fps, eye/head heights were 1.03/0.97 m at frame 15 and 0.57/0.50 m at frame 30. Remote networking was not exercised.

## P99, Space and ammunition display

Godot 4.8 Forward+ at 60 fps verified crouched Space stands without jumping or mantling, then standing Space jumps. Both magazine bones matched their idle transforms at 31 samples each for fire and ads_fire. Switching from Honey Badger to P99 changed the HUD to 12 / 36, firing showed 11 / 36, and reloading displayed 12 / 35. Inspected build/p99-hud.png.

## Bot traversal and special weapons

Godot 4.8, fixed 60 fps. Six-bot 30-second trials completed in TDM, FFA and Domination. tests/tdm_spawns.gd passed. A synthetic bot capsule traversed 0.15, 0.31 and 0.43 m steps and stopped at a 0.65 m obstacle. These trials do not cover every possible route.
tests/special_reload.gd passed headless with --fixed-fps 60. A primary refilled to 30, knife and crossbow went from 1/4 to 1/3 and embedded in a test wall, and RPG went from 1/3 to 1/2 and produced an impact flash. Inspected Forward+ renders of both hands, the crossbow after reload and RPG impact. Projectile behavior is a local simulation, with non-explosive crossbow bolts. Original engine timing and multiplayer replication were not compared.

## BO1 delayed bolts and MW3 RPG presentation

Replaced three mislabeled duplicate RPG clips with audio decoded from the installed BO1 common_mp.ff. Checked three shots, the bolt alert, reload sounds and the BO1 blast by listening to a combined preview. The blast is a BO1 shared explosion clip. MW3 RPG fire, lift and insert matched the original MW3 files by hash. Added MW3 flight, twist, dry fire, explosion and debris sounds, a gloss-based surface finish and effects composed in Godot from the MW3 texture atlases. Impact audio uses MW3 boom and debris layers. No exact original engine comparison.
Godot 4.8 tests/special_reload.gd at fixed 60 fps covered a wall, delayed blast, bot attachment, three meters of target movement, delayed kill, RPG impact and automatic reloads. Forward+ 1200x675 previews inspected. The existing two basis inversion messages still occur during editor import.

## Windows release and match flow

Rebuilt the release extension and restored assets, raw JSON and gsc/sunset scripts in Windows Desktop. tools/export_test.ps1 passed a standalone TDM match. A separate rendered D3D12 Domination run in a clean folder with only the EXE, matching DLL and license files also passed. Each loaded six bots, navigation, 61 windows and 302 sounds, switched to the RPG, fired and automatically refilled to 1/2.
Godot 4.8 tests/match_finish.gd exercised score-limit TDM wins and losses, FFA and objective scoring in Domination with return to the menu. Replays use a rolling recording and reconstructed camera. A winner with no recorded kill receives a result banner. Inspected the Tab scoreboard and pause/class screens at 1100x650. Verified a pending change on respawn to Honey Badger/P99 and back to the default. tests/special_reload.gd passed. Domination trials exercised per-bot intermediate navigation targets. The bot collision radius changed from 0.34 to 0.305.

## Custom Game lobby

Godot 4.8 tests/custom_lobby.gd passed six lobby-to-match runs including 5 allied bots and 6 enemies in both team modes, 11 FFA opponents, uneven rosters and no bots. Each run checked a custom score, 7-minute start, radar capacity and forced clock expiry. tests/tdm_spawns.gd passed all three modes. Inspected Forward+ screenshots of the three tabs. Rebuilt Windows release and passed the standalone TDM and rendered Domination checks with 11 bots, 7 minutes and an 85 score limit set via lobby controls. Clean-folder archive CRC verification passed.

## Distance-based destruction audio

Godot 4.8 tests/destruction_audio.gd verified car and building glass origins, same-tick glass coalescing, and both car blast layers. Isolated AudioEffectCapture peaks at 0.5, 12 and 25 m measured -16.0/-32.6/-50.2 dB for glass, -12.1/-21.4/-29.8 dB for the car explosion, and -20.4/-34.0/-45.3 dB for debris. All were silent at 80 m. The standalone Windows TDM check and refreshed ZIP CRC passed.

## FFA spacing and team pressure

Inspected BO2 patch_mp TDM and Domination scripts, _spawnlogic, _spawning and mp_nuketown_2020. Adapted near-team scoring, shared and flag pools, sight and distance checks. The new majority, time, depth and cooldown thresholds are local tuning. FFA selection is synchronous in walk.gd so a VM yield cannot return an unfinished selection.
Godot 4.8 tests/spawn_pressure.gd measured 14.0048 m minimum horizontal spacing in 60 full FFA opening layouts and 480 simulated respawns. If no valid site has 14 m clearance it selects the largest available gap. Tests covered a lone push, majority pressure, held flags, cooldown and reverse flips. tests/tdm_spawns.gd, tests/custom_lobby.gd and tests/match_finish.gd passed. Rendered FFA lobby clamped 11 requested bots to 8. Standalone Windows TDM and Domination checks passed with 11 bots. ZIP verification passed.

### Create a Class portraits
Godot 4.8 on Windows, 1152x648. build/class_preview.gd visited every primary and secondary category and verified 57 distinct textures, selected weapons and captured both grids and the class screen. Base models only, with camo shown separately. Some exported models have small visible gaps in their silhouettes. The editor import still logged two basis inversion errors. build_release.bat and tools/export_test.ps1 passed. Standalone TDM and rendered Domination loaded every portrait and passed match checks. Windows ZIP CRC verification passed.

### Display settings on Windows
Godot 4.8 D3D12. build_debug.bat, run_tests.bat, build_release.bat and tools/export_test.ps1 passed, with the two existing editor import basis inversion diagnostics. build/video_check.gd verified exclusive 720p, borderless 900p, a 1280x720 window, 144 FPS, unlimited FPS, VSync, forced timeout and rollback. build/pause_video.gd loaded saved settings in another process and verified 120 FPS and a 0.5 world scale at 2560x1440. Windows enumeration and CDS_TEST yielded alternate rates 48/59/60/75/100/120/144/165 Hz alongside 240 Hz desktop. Actual non-default hardware rate switching and focus restoration were not exercised. Windows TDM and Domination export checks and ZIP CRC passed.

### Shared settings sliders and UI scale
Godot 4.8 D3D12 build/sliders_check.gd verified 75% and 125% UI, rollback, saved scale reload and menu-to-game-to-menu control values using isolated files. Confirmed the Master bus gain at 21%, gameplay FOV 80 and sensitivity 0.85x. Existing class pictures unchanged. build_release.bat passed. The default export executable was in use. Repeated tools/export_test.ps1 with only the output path changed to build/slider_export. TDM and rendered Domination exports passed, Windows ZIP verified.

### Windows preset and Free-for-All startup
The user debug export logged a missing res://assets/fx/mw3/rpg_gloss.png preload and walk.gd parse failure. Restored asset inclusion, three JSON files and gsc/sunset scripts and reloaded the open editor. build_release.bat and tools/export_test.ps1 -OutputDir build/ffa_export passed. Release Free-for-All also passed on D3D12 with a rendered HUD capture and eight bots, 61 windows, navigation, audio and timer progression. Domination and TDM passed. Verified ZIP CRC. Debug Free-for-All passed headless in build/ffa_debug and again from build/export/CodMashUp.exe after backing up the incomplete executable. These are startup checks, not complete rounds.

### Recorded kill cams
Godot 4.8 D3D12. build/replay_check.gd exercised two staged eliminations, a camera turn, automatic player clip, return to menu, master effect cleanup and bot death playback/respawn. build/manual_replay.gd ran at real time with a 90 FPS cap and observed 3.456 seconds of mix samples, frozen match clock during preview, auto return, Escape skip, resumed capture and a delayed match win. build/bot_final_check.gd verified recorded shot origin and direction against an arbitrary direction. Player clips use GPU viewport frames up to 960x540 at 60 Hz, with a bounded two-clip pool, and the game master mix only. Bots use timestamped snapshots, not video. build_release.bat, tools/export_test.ps1, rendered standalone Free-for-All --verify-replay (206 frames, 3.42 seconds), rendered Domination and Windows ZIP CRC passed. Tests used staged eliminations, not full matches.

### Resolution-aware kill cam
Godot 4.8 D3D12 on RTX 5090. tests/replay_resolution.gd verified one-pixel luma patterns at 1920x1080, 2560x1440, 3840x2160 and 1365x767. Verified 16:9 playback in a 4:3 window and a 75% render scale with 125% UI scale. Two clip buffers used about 2244 MiB at 4K. Manual replay, skip, resume and timed victory passed. build_release.bat and tools/export_test.ps1 -OutputDir build/resolution_export passed. Rendered Free-for-All --verify-replay --verify-uhd recorded 103 frames over 3.4 seconds at 3840x2160 in release. Debug 1920x1080 recorded 206 frames over 3.42 seconds. Rendered Domination and Windows ZIP CRC passed.

### Kill cam cap
Replaced native 4K recording with a 2560x1440 maximum while preserving aspect ratio. tests/replay_resolution.gd passed including 4K downsampling, unchanged 1080p and 1440p capture and 4:3 playback. build_release.bat and tools/export_test.ps1 passed. Verified the capped 1440p replay on a 3840x2160 Free-for-All release window, debug 1080p replay, Domination, ZIP CRC and local executable hash.

### 240 FPS replay and extended history
Godot 4.8 D3D12 RTX 5090. Debug and release builds passed. run_tests.bat exited 0 with all four suites passing and two editor import basis invert det == 0 diagnostics. tests/replay_240.gd at fixed 240 and 2560x1440 recorded two 1659-frame clips over 6.908 seconds each. Peak accounted pool was 16915 MiB. Verified sequential playback indices, alternating pixels and reduced resolution with a simulated 1 GiB cap. tests/replay_resolution.gd passed. Uncapped 1080p one-bot match captured 1656 frames in 6.897 seconds at 312 game FPS. Eight bots at 1440p averaged 173 game FPS uncapped, with 1196 frames saved and 6.90 seconds of audio. Bot history covered 7.667 seconds. Manual replay, skip, resume, timed victory and bot final direction checks passed. tools/export_test.ps1 passed for TDM and FFA. Rendered release FFA capped at 1440p, Domination, debug 1080p, local executable hash and Windows ZIP CRC passed.

### Concussion camera response
Godot 4.8 build/check_turn.gd passed yaw, pitch, aim and third-person orbit checks at 4.4, 1.0, 0.75, 0.375 and 0 seconds. Release TDM, FFA, Domination and ZIP verification passed. Debug FFA initially recorded zero frames in the replay smoke check. Standalone rerun with the same executable passed with 360 frames at 1080p. Local copy hash matched.

### Multiplayer home menu
Godot 4.8 D3D12 tests/menu_navigation.gd passed keyboard focus, Find Game dialog, Escape, Custom Game, Create a Class, Settings and mouse activation. Checked 1280x720, 1024x768 with UI scale 135%, 1920x1080 and 2560x1080. Release TDM, FFA, Domination, debug FFA, local executable hash and Windows ZIP CRC passed.

### Shared class picker
Godot 4.8 D3D12 tests/class_picker.gd passed all ten portrait pairs, keyboard preview, pre-match selection and timeout, pause back, queued choice and mouse selection at 135% UI scale. Release TDM, FFA and Domination passed. Debug FFA, local executable hash and Windows ZIP CRC passed.

### Shared multiplayer menu layout
Godot 4.8 D3D12. tests/menu_flow.gd passed settings, display, class editor, weapon and equipment categories, camo and return navigation at 1024x768 with 125% UI, 1920x1080 and 2560x1080. tests/menu_navigation.gd and tests/class_picker.gd passed. tests/custom_lobby.gd passed six roster, clock and score presets. Rendered pause, match settings and video navigation passed. Release TDM, FFA and Domination, debug FFA, local executable hash and ZIP CRC passed.

### Transparent menu and HUD pass
Rendered lobby and match menus on Godot 4.8 D3D12. tests/menu_flow.gd passed 4:3, widescreen and ultrawide, tests/class_picker.gd passed the queued selection and timeout, and tests/pause_navigation.gd verified Tab HUD restoration with and without a display. Display controls require a rendered window and were checked there. Windows debug and release FFA replay, release TDM and Domination, installed executable hash and archive CRC passed. Editor import logged two basis inversion diagnostics.

### Custom lobby cleanup, end sequence and Nuketown movement
Removed the starting class selector only from Custom Game. Six custom lobby presets and menu flow passed. The initial cleanup release replay check yielded zero frames once and passed on rerun. Final export passed TDM, FFA, Domination, debug and release FFA recorded playback, local binary hash and ZIP CRC.
Godot 4.8 tests/match_end.gd at fixed 60 FPS rendered and headless confirmed a 120-frame live finish, half-rate final five seconds, mark expiry and a 300-frame board before returning to Custom Game. tests/map_movement.gd at fixed 240 FPS tested the ramp center in both directions, sign and bush vault rejection and the player-only hedge collision. The stationary truck hint averaged 26 microseconds per physics tick in the headless probe. This is a collision-query measurement, not a whole-game frame rate.

### Blue-house doorway collision
Four Godot 4.8 camera positions facing the sign and truck returned 1,360 near hits on the decorative flag before the fix and zero out of 1,848 four-meter rays afterward. tests/map_movement.gd passed nine new doorway rays plus hedge movement, vault and ramp checks. Windows debug FFA and release FFA, TDM and Domination passed, along with the local executable hash and archive CRC.

### Aim sensitivity
Godot 4.8 rendered tests/aim_slider.gd passed slider persistence and both mouse axes at hip, halfway and fully aimed for 0.5x, 1x and 2x. tests/menu_flow.gd passed three aspect ratios. Packaged debug FFA, release TDM, FFA and Domination passed. Verified local binary and existing runtime DLL hashes and ZIP CRC.

### Playable final two seconds
Godot 4.8 tests/match_end.gd at fixed 60 FPS verified 120 frames of half-speed live physics, health lock, replay and 300 scoreboard frames before the lobby. Mouse look passed in the rendered window. The headless run passed after limiting the captured pointer check to rendered runs. Packaged debug FFA and release TDM, FFA and Domination passed. Verified installed executable hash and ZIP CRC.

### Find Game lobby
Godot 4.8 rendered menu_navigation and menu_flow passed. Verified preview and skip, settings and class return, blocked custom launch, simulated roster transitions 1/5/6/1 and Escape focus. Public play remains offline with no network transport or connected match launcher. Headless custom_lobby passed all six presets. Packaged debug FFA and release TDM, FFA and Domination passed, as did local executable hash and ZIP CRC.

### Twelve-slot Find Game roster
Rendered menu_navigation passed for eleven Searching... placeholders, readiness at six, and a twelve-slot limit with thirteen simulated peers. Visually checked row spacing at 1152x648. Packaged debug FFA and release TDM, FFA and Domination passed, along with local executable hash and ZIP CRC.

### Player-hosted lobby and standalone matchmaking relay
Godot 4.8 tests/lobby_network.gd passed loopback WebSocket checks with 13 clients. Windows standalone batch launcher and Q shutdown passed twice. Thirteen client instances on this PC used the same packaged WSS address on port 8443 across both server launches. Verified first host, playlist, majority skip, 5 waiting, 6 ready, 12 full, overflow, host migration and rejoin. The initial disconnect test exposed sends to closing peers. After the guard, the relay log was clear. No offsite machine or multiplayer gameplay was tested. This relay handles lobby state only. Packaged FFA replay, TDM, Domination and local executable hash checks passed.

### Barracks and live membership events
Rendered tests/barracks.gd passed isolated name persistence, invalid input checks and two named clients. Menu navigation, menu flow and 13-client lobby checks passed. Two local WSS clients using the packaged address saw each other's names. Confirmed green JOIN and yellow LEFT for both display names in the batch window, with lobby and total counts returning to zero. Q stopped the server. Debug FFA, release FFA/TDM/Domination, local executable hash and ZIP CRC passed.

### Online play and lobby UI, December 16
- Godot 4.8 rendered menu_navigation, class_picker and barracks passed including mouse and keyboard, 135% picker scale, 4:3 through ultrawide home layout, player name persistence. Inspected build/uifriends.png, uitab0.png, uitab2.png, uitab3.png and choose.png. Social screenshots used simulated contacts and an incoming invite. No external friend was invited.
- tests/lobby_network.gd passed 5 waiting, 6 ready, five-vote skip, 12 seats, overflow, lobby host migration and rejoin. Updated stale test assumptions about animated search text, vote threshold and Barracks index.
- Six headless tests/online_six.gd game processes used the secure public URL on this PC. FFA passed with the project relay. Domination passed with build/export/CodMashUp.exe as relay using the friends package lobby.txt. All six saw five remote players, one kill, broken glass, destroyed car and respawn. See build/wss-*.log and build/pack-*.log. Confirmed JOIN/LEFT event log returns to zero. No offsite latency or live friend invite test. Movement and hit reports trust clients. Cosmetic physics and final kill replays are not synchronized.
- Windows release passed TDM and FFA standalone, 1440p FFA replay and Domination. Local debug passed 1080p FFA replay and installed hash verification. CodMashUp-Friends.zip passed CRC, 5 files including lobby.txt and release DLL.

### Custom Game map caption
Godot 4.8 rendered build/mapbadge.gd at 1152x648. All three mode buttons updated the gold label beside Nuketown and passed text width checks. See build/mapbadge1.png.

### Match loading and frame pacing, December 16
Godot 4.8 D3D12 on RTX 5090, 1080p, 11 bots. Original direct threaded scene request to first draw took 2.25 s. The final direct probe using one loader to avoid conflicting shared world materials took 1.38 s. tests/match_loading.gd with -- --test-loading after one second in the lobby measured 893 ms from Start to first draw, 436 ms second round, class respawn setup 3.3/3.1 ms. These timings exclude the match countdown.
- Generate the 45 operator clips and 1001-polygon mesh again after map or animation edits with godot --headless --script tools/bake_match_data.gd -- --bake-match-data.
- build/cold.log and build/action_probe.log compare model initialization without/with countdown warmup. Knife 106 ms to 0.42 ms and MOAB 143 ms to 0.49 ms. build/match_stress.log final 26-second scripted run with model setup, firing, window, car, tactical, class change and respawn recorded 4639 frames with 5.413 ms median, 8.334 ms p99, 12.53 ms maximum. One original 361 ms outlier was not consistently reproducible. No universal latency guarantee.
- Menu, class picker, map movement and six local WSS clients passed before final effects preload. Final Windows standalone TDM, FFA and Domination passed. First 1080p FFA debug replay test returned zero frames. Same executable passed on retry with 359 frames. Release 1440p replay passed with 359 frames. Local executable hash and friends ZIP CRC verified.

### Player hover card, December 17
Rendered tests/player_card_hover.gd passed Find Game and Custom Game hover, local, bot and empty row exclusion, long names, right-click popup and placement through 2560x1080. Used fixture names, no friend request sent. Godot import logged two singular basis errors while reopening editor scenes. Both callsign PNGs imported with mipmaps and rendered in build/player_card.png. Both Windows exports included the textures and script. Local FFA, release TDM/FFA/DOM and ZIP CRC passed.

### Inline player profile, December 17
Godot 4.8 tests/player_card_hover.gd passed name below banner, hover continuity across the expanded region, neighboring row displacement, exit, removal, right click and custom lobby with fixture names. Verified last of 12 rows above footer at 1024x768, 1920x1080 and 2560x1080. Screenshots build/inline_profile.png and build/inline_custom.png. Menu navigation and Windows debug FFA, release TDM, FFA and Domination passed. Local executable hash and ZIP CRC verified.

### Own profile, desktop release and first-use effects, December 17
tests/player_card_hover.gd passed local profile expansion in both lobbies including a non-host slot with no self actions. See build/own_profile.png. build_release.bat and tools/export_test.ps1 -OutputDir build/resolution_export passed. Verified automatic desktop ZIP publication after TDM and FFA tests, embedded executable SHA-256 match, and preserved previous archive in an isolated missing-executable test. Rendered Windows Domination and local FFA passed. Local debug installation matched its export.
tests/first_shot.gd at 1920x1080 measured first fire CPU 3489 us before, 501 us after, with no new pipeline compilations after the change. build/events.gd car explosion peak 14.26 ms before additional warmup and 7.46 ms after. Some new specializations still occurred on tactical equipment and class switches. These are sample runs on this PC. Class picker and headless match_end timing, decal cleanup and lobby checks passed.

### Yellow House front upstairs window, December 17
Godot 4.8. Resized TallBushClips 3 and 4 to the actual hedge heights. build/w5.gd found 18/60 outbound targets before and 58/60 after, including glancing approaches aimed beyond the frame. tests/yellow_window.gd passed all 56 in-frame outbound approaches and 3 reverse vaults from the ledge, plus both ground hedge checks. tests/map_movement.gd passed. Windows debug rendered FFA passed and local EXE hash matched. build_release.bat and tools/export_test.ps1 -OutputDir build/resolution_export passed TDM and FFA and verified desktop Friends ZIP.

### First-person streak arms, December 17
Godot 4.8 tests/streak_arms.gd passed 11 samples per clip on UAV, Swarm, Lightning and MOAB plus cancellation visibility checks. Rendered build/arms_uav.png and build/arms_swarm.png show right-hand radio and left-hand controller respectively. Windows debug FFA and local EXE hash verification passed. build_release.bat and tools/export_test.ps1 -OutputDir build/resolution_export passed TDM and FFA and verified the updated desktop Friends ZIP.

### Final killcam timing and fade, December 17
tests/match_end.gd at fixed 60 FPS passed in headless fallback (589 replay frames) and 1920x1080 D3D12 (7.317 seconds captured, 611 replay frames). Both checked the 120-frame live finish, fade opacity, 300-frame scoreboard and lobby return. Debug Windows FFA and local executable hash passed. build_release.bat and tools/export_test.ps1 -OutputDir build/resolution_export passed TDM and FFA and verified the desktop Friends ZIP.

### Projectile and grenade effects, December 17
Godot 4.8 tests/blast_fx.gd passed particle cleanup, live RPG flight and ballistic knife reticle switching. Reviewed D3D12 captures including build/smoke_side.png, smoke_test.png, grenade9.png, crossbow9.png and rpg732.png. Headless simulated remote event routing passed for three blast types. No live internet session tested. tests/map_movement.gd passed. Windows debug FFA and local executable verification passed. build_release.bat and tools/export_test.ps1 -OutputDir build/resolution_export passed TDM and FFA and verified desktop Friends ZIP.

### Find Game career and desktop launcher, December 17
tests/career.gd passed with an isolated save, D3D12 menu capture build/career.png, relay projectile credit, duplicate end, totals and tab switching. tests/career_modes.gd passed using local gameplay and simulated online frames. Local custom and private online produced zero records, then solo Find Game, public win and draw yielded 3 matches and 2 wins. No live remote session. Windows debug FFA and local EXE comparison passed. build_release.bat and tools/export_test.ps1 -OutputDir build/resolution_export passed release TDM, FFA and verified the desktop friends archive. Desktop Server Starter.bat --check resolved game and launcher without starting the server.

### Find Game bot difficulty
tests/career_modes.gd passed with Custom Game set to Veteran. Local and private custom retained Veteran. Solo and simulated hosted Find Game rounds used Regular with reaction_min 700 and reaction_max 950. Debug Windows FFA and local EXE hash verification passed. build_release.bat and tools/export_test.ps1 -OutputDir build/resolution_export passed TDM and FFA and verified desktop Friends ZIP.

### Scavenger pickup scale
Corrected surf1 to use surf0's 0.0254 scale in bo2_scavenger_pack.glb. Godot 4.8 D3D12 tests/scavenger.gd passed drop on enemy death, bounds (0.506 and 0.483 m tall), both reserves, equipment and perk gating. Reviewed build/scavenger.png. Existing editor-only det == 0 messages after import also present in prior import logs. No gameplay test errors. Local debug FFA and EXE hash passed. build_release.bat and tools/export_test.ps1 -OutputDir build/resolution_export passed TDM and FFA and verified the desktop Friends ZIP.

### Crossbow and ballistic knife flight
tests/projectile_flight.gd passed at 10, 20 and 30 m for both weapons and unchanged RPG. tests/special_reload.gd reported zero failures including attachment, delayed detonation and reload checks. Windows debug FFA and local executable hash passed. build_release.bat and tools/export_test.ps1 -OutputDir build/resolution_export passed TDM and FFA and verified the desktop Friends ZIP.

### Grounded Scavenger pack
Reviewed build/scavenger.png on D3D12. tests/scavenger.gd passed 90-degree orientation, ground contact, no light, fixed transform for 120 ticks, ammo, equipment and perk checks. Local Windows debug FFA and EXE hash passed. build_release.bat and tools/export_test.ps1 -OutputDir build/resolution_export passed TDM and FFA and verified desktop Friends ZIP.

### Wreck collision, gun streaks and MOAB sound
tests/wreck_collision.gd checked all 491 former roof hits against the three wreck chassis and six horizontal lines 4 cm above them, including cleanup of prior vehicle bullet marks. tests/moab.gd passed mixed kill sources, medal milestones, gun-only unlock, simulated network events, death reset, countdown and blast checks. Auditioned new keypad, pulse and detonation samples. tests/map_movement.gd passed. Debug FFA and local EXE verification passed. build_release.bat and tools/export_test.ps1 -OutputDir build/resolution_export passed TDM and FFA (360 audio entries) and verified desktop Friends ZIP.

### Local profile settings and killcam resolution
Rendered tests/profile_replay.gd passed account path isolation and renaming, class and settings reload using temporary files, sprint controls, 3D scale restoration and GPU recording at 1920x1080 and 2560x1440. With a simulated 2.5 GiB recording budget the respective capture caps were 61 and 34 FPS. tests/replay_resolution.gd passed with zero parity errors and a 240 FPS Auto cap on the RTX 5090 after correcting texture alignment budgeting. The cap is not measured throughput. tests/match_end.gd passed with a 7.317 second clip and 300 scoreboard frames at fixed 60 FPS. tests/aim_slider.gd failed the headless mouse rotation assertion and passed in a rendered window. Reviewed build/replay_settings.png. Verified local debug FFA and executable hash. build_release.bat and tools/export_test.ps1 -OutputDir build/resolution_export passed TDM and FFA and verified the desktop Friends ZIP.

### Automatic killcam resolution
Rendered profile_replay checked both capture and 3D replay scale with a 3840x2160 window at full and half scale under a 2.5 GiB recording budget. Results were 2560x1440 and 1920x1080 with gameplay scale restored. replay_resolution passed native and capped output with zero parity errors. match_end passed timing and return to lobby. Local debug FFA and hash verification passed. build_release.bat and tools/export_test.ps1 -OutputDir build/resolution_export passed TDM and FFA and verified the desktop Friends ZIP.

### Multiplayer replay weapons and timing
Rendered tests/remote_replay.gd injected multiplayer frames on one PC. At fixed 20 and 60 FPS the engine ran 240 physics ticks per simulated second after a regular kill. Verified a Honey Badger to gold P99 swap, 42 degree zoom, P99 cue, normal online clock and remote final weapon. This does not measure other players' hardware or live network latency. Rendered replay_resolution and match_end passed. Local debug export passed FFA and hash verification. build_release.bat and tools/export_test.ps1 -OutputDir build/resolution_export passed TDM and FFA and verified the desktop Friends ZIP.

### Slow motion limited to final killcam
Rendered remote_replay checked normal replay timestamps and weapon animation speed at 1x and skip during server respawn wait using simulated multiplayer frames. Rendered match_end passed at 1x through the live 121-frame finish, then 611 replay frames and 300 scoreboard frames at fixed 60 FPS. replay_resolution passed. Debug FFA and executable hash verified. build_release.bat and tools/export_test.ps1 -OutputDir build/resolution_export passed TDM and FFA and verified the desktop Friends ZIP.

### Sticks and Stones, Gun Game and projectile flight
Rendered tests/party_modes.gd at 1152x648 and fixed 60 FPS passed local and simulated relay cases for both modes. Fired all 20 stages and applied scripted lethal damage to verify progression. Checked FFA spawns, perk and equipment restrictions, class restoration, melee demotion, delayed RPG credit guard, throwing knife reset, and the uncapped 300-second round. Relay inputs used synthetic peers on one machine. Live internet play remains untested.
Headless projectile_flight passed at 10, 20 and 30 m (76 m/s crossbow, 48 m/s ballistic knife). At 30 m measured drops were 0.417 and 0.741 m. Headless custom_lobby and rendered remote_replay passed. Debug export passed FFA and hash verification. build_release.bat and tools/export_test.ps1 -OutputDir build/resolution_export passed packaged TDM and FFA and verified desktop CodMashUp-Friends.zip. Existing relay left running pending manual restart.

### One in the Chamber and private playlists
Rendered tests/chamber.gd at 1152x648 and fixed 60 FPS passed ammo, miss, melee, one-hit damage, elimination, spectator switching and simulated relay checks including a points winner who was already eliminated. Reviewed build/chamber-menu.png and build/chamber-watch.png. Headless four-bot spectator run finished at frame 3618. Rendered party_modes passed including the throwing knife reticle state. Headless custom_lobby reported zero failures. tests/chamber_network.gd used four loopback WebSockets on a separate ephemeral port, verified public playlist restrictions, private start, lethal shot, spectator damage rejection and delivery of camera samples. No WAN latency or pixel-level equivalence test. Local debug FFA and copy hash passed. build_release.bat and tools/export_test.ps1 -OutputDir build/resolution_export passed packaged TDM and FFA and verified the desktop Friends ZIP.

### Third-person prone transitions
Rendered tests/prone_transition.gd at 1152x648 passed both local and simulated peer transitions (0.90 s standing and 0.55 s crouched). Measured intermediate skeleton head heights of 0.79/0.87 m from standing and 0.58/0.66 m from crouch. Verified aim changes, crawl input, early stand and dive recovery. Rendered remote_replay passed at 1920x1080. Debug FFA and executable hash verified. build_release.bat and tools/export_test.ps1 -OutputDir build/resolution_export passed TDM and FFA and verified desktop CodMashUp-Friends.zip.

### Respawns, killcam isolation and Scavenger
Rendered tests/respawn_state.gd at 1152x648. Verified separate live and replay positions (19 m and 9 m on X), skipped replay camera layer and height, primary weapon restoration offline and via a simulated server life change, detached player and peer bolts, host bot waiting on the relay, and Scavenger pose retention and pickup cleanup. Reviewed build/respawn-scav.png. Rendered scavenger, remote_replay, chamber, prone_transition, party_modes and match_end passed. The multiplayer tests used synthetic frames on one machine. No live WAN session was tested. Local debug FFA and file hash passed. build_release.bat and tools/export_test.ps1 -OutputDir build/resolution_export passed packaged TDM and FFA and verified the desktop Friends ZIP.

### Empty attachment slots in Create a Class, December 18
Two placeholder slots on the primary card and one on the secondary. They are display only: no attachments, saved data or gameplay effect. Rendered tests/attachment_slots.gd passed slot counts, unchanged card height, placement, inert slot clicks and normal weapon selection at 1024x768 with 125% UI, 1152x648 and 2560x1080. Reviewed build/attachment_slots_1152.png and attachment_slots_1024.png. Rendered menu_flow, menu_navigation and class_picker passed. Headless party_follow, custom_lobby and lobby_network passed, covering lobby changes made after the previous export. build_release.bat and tools/export_test.ps1 -OutputDir build/resolution_export passed packaged TDM and FFA and verified the desktop Friends ZIP.

### Assault rifle attachments, December 18
All 15 assault rifles. Headless tests/attachment_match.gd equipped, aimed, fired, reloaded and switched every attachment on every rifle. Rendered runs of the same test covered all 15; reviewed sheets of every sight aimed, and first and third person side views. tests/attachment_effects.gd passed for launcher blasts and under-barrel shotguns, flames, shots through walls, and all three thermal types. Corrected during review: the Commando launcher hanging open, 87 animation clips Godot renamed on import, the missing F2000 dot, thin Ghosts reticles, the MW3 thermal crosshair, and the flame stream.
Rendered tests/attachment_slots.gd passed the picker, blocked combinations, removal, keyboard use, clearing on weapon change, saving and damaged saves at 1024x768 with 125% UI, 1152x648 and 2560x1080.
Headless tests/attachment_online.gd sent 2412 combinations through the relay's own checks, then showed every attachment on a simulated remote player and in the replay viewmodel. The first version put the data in the pose state bits, which the relay rejects above 100000; it now shares the eye height field. Six headless tests/online_six.gd clients with the kit argument and a local relay passed one TDM match with a different rifle and two attachments each. No session over the internet was tested. Friends need this build to see attachments.
Also passed: menu_flow, menu_navigation, class_picker, career, career_modes, barracks, aim_slider, custom_lobby, lobby_network, chamber, chamber_network, party_modes, party_follow, scavenger, special_reload (fixed 60 FPS), respawn_state, prone_transition, match_end, match_loading (--test-loading), moab, streak_arms, blast_fx, destruction_audio, projectile_flight, requested_changes, pause_navigation, replay_resolution, remote_replay, wreck_collision, yellow_window, spawn_pressure, map_movement, profile_replay. tdm_spawns, player_card_hover and replay_240 stopped on assertions, and did the same on commit f93b237. match_finish also stopped: it expects the final replay within 3 frames, while the game shows 121 live frames first, as match_end checks. It was not run on the older commit.
build_release.bat and tools/export_test.ps1 -OutputDir build/resolution_export passed packaged TDM and FFA and verified the desktop Friends ZIP. The packaged matches do not equip attachments; their files were confirmed inside the executable. Native code did not change, so run_tests.bat was not run.

### Weapon pickups and bot weapons, December 18
tests/weapon_pickups.gd passed headless and rendered at fixed 60 FPS. All 57 weapons lie flat on the floor. The interact key swapped rifles and the second slot (RPG-7, Barrett, ballistic knife, SPAS-12), kept spent launcher grenades spent, and left the saved class alone. Walking over a carried weapon added its ammunition, and a full one stayed on the ground. A death dropped the weapon and the next life returned the class. A bot fired and killed with every weapon. A swap took 18 to 26 ms in the editor build. Reviewed the prompt, the first person views and weapons on the ground.
tests/bot_arsenal.gd ran bot matches of 60 to 90 seconds in Team Deathmatch, Free-for-All and Domination without errors. Bots carried 27 to 36 different weapons in a match. All world models together use about 280 MB of video memory.
tests/pickups_online.gd sent drops and pickups of all 57 weapons, plain and gold, through the relay's own checks, and checked deaths of a player, a hosted bot and the local player. Six headless tests/online_six.gd clients with the kit argument and a local relay passed one Domination match: everyone saw the fallen rifle with its attachments, one seat swapped it, and everyone saw the result. No internet session was tested.
Also passed or reported zero failures: menu_flow, menu_navigation, class_picker, career, career_modes, barracks, aim_slider, custom_lobby, lobby_network, chamber, chamber_network, party_modes, party_follow, scavenger, special_reload, respawn_state, prone_transition, match_end, moab, streak_arms, blast_fx, projectile_flight, requested_changes, pause_navigation, remote_replay, replay_resolution, yellow_window, spawn_pressure, map_movement, profile_replay, attachment_slots and attachment_online. destruction_audio and wreck_collision print measurements only.
build_release.bat and tools/export_test.ps1 -OutputDir build/resolution_export passed packaged TDM and FFA and verified the desktop Friends ZIP. Native code did not change, so run_tests.bat was not run.

### Submachine gun attachments, December 18
All 12 submachine guns. tests/attachment_match.gd equipped, aimed, fired, reloaded and switched every attachment except akimbo on all 12 and on all 15 rifles, headless; rendered runs covered the 12. Reviewed every sight aimed, plus hip and third person views. Corrected during review: sideways ACOG and HAMR marks and a solid red HAMR lens (also on the ACR, G36C and SCAR-L), a HAMR chevron about 10 pixels low at 480x270, and thermal scopes riding high on the MP7 and PM-9.
tests/akimbo.gd, rendered and headless, covered separate triggers, both together, separate magazines, empty and partial reloads, no aiming, swaps, pickups, combinations with the silencer, rapid fire, extended mags and FMJ, all stances in third person, another player and the replay viewmodel. Corrected: the left gun floating away from the hand, and missing on the local third person body.
Headless tests/attachment_online.gd sent 4084 combinations through the relay's own checks and showed every attachment on a simulated remote player. Six headless tests/online_six.gd clients with the kit argument, now including an akimbo UMP45 and a HAMR P90, passed one Domination match on a local relay. No internet session was tested. Friends need this build to see the new attachments.
Rendered tests/attachment_slots.gd passed with the exact list of each game. Also passed or reported zero failures: attachment_effects, attachment_side, weapon_pickups, pickups_online, bot_arsenal, menu_flow, menu_navigation, class_picker, career, career_modes, barracks, aim_slider, custom_lobby, lobby_network, chamber, chamber_network, party_modes, party_follow, scavenger, special_reload and match_end (fixed 60 FPS), respawn_state, prone_transition, moab, streak_arms, blast_fx, projectile_flight, requested_changes, pause_navigation, remote_replay, replay_resolution, profile_replay, yellow_window, spawn_pressure and map_movement. destruction_audio and wreck_collision print measurements only.
build_release.bat and tools/export_test.ps1 -OutputDir build/resolution_export passed packaged TDM and FFA and verified the desktop Friends ZIP. The packaged matches do not equip attachments; the new files were confirmed inside the executable. Native code did not change, so run_tests.bat was not run.

### Shotgun attachments, December 18
Model 1887, Striker, SPAS-12, R870 MCS and KSG. Headless tests/attachment_match.gd equipped, aimed and fired every attachment except akimbo on all five; rendered runs covered the four primaries. Reviewed both red dot styles aimed, and each suppressor from the side on the first and third person models. The extended tube and long barrel figures come from the Black Ops II attachment files (1.4 and 1.16 times); the SPAS-12 and Striker hold 1.5 times as much.
tests/akimbo_pump.gd, rendered and headless, played a pair of Model 1887s from the secondary slot: one shot per pull, each hand working its own lever while the other fires, shells going into both guns, stopping a reload with the trigger, the last shell of the reserve, third person, the other three attachments and a weapon swap.
Headless tests/attachment_online.gd sent 4328 combinations through the relay's own checks. Six headless tests/online_six.gd clients with the kit argument, now including a KSG, passed one Free-for-All match on a local relay. No internet session was tested. Friends need this build to see the new attachments.
Rendered tests/attachment_slots.gd passed with the list of each shotgun and the Model 1887 in the secondary slot. Also passed or reported zero failures: akimbo, attachment_effects, weapon_pickups, pickups_online, bot_arsenal, menu_flow, menu_navigation, class_picker, career, career_modes, barracks, aim_slider, custom_lobby, lobby_network, chamber, chamber_network, party_modes, party_follow, scavenger, special_reload and match_end (fixed 60 FPS), respawn_state, prone_transition, moab, streak_arms, blast_fx, projectile_flight, requested_changes, pause_navigation, remote_replay, replay_resolution, profile_replay, yellow_window, spawn_pressure and map_movement. The rifles and submachine guns have unchanged table entries; the M4A1, AK-47, P90 and UMP45 passed attachment_match again.
build_release.bat and tools/export_test.ps1 -OutputDir build/resolution_export passed packaged TDM and FFA and verified the desktop Friends ZIP. The packaged matches do not equip attachments; the new files were confirmed inside the executable. Native code did not change, so run_tests.bat was not run.

### Light machine gun attachments, December 18
RPD, AUG HBAR, L86 LSW, MG36, HK21, RPK and LSAT. tests/attachment_match.gd equipped, aimed and fired every attachment on all seven, headless and rendered, and switched the LSAT's hybrid optic both ways. Reviewed every sight aimed, and every sight, suppressor, grip and drum from the side on the world models. That review led to three suppressors being reseated, a new fit for the HK21's world model, and iron sights coming off world models where first person already removed them; the G36C, P90, FAMAS and Commando, which this also touches, passed attachment_match again.
Rendered and headless tests/attachment_effects.gd now include both infrared scopes and the hybrid optic. The HK21's infrared marks were brightened because the original dark blue was hard to see.
Headless tests/attachment_online.gd sent 5104 combinations through the relay's own checks. Six headless tests/online_six.gd clients with the kit argument, now including an HK21 and an LSAT, passed one Team Deathmatch on a local relay. No internet session was tested. Friends need this build to see the new attachments.
Rendered tests/attachment_slots.gd passed with the list of each machine gun. Also passed or reported zero failures: akimbo, akimbo_pump, weapon_pickups, pickups_online, bot_arsenal, menu_flow, menu_navigation, class_picker, career, career_modes, barracks, aim_slider, custom_lobby, lobby_network, chamber, chamber_network, party_modes, party_follow, scavenger, special_reload and match_end (fixed 60 FPS), respawn_state, prone_transition, moab, streak_arms, blast_fx, projectile_flight, requested_changes, pause_navigation, remote_replay, replay_resolution, profile_replay, yellow_window, spawn_pressure and map_movement.
build_release.bat and tools/export_test.ps1 -OutputDir build/resolution_export passed packaged TDM and FFA and verified the desktop Friends ZIP. The packaged matches do not equip attachments; the new files were confirmed inside the executable. Native code did not change, so run_tests.bat was not run.

### Sniper rifle attachments, December 18
Intervention, Barrett, MSR, AS50, L118A, PSG1, DSR 50 and Ballista. Rendered tests/attachment_match.gd equipped, aimed and fired every attachment on all eight, checked when the scope picture covers the view, and stepped the variable zoom through 12.5, 30 and 22 degrees. Reviewed every sight aimed, every part from the side in first and third person, and the five bolt actions firing and chambering through the ACOG.
That review led to the Barrett's world model losing the ACOG, thermal scope, motion tracker and suppressor it always showed, and to the Barrett, AS50, PSG1 and MSR suppressors being moved back onto their shorter world barrels.
tests/attachment_effects.gd passed rendered and headless with the PSG1's infrared and the Intervention's and MSR's thermal scopes. Headless tests/attachment_online.gd sent 5552 combinations through the relay's own checks. Six headless tests/online_six.gd clients with the kit argument, now including a DSR 50 and a Barrett, passed one Domination match on a local relay. No internet session was tested.
Rendered tests/attachment_slots.gd passed with the list of each sniper rifle. The AUG, G36C, P90, FAMAS and HK21 passed attachment_match again. Also passed or reported zero failures: akimbo, akimbo_pump, weapon_pickups, pickups_online, bot_arsenal, menu_flow, menu_navigation, class_picker, career, career_modes, barracks, aim_slider, custom_lobby, lobby_network, chamber, chamber_network, party_modes, party_follow, scavenger, special_reload and match_end (fixed 60 FPS), respawn_state, prone_transition, moab, streak_arms, blast_fx, projectile_flight, requested_changes, pause_navigation, remote_replay, replay_resolution, profile_replay, yellow_window, spawn_pressure and map_movement.
build_release.bat and tools/export_test.ps1 -OutputDir build/resolution_export passed packaged TDM and FFA and verified the desktop Friends ZIP. The packaged matches do not equip attachments; the new files were confirmed inside the executable. Native code did not change, so run_tests.bat was not run.

### Handgun attachments, December 18
Desert Eagle, .44 Magnum, P99, CZ75 and M1911. tests/handguns.gd puts every attachment in the second weapon slot, then aims, fires and reloads it, fires each hand of a pair, checks the packed code, the model other players get and the killcam view, and kills a bot with the tactical knife. All five passed rendered; the Desert Eagle, .44 Magnum and P99 also passed twice headless. The tactical knife takes 0.53 s against 0.69 s for the plain melee.
Reviewing the pictures led to fixes for the P99's spare magazine floating beside the gun, for pairs of handguns held like a single one in third person with an error on every shot, and for the dots of the upgraded sights, which now glow.
In one earlier rendered run the P99 test's knife did not kill the bot. The test waited a fixed time while the computer was busy. It now waits for the melee to end, and the miss did not return in seven P99 runs.
Headless tests/attachment_online.gd passed with 5812 combinations. Six headless tests/online_six.gd clients, with handgun pairs in their classes, passed one Free-for-All match on a local relay. No internet session was tested.
Also passed or reported zero failures: attachment_slots with the handgun lists, attachment_match on the UMP45, Model 1887, P90, Barrett and AN-94, attachment_effects, akimbo, akimbo_pump, weapon_pickups, pickups_online, bot_arsenal, menu_flow, menu_navigation, class_picker, career, career_modes, barracks, aim_slider, custom_lobby, lobby_network, chamber, chamber_network, party_modes, party_follow, scavenger, special_reload and match_end (fixed 60 FPS), respawn_state, prone_transition, moab, streak_arms, blast_fx, projectile_flight, requested_changes, pause_navigation, remote_replay, replay_resolution, profile_replay, yellow_window, spawn_pressure and map_movement.
The release with the handgun attachments passed the exported game test and was published to the desktop.

### Machine pistol attachments and smaller reticles, December 18
M93 Raffica and FMG9. tests/handguns.gd passed rendered for both, and again for the five handguns. It now also checks that each hand of a Raffica pair fires its own three round burst.
The lit marks of red dot, holographic, reflex, ACOG, hybrid and HAMR sights are drawn at 62% of their former size. Two marks stay as they were: the Ghosts red dot, which was already a pinpoint, and the full screen crosshairs of scopes and thermal sights. tests/attachment_match.gd passed rendered on the ACR, AN-94, M4A1, Honey Badger, F2000, LSAT, G36C, AK-47, TAR-21, P90, HK21, MP5K and AUG, and their pictures show the marks whole and centered.
The first version of the reticle shader did not compile and turned the glass white. The pictures showed it and it was fixed before the runs above.
Headless tests/attachment_online.gd passed with 5924 combinations. Six headless tests/online_six.gd clients, two of them with these guns, passed one Domination match on a local relay. No internet session was tested.
The same list of existing tests as for the handguns passed again, except that attachment_match ran on the guns named here.
The release with the machine pistol attachments passed the exported game test and was published to the desktop.

### Bot knife swings, December 18
Bots dealt knife damage the moment they decided to, again on every think step, and restarted their animation each time, so it never played. The swing clip also pulled the head into the chest.
tests/bot_knife.gd passed headless and rendered: the bot decides to swing, the knife replaces the gun, one hit of 50 lands 0.35 s in, the gun returns, the player's knife wins when both start together (ordinary and tactical), a swing out of reach misses, the killcam shows the knife, and another player's pose shows one swing. Pictures of the standing and crouched swings were checked.
Six headless tests/online_six.gd clients passed one match on a local relay. No internet session was tested.
The list of existing tests used for the handguns passed again, with tests/handguns.gd on the Desert Eagle, P99 and .44 Magnum. attachment_match was not repeated, since no sight changed.
The release with this fix passed the exported game test and was published to the desktop.
The release with the bot knife swings passed the exported game test and was published to the desktop.

### Perks, December 19
tests/perks.gd passed headless and rendered. It checks the list, 30 icons, default classes and menus, then each effect in a match: reload and swap time, Scavenger ammunition, sprint and speed, fall damage, explosive damage (35% with Flak Jacket, 45% with Blast Shield), throwing back and the fuse reset, streak cost and assists, bullet damage, flinch, aiming and equipment recovery, the enemy UAV with and without Ghost and shooting it down, ready time after sprinting, footsteps and bot hearing, SitRep marks, flash and stun time and the reveal, the red name, and all 125 perk combinations through the relay's checks. Pictures of the menus, the marked grenade, the UAV and the name were looked at.
Saved classes with removed or moved perks load with the default perk of that slot and keep the rest.
The existing tests used for the bot knife passed again. Two were corrected for the change: akimbo_pump looked at the reload later than the now faster reload start lasts, and party_modes expected Commando.
Six headless tests/online_six.gd clients passed one match on a local relay. No internet session was tested.
The release with the perks passed the exported game test and was published to the desktop.

### Camouflages, December 19
tests/camos.gd passed headless and rendered: the order, the icons, every finish on both models of all 57 weapons, and 270 poses through the packing within the relay's limit. tests/camo_match.gd passed headless and rendered: each finish in hand, in third person, on another player (M4A1, AN-94, Barrett), in the killcam, on the ground and in the menus. Sheets of every weapon in every finish were rendered for the menus; all first person primaries were looked at in Red Tiger and Dark Matter.
Found and corrected: gold never reached the Barrett or the AN-94 of the third person body, covered some lenses, and hid faces that the models show from behind.
Old saves with "MW3 Gold" load as Gold.
remote_replay, pickups_online, profile_replay, akimbo and handguns were updated for the new numbers and name. tests/perks.gd failed once under load (the returned grenade did not reach the bot at a random spawn) and passed two repeats.
The release with the camouflages passed the exported game test and was published to the desktop on December 19 (1,745,370,334 bytes).

### UMP45 suppressor and akimbo arm, December 19
The first person suppressor of the UMP45 and the CheyTac sat inside the gun: their models hold a leftover handgun mount with the same bone name. The UMP45 pair showed the open shoulder of the right gun's unused left arm.
tests/akimbo_arms.gd measures that the suppressor ends past the muzzle on all 52 guns that take one, and that neither half of the nine pairs shows its unused arm in any clip. It failed on both faults before the correction and passes now. Pictures of every pair before and after differ only on the UMP45.
The release with the suppressor and arm fixes passed the exported game test and was published to the desktop on December 19 (1,745,730,854 bytes).

### Find Game modes and With Bots, December 19
tests/find_modes.gd passed headless and rendered: the mode page and its tabs, six lobbies on each, the 25 and 10 second clocks, separate rooms, a player in place of a bot in the lobby and during a match, leaving, a new bot driver, joins refused near the end, cancelled joins and parties on one side.
tests/join_bots.gd ran whole headless games on a local relay in all six modes, with the lobby clocks shortened: the first player started with bots, the second took over a bot during play, the first left, and the second then moved every bot while they fought on. No internet session was tested.
It exposed an older fault: in online Domination the bots never learned who held a flag and stood on theirs, so a match had almost no kills (offline 23 in 45 s). They are now told, and two repeats passed.
Six headless tests/online_six.gd clients passed one match on a local relay.
Updated for the new route through the menu and passed: menu_navigation, lobby_network, party_follow, barracks. Also passed: menu_flow, class_picker, career, career_modes, party_modes, chamber_network, custom_lobby, pickups_online, respawn_state, perks, remote_replay, map_movement, spawn_pressure, blast_fx, scavenger, match_end, pause_navigation, requested_changes, prone_transition, yellow_window, aim_slider, first_shot, replay_resolution.
The release with the Find Game modes passed the exported game test and was published to the desktop on December 19 (1745746610 bytes).

### Ranks, weapon levels, camo challenges and Pro perks, December 19

tests/player_rank.gd passed, offline and with `online`: all 80 thresholds at every prestige, ten prestiges ending at 19,208,200 lifetime XP, what a prestige keeps, damaged saves, the Barracks page, XP of kills, medals, captures and the match bonus, no XP in custom games, and ranks through the real lobby server on this computer.
tests/progression.gd passed, offline and with `online`: weapon XP and levels, 392 attachment levels, every camouflage and all 15 Pro challenges, Standard effects without the Pro ones, saving, the menus, the cards, and bot equipment messages through the server's match code.
tests/join_bots.gd passed in all six modes. It first failed because the client refused the longer `seats` message, which would have frozen the bots when their host left. That is fixed and player_rank now checks it. Its last run used the final code. Most of the list below ran just before that one fix.
A 170 second bot match showed 7 thrown grenades and 4 claymores after the timing change, against 1 grenade before it.
Six headless tests/online_six.gd clients passed one match. Also passed: menu_navigation, menu_flow, class_picker, barracks, career, career_modes, lobby_network, find_modes, party_follow, custom_lobby, chamber, chamber_network, party_modes (gun), perks, moab, attachment_slots, attachment_effects, attachment_online, akimbo, weapon_pickups, pickups_online, bot_arsenal, bot_knife, blast_fx, scavenger, respawn_state, remote_replay, profile_replay, match_end, map_movement, prone_transition, pause_navigation, requested_changes, spawn_pressure, special_reload. first_shot reports no verdict of its own and showed no error.
No session over the internet was tested. The release passed the exported game test and was published to the desktop on December 19 (1745823430 bytes).
### Hidden camo challenges and larger name tags, December 19

tests/progression.gd passed with a check that every finish after Kryptek says COMPLETE KRYPTEK FIRST, and shows its challenge once Kryptek is done. The name tags were looked at in a rendered match from 4 to 45 metres. menu_flow, class_picker, respawn_state and remote_replay passed again. The release passed the exported game test and was published to the desktop on December 19 (1745824918 bytes).

### Wall shots and collaterals, December 19

tests/wallbang.gd passed. AN-94, UMP45, LSAT and DSR 50 hit a person behind 20 of 20 house walls, the R870 behind 19. Garage doors let bullets through and the ground stops them. A DSR 50 kills two people in line and gives one Collateral medal. Friends are not hurt, a bot's bullet also goes through several people, and the server counts every victim of one shot. The map has no free standing thin concrete wall for the test, so that case is not covered.
Full online matches with six clients, and joins into team deathmatch and One in the Chamber with bots, passed. perks failed once on its throw back check while many tests ran together and passed twice on its own.
The release passed the exported game test and was published to the desktop on December 19 (1745842562 bytes).

### Bot classes and unlock levels, December 19

tests/unlocks.gd passed: the weapon order of every class, locked cards in the menus, cards for a level up, saved classes with locked picks, prestige, and bots that keep one class through a 45 second match. Two computers joined to the same match had identical bot classes in all three modes tried (team deathmatch, domination, gun game).
The six client match passed on its own; it ran out of time once while three other matches ran beside it. perks failed on a grenade a bot had thrown and on random bot perks; the test now removes both and passed three times.
The release passed the exported game test and was published to the desktop on December 19 (1745851307 bytes).

### Prestige reset and movement on bumps, December 19

A prestige now locks weapons, perks and equipment again and resets weapon levels; camos, their progress and Pro perks stay. tests/player_rank.gd, tests/unlocks.gd, tests/progression.gd and the menu tests passed.
tests/bumps.gd passed: six places that held the player still, and the sloped lip beside a house, now let them slide or step past. A random walk over the map (45 seconds per speed, 1 to 7 m/s) found 19 such places with the old movement in two runs and 1, on a roof, with the new movement in four runs. Pressing against a wall costs about 0.1 ms per physics tick, 240 ticks a second.

### Infected, deathmatch routes, reset stats, prestige and bumps (2026-12-19)
Six runs of 55 seconds with 11 Team Deathmatch bots: 11 to 33 percent of their time in the enemy half (3 to 12 percent before) and 28 of 66 bots reached the enemy yard (2 of 22 before). Kills went from 31 to 22-38 per run.
tests/infected.gd passed: 15 valid classes with Scavenger, 18 different places at the start, the wait, the first infected, the player dying and returning with an empty .44 Magnum, no second weapon and no equipment, a knife kill, both endings, the final killcam and the server rules including the only infected leaving. After 60 seconds without the player 5 to 10 of 18 were infected.
Two computers on a local relay with 16 bots (`build/join.sh infected`): the second player replaced a bot during play, both saw the same class and the same infected, and the bots went on when the first player left. Nothing was tested over the internet.
tests/career.gd passed with the two presses of Reset Stats. tests/weapon_pickups.gd passed after clearing the test bots' classes, which could hold the same gun with extended magazines.

tests/custom_unlocks.gd passed: a new player has everything open in the custom lobby and locked outside it, keeps separate classes through the settings file, and a custom match with kills left weapon XP, camos, Pro perks, player XP and the record unchanged. The public lobby list is limited to 12 again (18 in Infected).

Release published 2026-12-19 16:19: both export checks (tdm, ffa) passed, CodMashUp-Friends.zip 1,745,869,143 bytes.

### Level on the hover card (2026-12-19)
Rendered tests/player_card_hover.gd passed after its waits were made longer than the card animation: the shield and LEVEL behind the name in Find Game, the last row of an 18 player lobby, and the custom lobby, where a long name leaves room for the shield only. find_modes, party_follow, custom_lobby and menu_navigation passed.

Release published 2026-12-19 16:27: export checks passed, CodMashUp-Friends.zip 1,745,870,407 bytes.

### Basic classes, class slots, unlock tokens and secret camos (2026-12-19)
Rendered tests/basic_classes.gd passed: four classes for a new player that cannot be changed, level 4 reached during a match, 5 to 10 slots, ten prestiges with a token each, an AN-94 that stays open through all of them, an attachment and a perk opened with tokens, the save and an edited save, and Diamond and Dark Matter hidden until earned per class and for all weapons.

Release published 2026-12-19 16:41: export checks passed, CodMashUp-Friends.zip 1745875226 bytes.

### Find Game rejected by an old server (2026-12-19)
The host's running server was the Dec 17 exe, which closes the connection on the `MASH4` request. Reproduced against that server for Team Deathmatch and Infected, players and bots. tests/find_server.gd passed against a server of this version on port 28766. Diamond and Dark Matter are now hidden in custom games too (tests/basic_classes.gd).

Release published 2026-12-19 16:48: export checks passed, CodMashUp-Friends.zip 1745875418 bytes.

### STUCK! and hit direction arcs (2026-12-19)
Rendered tests/stuck.gd passed: a bot's crossbow bolt, teammates, death, arcs for hits from four sides, and the online message through the server rules in both directions.

### Kill feed and killstreak kills (2026-12-19)
Rendered tests/kill_feed.gd passed: an icon for every weapon, Lightning Strike, Swarm and M.O.A.B. on eight enemies each without a step towards a gun streak, weapon XP or another killstreak, cars, assists, and every cause through the server rules.

Release published 2026-12-19 16:59: export checks passed, CodMashUp-Friends.zip 1746282922 bytes.

### Shared killstreaks, killcam, levels, lobby return, bot aim, skip and locked guns (2026-12-19)
`build/two.sh` ran a relay and two game copies on this computer through tests/two_matches.gd: the second player saw the spy plane, swarm, jets, bombs, countdown and flash and the other's level going up, respawned 51 ms after skipping the killcam, both came back to the same lobby and both loaded the next match. Nothing was tested over the internet.
tests/streaks_online.gd: bombs and drones in the same places for owner and viewer, friendly and enemy spy planes, hits of a dead owner, respawn on skip. tests/killcam_aim.gd with pictures: iron sights, sniper scope, final killcam. tests/lobby_again.gd: levels in party, lobby and match, the room after a match, a party after a custom game. tests/infected.gd: 10 minutes, the first infected's guns until a kill.
tests/bot_aim.gd, Regular, hits on somebody standing / running: 57 / 57 percent before and 40 / 20 after at 10 m, 22 / 21 and 23 / 15 at 20 m. Among 11 fighting bots 56 percent of the shots hit before and 37 after. The chosen difficulty did not reach the bots' aim before; now it does.
tests/unlocks.gd: a locked gun earns nothing and levels normally once it is unlocked.

Release published 2026-12-19 20:23: export checks passed, CodMashUp-Friends.zip 1746302216 bytes.

## Killcams, starts, prone players and freezes (2026-12-19)

- tests/hitches.gd with empty shader caches: before, MOAB device 435 ms, killstreak devices and knife 113 to 118 ms, first explosions about 60 ms, killcam up to 69 ms. After: no action above the limit (PASS NO HITCHES).
- 11 bots at 1280x720: 7.11 to 5.67 ms per picture. First RPG: 21.9 to 2.5 ms.
- tests/bot_aim.gd, Regular at 10 m: player lying 36%, crouching 28%, standing 33%.
- New tests starts, replay_hands, rpg_hitch, hitches pass. The regression for lobbies, modes, killstreaks, replays, menus, progression, weapons and maps passes, also two copies through two matches and joining tdm and infected on one computer.
- Not tested: play over the internet, other graphics cards. tdm_spawns, replay_240 and match_finish failed before this change and were not rerun.

Release published 2026-12-19 21:40: export checks passed, CodMashUp-Friends.zip 1746322381 bytes.

Release published 2026-12-19 21:59: export checks passed, CodMashUp-Friends.zip 1746394869 bytes.

## RMW launcher and accounts (2026-12-19)

- Between the last two game versions an update is 1.7 MB instead of 1746 MB, 2.9 s on this PC. A first install downloads 774 MB.
- Pass: tests/accounts.gd; launcher/Tests update (cut and damaged answers, stop and go on, crash, bad lists), account (two PCs, conflict, two players on one PC, recovery) against the source and the exported server, real, install; window.sh and self.sh. The installed RMW.exe is identical to the export and passes its export check.
- lobby_network, find_modes, menu_flow and menu_navigation pass with the new server and name.
- Not tested: GitHub itself, the server through the public address, other PCs.
