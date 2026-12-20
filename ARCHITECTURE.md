# T6 Runtime architecture

- `native/frontend.cpp` tokenizes source, constructs a recursive AST and emits source-mapped stack bytecode. The bytecode has its own opcodes and jump targets.
- `native/runtime.cpp` resolves local, included and qualified functions and tracks failed transitive dependencies. Each library can report errors while allowing independent linked entries to run.
- The cooperative scheduler rotates runnable tasks, limits each pass to 256 instructions per thread, and respects the host tick budget. Each script call uses a frame holding locals, a program counter, an entity receiver and a stack base. Wait and notification resumption use the host simulation clock.
- Arrays carry VM-managed IDs. Mark-and-sweep follows entity fields, active call frames, operands, pending event payloads, recent results and nested array entries. A bounded heap reclaims unreachable cycles after a tick. Entities use monotonic IDs and cancel bound work when removed.
- `native/godot_bridge/extension.cpp` registers `T6Runtime` as a Godot RefCounted class. It owns source discovery, Variant conversion, and inspection dictionaries. The core VM compiles and runs independently of Godot.
- `addons/t6_runtime/entity_host.gd` registers a node already in the scene tree and binds entity destruction to tree exit. Keep the host alive with its owner. Scene scripts read entity fields and decide how those fields affect nodes.
- The addon dock uses a dedicated editor VM. The 3D demo uses a separate scene-owned VM. Reports preserve script-relative paths and line numbers.

## Weapons on the ground

- `sunset/weapon_drops.gd` owns the fallen weapons: models, the prompt, the ammunition pickup and the swap. `_hold_gun` in `sunset/walk.gd` puts a weapon in one slot for the current life. The saved class does not change.
- `BotActor.weapon` is the bot's weapon outside the party modes. `_arm_bot` picks a new one for each life. `_bot_trigger`, `_bot_clip` and `_bot_reload_time` turn its numbers into bot behaviour.
- Online, every machine builds a fallen weapon from the victim's last pose, so no message is needed. Taking one and putting one down use prop message 8 with kinds 90 and 91. The relay passes them on unchanged and older clients ignore them.
- `tools/build_an94_world.py` copies the AN-94 out of the operator body, which is the only place its world model existed.

## Attachments

