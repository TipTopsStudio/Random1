# Implementation status

The first milestone runs original T6-source fixtures through the C++ bytecode VM within Godot. An independent T6 PC compiler accepted both source files. Headless editor integration and the Windows x64 release export exercised discovery, compilation, linking, calls, thread suspension, event resumption, and script-controlled scene behavior.

| Area | Status |
| --- | --- |
| Native runtime | Working source subset with isolated link failures, limits, events, arrays, vectors and source-mapped errors |
| Godot addon | Windows x64 debug and release DLLs, directory scanner, node lifetime bridge and raw-source export |
| Editor dock | Enabled. Source browser, filter, compiler and linker diagnostics, run/pause/stop, thread inspector and one-instruction execution |
| 3D demos | Training Range has first-person player controls, two GSC-driven enemies, wall cover and four skill levels. Bot Arena and the earlier score demo remain available. |
| Attachments | All 15 assault rifles and 12 submachine guns take two of the 7 to 10 attachments from their own game. The five shotguns take 4 or 5 kinds, with long barrels from Black Ops II; the Model 1887 is a secondary and holds one. The seven light machine guns take 7 or 8 kinds, including infrared scopes on the HK21 and RPK and the hybrid optic on the LSAT. The eight sniper rifles take five: ACOG, silencer, FMJ, extended mags, and a thermal scope (MW2, MW3), infrared scope (PSG1) or variable zoom (DSR 50, Ballista). The five handguns take one attachment each: silencer, FMJ, tactical knife, extended mags and akimbo on the Desert Eagle and P99, the same without extended mags on the .44 Magnum, and upgraded iron sights, suppressor, FMJ, extended mags and dual wield on the CZ75 and M1911. The M93 Raffica and FMG9 take one of red dot, FMJ, silencer, extended mags and akimbo, offline, online and in replays. Other weapons have none yet. |
| Weapon pickups | Everyone who dies leaves their weapon. The interact key swaps it with the gun in hand, and walking over a weapon you carry takes its ammunition. Offline and online. Off in the party modes, where the mode decides the weapon. |
| Bot classes | Every bot gets one random class for the whole match: primary and secondary with attachments and camo, three perks, frag or claymore, flash or stun. Online all computers see the same classes. |
| Infected | Find Game, custom games and online, 18 players, 10 minutes. One of 15 classes for all survivors, an empty .44 Magnum with a tactical knife for the infected. |
| Deathmatch bots | Raid the enemy house and yard along the sides of the street when they know of no enemy. |
| Custom games | Everything unlocked, all perks Pro, ten classes of their own, no progress. |
| Basic classes and tokens | Four fixed classes below level 4, then 5 to 10 slots. Each prestige gives a token that unlocks one item for good. |
| Unlock levels | Weapons, perks and equipment open with the player level, in the order of UNLOCKS in progress.gd. A prestige locks them again and resets weapon levels; camos and Pro perks stay. |
| Camouflages | 17 finishes of MW2, MW3, Black Ops II and Black Ops III on all 57 weapons: in hand, third person, on other players, in killcams, on the ground and in the menus. Afterlife, 115 and Dark Matter move. |
| Perks | 15 perks with Standard and Pro effects, in three tiers, with the icons of MW2, MW3, Black Ops and Black Ops II. Bots carry none. A bot calls a UAV every third kill in one life, and bots turn towards close footsteps, so Ghost and Ninja matter offline. |
| Knife swings | Bots and other players swing a visible knife. A bot hits 0.35 s into the swing, later than your own knife, and killcams show it. |
| Bot Warfare | Both mod files compile. VM-local dvars, structs and other helper natives have reduced link diagnostics. Game-library and host API links remain open. |
| T6 objects | PC object signature recognized, execution unavailable |
| Remaining | Full T6 language, native and gameplay API, Bot Warfare, multiplayer, Zombies, source breakpoints, reference-engine behavioral checks |

Find Game lists Team Deathmatch, Free-for-All, Domination, Gun Game, Sticks and Stones, One in the Chamber and Infected, each with its own lobby, on a PLAYERS and a WITH BOTS tab. With Bots fills the lobby after 25 seconds and counts down 10. Players who join replace a bot, in the lobby or during the match.
| Player rank | 80 levels and 10 prestiges on the given XP table, earned in Find Game. Kills, headshots, assists, captures, medals and a match bonus give XP. Rank badges in the menu, lobby, Barracks and scoreboard, and an XP bar in matches. |
| Wall shots and collaterals | Every gun, for players and bots, shoots through thin walls, windows, vehicles and people. Depth depends on the weapon class, the material and FMJ. Collateral medal for two kills with one bullet. |
| Weapon progression | Weapon levels up to 31 (five times the first XP table), attachments and camouflages unlocked by level and challenge, and a challenge for each of the 15 Pro perks. Shown in Create a Class, with cards in matches. |

| Online match feel | Everyone sees every killstreak, the killcam shows the killer's sights and scope, levels update live, and the same people stay in the lobby for the next match. |

| Killcam contents | Equipment, knives, killstreak devices and effects of the killer appear in killcams. The viewer's own tablet or device is put away first. |
| Find Game pace | 45 seconds between matches, separate start spots for everybody, classes that keep their weapons after an unlock. |

| Launcher | RMWLauncher.exe: accounts with sign in, recovery code and synced progress, install, one-click update from GitHub releases, repair, patch notes, players online, updates itself. Needs a public GitHub page in launcher/config.txt. |
