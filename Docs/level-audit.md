# Level audit (Sakura Hill / DemoZone2D)

Generated headlessly with `Game/tools/LevelAudit.tscn` and `Game/tools/LevelRun.tscn`
(Godot 4.4.1, no rendering). Re-run them after changing the level:

```bash
godot --headless --fixed-fps 60 --path . res://Game/tools/LevelAudit.tscn
godot --headless --fixed-fps 60 --path . res://Game/tools/LevelRun.tscn
```

## Collision ownership

- The only layer that actually carries the player is `Tiles/CollisionLayer`.
- `VisualLayer FG`, `VisualLayer BG` and `VisualLayer BG2` are decoration. Their
  per-tile polygons do not support the player (with the CollisionLayer disabled
  the player falls out of the world), so their collision is now disabled.
- The CollisionLayer had a `position = Vector2(1, 0)` offset against the
  graphics; the offset was removed.

## Floor scan (downward raycast every 8 px)

- **No gaps**: a solid surface is found across the full level width
  (x -256 … 6368). There is no spot where the player can fall through the
  collision floor along the main vertical scan.
- 14 ledges going down (normal drops).
- Step-ups (surface rises by more than 24 px between two samples):

| x | rise |
| --- | --- |
| 760 | 82 |
| 1000 | 48 |
| 1096 | 48 |
| 1576 | 253 |
| 1864–1872 | 128 |
| 2808 | 48 |
| 2936 | 48 |
| 3192 | 48 |
| 3464 | 387 |
| 3704 | 384 |
| 4152 | 560 |
| 4408 | 606 |
| 5224 | 320 |
| 5448 | 528 |
| 5672 | 80 |
| 6344 | 528 |

The 48 px entries are the 3-tile steps the autopilot clears with a jump.
The very large values are places where the vertical scan hits an upper
platform edge, so they are not necessarily walls for a player on the lower
route.

## Collision without a visual tile

287 of 1138 collision cells have no tile in any visual layer at the same
coordinates. This is expected from the authoring style: the CollisionLayer is a
coarse solid approximation and the visual layers are sparse decoration. It means
some collision is invisible, not that it is wrong; spots that actually block the
player are listed below.

## Autopilot run (right + jump when blocked + spindash + rollback)

The bot passes the 48 px steps at x≈1000, 1096, 2808 and 2936 by jumping,
gets permanently blocked around **x≈4720, y≈-90** and maxes out at
**x = 4726** out of the goal at x = 5684. No deaths before that point.

A rollback heuristic (run left for 1.2 s when blocked for 6 s) is also in
`level_run.gd`; it re-enters the shaft from different heights but cannot get
out, so this is a level-geometry dead end, not a tuning problem.

Known blockers to look at manually:

- x≈4720: closed shaft. The right wall spans several tiles and the only
  openings are higher than the jump height, so once the player drops in there
  is no way back up.
- The route beyond x≈4720 is unverified because the bot cannot pass this point.
