# Bot Arena

Open the Windows export or run `examples/bot_arena.tscn` in Godot. The blue marker is the player. Observation mode moves the player through the arena so the bots can react without input.

| Input | Effect |
| --- | --- |
| WASD or arrow keys | Take control and move |
| Tab or the top-right button | Switch between observing and playing |
| R | Reset positions and the tag counter |

Teal bots are patrolling. Red bots are chasing a visible player. Amber bots are searching their last sighting. The colored paths show the route each bot is currently following. The center wall blocks sight and can be bypassed at either end. A tag increments the counter. During manual play it also resets the player position, while the observation route keeps moving.

The original script at `gsc/arena/brain.gsc` runs in the C++ VM. It supplies the patrol routes, picks a waypoint, responds to sightings and remembers the last visible position for 2.5 seconds. Godot feeds the script positions and sight results, then follows the returned goal using grid pathfinding and collision checks. The arena exercises the new `foreach` and script method-call expressions when a bot picks up its patrol after a search.

This scene uses original demo AI. The current status of the separate T6 Bot Warfare project is in the [compatibility report](../COMPATIBILITY_REPORT.md).
