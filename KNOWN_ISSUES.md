# Known issues

- The VM executes the supported source subset. T6 object decoding, most T6 native methods, multiplayer rules, Bot Warfare gameplay and Zombies are open.
- Native behavior has project tests and a T6 PC source compiler check for the examples. Exact runtime behavior has no recorded comparison against the original T6 VM.
- The per-thread instruction limit counts lifetime instructions. Scripts intended to persist indefinitely need a different budget policy before using the defaults in long matches.
- The shared array and struct heap counts cells and objects. String lengths, local/field counts, dvar counts, thread counts, operands and recursion are separately limited. A global byte-accurate memory cap is open.
- GDScript observes array returns as opaque IDs and entity returns as dictionaries. Script Vector3 values map component for component. Gameplay coordinate conversion requires a dedicated adapter.
- The debugger reads active frames and locals and can run one scheduler instruction. Breakpoints, source-level step over and step out, entity inspection in the dock and remote player debugging are open.
- Imports compile on editor scan or an explicit API call. The source browser lists functions for compiled files; parse failures appear in the compiler diagnostics.
- Assault rifles, submachine guns, shotguns, light machine guns, sniper rifles, handguns and machine pistols have attachments. Launchers and the remaining weapons show NONE FOR THIS WEAPON.
- With a Black Ops or Black Ops II under-barrel weapon selected, aiming keeps the hip pose, as in those games. The crosshair stays on screen.
- Bots do not pick weapons up, and their classes leave out underbarrel weapons, akimbo, fire modes and the equipment they cannot use. Marathon, Scavenger, Quickdraw, SitRep and Blast Shield's flash protection do nothing for them, and they have no Pro perks.
- Online, two players who press the pickup key at the same moment can both get the weapon. Fallen weapons of other players always hold a full magazine and one spare, because the relay does not carry ammunition counts.
- tests/tdm_spawns.gd (Domination layout) and tests/replay_240.gd (buffer budget) stop on an assertion. They did the same on commit f93b237, before attachments. tests/match_finish.gd predates the 121-frame live finish and also stops early.
- The shipped addon binaries target Windows x64. Other platforms need matching build and dependency configurations.
- Some submachine gun attachments change only the numbers, because their game has no part for them: the PDW-57 foregrip, the MPL and shotgun extended magazines, every long barrel, and rapid fire.
- Modern Warfare 3 has no thermal aiming pose for the MP7 and PM-9. The game shifts the plain pose to line the scope up (AIM_SHIFT in sunset/attachments.gd).
- Online poses do not say which akimbo gun fired, so replays alternate the two hands.
- Black Ops has no suppressed HK21 or RPK. They borrow the Galil's and the AK-47's suppressor and their range cut.
- The infrared scopes are modelled on the player's side only. Other players see their far side from the inside.
- Only the PSG1 has a model for its longer magazine. The other sniper rifles just hold more rounds.
- Modern Warfare 3 has no aimed shot for the MSR and L118A with an ACOG, so they use the push of the Intervention's.
- A suppressor does not lower the DSR 50's damage, as in Black Ops II.
- The Desert Eagle and .44 Magnum never had a suppressor in Modern Warfare 2. They use the USP's model, sound and loss of range.
- The Desert Eagle, P99, M93 Raffica and FMG9 have no longer magazine model. They just hold more rounds.
- Dark Matter is a recreation. Black Ops III is not installed, only its mod tools, so its own textures could not be exported.
- The change class screen in a match shows the name and pattern of a camouflage, but the plain picture of the weapon.
- Everybody in an online match needs this version or later: older copies read a camouflage as a wrong view angle.
- Perk text that has nothing to act on yet: Nova Gas, Tactical Insertions, Sentry Guns and deathstreaks are not in the game. Tactical Mask therefore only works through its Pro effect.
- Black Ops II has no Pro perks. The star of Toughness was drawn around its original picture.
- The fuse of another player's grenade is judged from when it was first seen, so a cooked grenade that is thrown back can show a little more time than it had.
- Other players do not see the tactical knife in your hand until you swing, and then they see the ordinary knife. The game's own world models do not have it either.
- Black Ops has no suppressed handgun sound, so the CZ75 and M1911 use its suppressed rifle shot.
- The mode lobbies need a matchmaking server of the same version. With an older server the PLAYERS tab keeps retrying, and WITH BOTS starts an offline match. Copy the new CodMashUp.exe to the server's folder and restart it.
- Nuketown is the only map, so the lobby hides VOTE TO SKIP MAP. It appears and the maps rotate once `MAPS` in sunset/loadout.gd has a second one.
- Nobody joins a With Bots match in its last minute or close to the score limit. They get a new lobby.
- The XP table names no player XP per action. The game gives 100 for a kill, 50 more for a headshot, 20 for an assist, 200 for a flag, 50 to 100 for medals and a match bonus by time played and level (PLAYER_XP and match_over).
- Ranks need a matchmaking server of this version. Progress is kept on each player's own computer, so the server cannot check a rank.
- The RPG-7, crossbow and ballistic knife have no weapon levels or camouflage challenges. Their finishes are open except Dark Matter.
- Wall depths and the force lost behind walls and people are this game's own values. Bots do not aim at enemies they cannot see, but their bullets go through walls too.

- Infected: bots carry frag grenades or claymores and flash or stun grenades in place of equipment they cannot use, and Scavenger does nothing for them. The second weapon of the infected class exists in the data but can never be drawn. Private lobbies still hold 12 people, bots fill the rest up to 18.

- Shared killstreaks, live levels, staying in the lobby and the instant respawn need a matchmaking server of this version and the same game version for everybody.
- Find Game PLAYERS lobbies still need six players for the next match. A custom party closes when its host leaves during the match.
- The bots' walking speed stays the same on every difficulty.

- The first load of a match still takes several seconds, longest on a computer that has never run the game. The longest pictures after that were about 50 ms during the countdown.
- The 45 second wait is for Find Game lobbies. In a party or custom game the host starts the next match.
- Freezes were measured on one computer with empty shader caches. Slower graphics cards and play over the internet were not measured.
- A bot hits a player who lies down about as often as one who stands.

- The launcher has no GitHub page yet (`repo=` in launcher/config.txt). Until then it cannot install or update the game. Downloads from GitHub itself were not tested, only from a local stand-in.
- Accounts live on the host PC. While its matchmaking server is off nobody can sign in for the first time; players who are signed in can play and sync later. Back up `user://accounts`.
- Progress in an account comes from the player's PC, so it can be edited, as before. Online lobbies do not check the account behind a name.
- The launcher is not signed. Windows SmartScreen can warn on the first start.
