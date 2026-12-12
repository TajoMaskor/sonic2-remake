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

`LevelRun` now reaches the goal: **PASS** with 0 deaths at t≈28 s,
max_x≈6190. Route fixes applied to the demo level:

- opened the right wall of the closed shaft at x≈4720 (cells (296,-2) and
  (296,-3) erased);
- bridged the drop after the shaft on the lower route (floor at y≈48);
- the goal now stands on the lower route at **(6208, 34)** instead of the
  upper ledge at (5818, -398), which cannot be reached from the lower route.

The level still has a stacked upper route that is unreachable from the lower
one; a proper redesign with visuals is needed for a real two-path level.