- `tools/build_attachments.py <weapon>` reads the extracted game files and writes `sunset/cast/attachments/<rifle>.glb`: the parts, their mount bones and the hand animations. With `data` it writes the numbers to `sunset/attachment_data.gd`. `tools/build_attachment_art.py` and `tools/build_attachment_sounds.py` make the pictures and sounds. The shipped viewmodels are not changed.
- `sunset/attachments.gd` holds names, rules and fitting for first person and world models. `sunset/attachment_play.gd` holds what happens in a match: switching halves, launcher rounds, flames and thermal sights. `sunset/attachment_picker.gd` is the Create a Class list.
- Godot removes a trailing `_loop` from imported animation names, so the exporter stores those clips as `..._loop_x`.
- `Parts.fit` moves a suppressor bone that a viewmodel already has under another parent (the UMP45 and CheyTac carry a spare handgun mount of the same name), and shrinks the unused arm of each half of a pair.
- Akimbo (`sunset/akimbo_hand.gd`) puts a second viewmodel under the first one and plays the left hand clips on it. The weapon's ammunition stays one total; the slot also counts the left gun's share (`in_left`). Bodies use the Black Ops II dual wield moves in `sunset/operator_clips.res`, with the second gun on `tag_weapon_left`.
- A pair of lever actions pumps and reloads per hand: `pair_triggers` keeps a wait and a trigger state for each side, and `load_shells` puts one shell in each gun at a time.
- A full-screen heat scope can name its own reticle with `scope_reticle`; the infrared scopes use the two from Black Ops. `pairs` entries ending in `/flipped` hold the clips for the second half of a switchable sight.
- `_hide_world_sights` takes iron sights off a world model when the optic replaces them in first person.
- `AttachmentPlay.covered` decides whether aiming shows a full-screen scope picture. A sniper rifle does unless its sight sets `open_sight`. `zoom_steps` holds the variable zoom; the step is local, and replays get it through the recorded field of view.
- `WORLD_SCOPES` lists the factory scopes that come off the sniper world models.
- `melee_time` in a weapon's numbers marks the tactical knife. The melee then plays the gun's own `melee` clip in one phase, without putting the gun away.
- Black Ops moves both hands of a handgun pair in one clip. `one_hand` in tools/build_attachments.py splits each clip into a half per hand, because a pair here is two whole first person models.
- `bursts` in sunset/attachment_play.gd counts the rest of a burst for each hand, so both guns of an M93 Raffica pair can fire theirs at once.
- `size` in sunset/reticle.gdshader sets how big the lit marks of all sights are (0.62 of the games' own). They shrink toward the point of aim. sunset/walk.gd uses the same figure for sights built into a gun.
- The camouflages are `CAMOS` in sunset/loadout.gd, in menu order; the place in that list is the number sent online, so keep the order the same in every copy that plays together. `Camo.paint` in sunset/camo.gd lays one over a model. It measures how many inches a texture spans on each surface, so a pattern has the same size on every weapon, and leaves lenses, straps, ammunition and (except gold) iron sights alone. The relay refuses numbers above 100000, so the camouflage shares the pitch field of a pose (`CAMO_STEP`); `from_wire` moves it to bits 26 to 30 of the state field, where replays read it. `tools/build_camos.py` makes the textures from the exported game images. sunset/gun_preview.gd draws a weapon in its finish for the menus.
- The 15 perks are listed in sunset/loadout.gd (`PERK1_LIST` to `PERK3_LIST`) with their Standard and Pro texts. An equipped perk gives its Standard effect, and its Pro effect once the challenge is done (`has_pro`). `has_perk` answers for the local player; sunset/perk_play.gd holds the numbers and everything that needs state (assists, enemy UAVs, thrown back grenades, SitRep marks, the red name). Online, prop message kinds 92 to 94 tell others about perks and UAVs, hits on a UAV, and a grenade taken from its owner. The relay passes them on unread, so the attacker's machine applies the victim's Flak Jacket and Blast Shield. `tools/build_perk_icons.py` makes the icons from the exported game images.
- A bot knife swing lasts `BOT_SWING` seconds and its damage comes once, after `BOT_SWING_HIT` (`_bot_swing` in sunset/walk.gd). `draw_knife` in sunset/online_play.gd trades the gun for a knife in the left hand meanwhile. In online poses and replay frames, the sprint and reload bits set together mean the knife.
- FIND GAME opens sunset/mode_select.gd: the PLAYERS and WITH BOTS tabs and the modes of `FIND` in sunset/party_modes.gd. sunset/find_game.gd is the lobby that follows. It says `MASH4 <mode> <0 or 1> <name>` to the relay, which keeps one kind of room per mode and tab (`key`) and gives each new room the next map of `MAPS` in sunset/loadout.gd. The older `MASH3` hello still gets the random lobbies.
- A With Bots room waits `BOT_WAIT`, fills up (`seats`: 12 in the team modes, 8 in the others), then counts down `BOT_COUNTDOWN`. Without a relay the lobby runs the same clock itself and starts an offline match.
- While such a match runs, `_join_match` in sunset/lobby_relay.gd sends newcomers in. The bot plays on until the player's map has loaded (`joining`), then `take` in sunset/online_round.gd hands over the seat with a fresh life on the same side. A leaving player's seat goes back to a bot. `closing` refuses joins near the end.
- Bots have negative ids in the round. `driver` is the seat whose computer moves them; when that player leaves, another one takes over. A `seats [names, bots, driver]` message tells everybody, and `seat_players` in sunset/online_play.gd switches each body between bot and player.
- A party host's choice travels as the view `PARTY_FIND <mode> <0 or 1>`.
- Online, the attachments share the eye height field of a pose (see `to_wire`). The relay drops messages containing a number above 100000, so they do not fit in the state bits. No relay change is needed.

The extension links against godot-cpp's Godot 4.3 API. This machine runs Godot 4.8 Steam. Build outputs target Windows x64 MinGW.
## Progression

- `sunset/progress.gd` holds every rule and the save file `user://weapon_progress.cfg`: player rank (`RANKS`, `PRESTIGE_XP`), weapon levels, camo challenges and Pro perk challenges. Its `add_*` functions return the cards to show. The save is written to a `.new` file first and the one before is kept as `.bak`. Runs with `--script` see everything unlocked and never touch that save; a test of the rules sets `open_all = false` and its own `path`.
- `sunset/progress_play.gd` (`tally` in walk.gd) watches a match. `counting` is true only in Find Game, with or without bots. Player XP and weapon XP are separate sums: `player()` and `_xp()`.
- `sunset/unlock_feed.gd` draws the cards, `sunset/rank_badge.gd` the rank emblem and the XP bar.
- A rank travels as prestige * 100 + level: ` ~<rank>` after the name in the greeting, then at the end of the lobby list, in field 9 of `start` and field 3 of `seats`.
- `sunset/bot_gear.gd` (`gear`) runs the flashbangs, stuns and claymores of bots and lets bullets and explosions destroy enemy equipment. Messages of kind 8 with numbers 95 to 99 are its own. The server takes 96, 97 and 99 from the computer that moves the bots even while that player is dead.
- `sunset/name_tag.gd` is the name over a teammate. From `FAR` metres on it keeps its size on the screen.
- `sunset/bullet_path.gd` follows one bullet through walls and people. `POWER` is the depth per weapon class, `KINDS` the hardness by material name. It reads the hit triangle, so project.godot turns on `jolt_physics_3d/queries/enable_ray_cast_face_index`. `walk.gd` (`_trace_bullet`, `_bot_fire_raycast`) applies the damage and effects. The server accepts several victims per shot (`THROUGH`).
- `sunset/bot_class.gd` makes a bot's class from a number. Online the number comes from the server (`kits`, the last field of the start message) and the seat, so no class is ever sent.
- `UNLOCKS` in sunset/progress.gd holds the player level of every weapon, perk and equipment. `open_class` in loadout.gd swaps locked picks for the best open one; the saved class keeps them.
- `_walk` in walk.gd moves the player for one tick. Against a wall or bump it aims for the speed along it, and it tells `_move_with_step_up` where the player wants to go, because the velocity no longer shows that after a stop.

## Infected and bot routes

- `sunset/infected.gd` holds the mode: the 15 survivor classes (`CLASSES`, picked by `kit_seed`, so the same on every computer), the infected class (`ILL`), who is ill and both endings. `walk.gd` has it as `infection`, null in other modes. `Party.classes(mode)` says whether a mode uses attachments and whole bot classes, `Party.sideless(mode)` whether the lobby has sides.
- `bot.team` is seen from the local player. `regroup()` recomputes all of them when anybody falls ill.
- Online `online_round.gd` decides: `infection()` picks the first one 15 seconds into play, `hit` turns a killed survivor. Field 8 of a row says who is ill; the scores are seconds left to the first infection, survivors, infected. `from_server()` follows that.
- `_roam` in `walk.gd` gives a bot with no known enemy somewhere to go. In Team Deathmatch just over half of the walks are raids: cross the street in one of `RAID_SIDES` at sprint speed, then on to a point in the enemy's house or yard. The two halves of the map mostly use different lanes.
- Reset stats in Barracks empties `find_game_stats.cfg` and keeps the last record beside it as `.bak`.

## Custom games

`Config.play_custom(on)` runs when the custom lobby opens or a match starts. It sets `Progress.custom`, which opens every item, attachment, camo and Pro perk, and swaps in a second set of ten classes (`away` holds the set not in use, sections `custom_class_N` in the settings file). The set starts as a copy of the usual one. Nothing in a custom game is counted: `tally.counting` and the career record exist only for Find Game.

## Basic classes, slots and unlock tokens

- `Config.custom_classes` is the set of classes in use and `Config.kind` says which: "basic" (`BASIC_CLASSES`, below level 4, not editable, not subject to locks), "usual" or "custom". `play_custom` picks one when a menu page opens or a match starts, so a match keeps its set when the level changes. `sets` holds the others. `class_count()` is how many the player may choose from.
- `Progress.class_slots()` is 5 plus one for each of the first five prestiges. Classes in slots that are closed stay in the settings file.
- Every prestige is worth one unlock token. `Progress.permanent` lists what they were spent on (weapon, perk or equipment key, or `gun/attachment`), and `tokens()` is the difference, so a save cannot hold more than its prestiges gave.
- `Progress.shows_camo()` keeps Diamond and Dark Matter out of the camo page until they are earned. Bots never carry them.

## Server version

`tools/publish_friends.py` also puts the tested release in `build/export`, where the host starts `Start Matchmaking Server.bat`. A running exe is renamed to `CodMashUp.last-release.bak`, so the server only needs a restart. A server that hangs up on a request without an answer is an older one, and Find Game then shows "SERVER NEEDS THE NEW VERSION". `--lobby-port=n` starts a server beside the running one.

## STUCK! and the hit arcs

`bot_gear.stuck()` is called where a crossbow bolt or semtex meets somebody. For the local player it shows STUCK!; for another player online it sends prop message 100 with the thrower's seat, which the victim checks. The relay passes it on like the other equipment messages. The hit arcs use `assets/hud/hit_arc.png`, drawn by `tools/build_hit_arc.py`.

## Kill feed and causes of death

`sunset/kill_feed.gd` shows names, a weapon icon (`tools/build_killfeed_icons.py`) and headshots. `_damage_bot` takes the cause as its last argument: a weapon key, "melee" or one of `Party.CAUSES`. Online those travel as -7 and below in the hit message, which older servers pass on unchanged. Kills with a cause in `Party.STREAKS` count for the score and medals, but for no weapon, perk challenge, gun streak or other killstreak, also through a car the streak blew up.

## Shared killstreaks, killcam view and lobby return

- `sunset/streak_play.gd` (`walk.streaks`) runs Lightning Strike, Swarm and M.O.A.B. for every owner. They start from a seed, so each computer draws the same planes, bombs and drones; only the owner deals damage and announces explosions (prop messages 101 to 106). A swarm or countdown is told again every 2.5 seconds for late joiners. Streaks go on while their owner is dead, and the relay accepts their hits (`late` in `online_round.gd`).
- The fifth pose field is stance + 4 * aim percent. `keep_view` and `view_at` in `walk.gd` record and interpolate where each player looks, how far the sights are up and the field of view; the killcams use it.
- `RANK <code>` tells the server about a new level; it passes it to the match, lobby or party.
- After a match `_again` in `lobby_relay.gd` keeps the room. The client holds its connection behind the results (`after_match`), and `keep_lobby` hands it to Find Game (`resume`) or to the party (`come_back`).
- Message `[15, life]` asks for the respawn when a killcam was skipped or is over.
- `_bot_aim_error` in `walk.gd` is how bots miss: worse at first sight, behind runners, and wandering within a spray. `spread_deg` of the difficulty scales it.
- `Progress.counts(gun)` is false for a gun the player has not unlocked; it gets neither XP nor camo progress.

## Killcam contents, start spots and first use (December 2026)

- `sunset/replay_hands.gd` records what every player's hands do (equipment, knife, killstreak devices), things in the world and effects. Killcams and the final killcam show them again. Online it uses message kinds 107 and 108.
- `TeamSpawns.grid` gives every seat its own start spot, the same one on every computer.
- `LoadoutConfig.settle_classes` writes the weapons a class resolves to into the saved class, so later unlocks do not change it.
- `_prepare_actions` in walk.gd loads the equipment and killstreak models during the countdown and draws each one once, too small to see. `_warm_combat_effects` does the same for explosions. `tests/hitches.gd` does everything for the first time in a match and fails if a picture takes 34 ms longer than in the calm match. Run it with an empty APPDATA folder to test empty shader caches.

## RMW launcher, accounts and updates (December 2026)

The game and launcher are called RMW (Reborn Modern Warfare). File names of the project, the zip and the server stay CodMashUp, and `custom_user_dir_name` keeps the old save folder.

- `launcher/` is a .NET Framework 4.8 WPF program, one exe, nothing to install on Windows 10 and 11. `launcher/config.txt` holds the GitHub page (`repo=owner/name`) and the launcher's version. `tools/build_launcher.ps1` builds it and puts it on the desktop. Raise `version` when the launcher itself changes: it then replaces itself on every PC.
- Updates: `Core/Manifest.cs` cuts files where their content says so (about 130 KB a piece). A release holds only pieces no earlier release has, `manifest.gz` lists all of them, `update.txt` the version and notes. Earlier releases must never be deleted. `Core/Updater.cs` builds the new files beside the game from pieces that are already there and downloaded ranges, checks every piece by SHA-256 and swaps them in at the end.
- New game version: run the release steps, write `launcher/notes.txt`, then `tools/make_update.ps1` (`-Publish` uploads it with `gh`).
- Accounts: `sunset/accounts.gd` in the matchmaking server, messages `ACCOUNT {json}` on the same port, files in `user://accounts` on the server PC. The launcher sends a PBKDF2 key (600000 rounds), never the password. Stored are salted hashes of key and recovery code, and hashes of sessions. Five wrong tries block a name for 30 seconds and longer.
- Saves: the launcher syncs player.cfg, the class file, weapon_progress.cfg, find_game_stats.cfg and friends.cfg before the game starts and after it ends. If both sides changed, the player picks, and the other save is kept in `%LOCALAPPDATA%/RMW/saves`.
- Tests: `tests/accounts.gd`, `launcher/Tests` (`update`, `account`, `real`, `install`), `launcher/Tests/window.sh` (the whole window, with pictures) and `launcher/Tests/self.sh`.
