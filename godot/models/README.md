# Imported models

| File | What it is |
|---|---|
| `helga.glb` | Project Helga's SSTO hull: body, main wing and elevator, exported from XFLR5. Copied unchanged from `godot/assets/models/helga.glb` in [helga-flight-sim](https://github.com/Overby-Industries/helga-flight-sim) (commit `9a70f20`, Apache License 2.0). |
| `helga_hull.tscn` | Places `helga.glb` the way Aevoria's sockets expect. This is what `part_catalog.gd` loads. |

`farm/` holds the Greenhouse Bay's furniture and the parts of its astronaut,
copied unchanged from `godot/models/` in
[aevoria-space-station-farming](https://github.com/Overby-Industries/aevoria-space-station-farming)
(commit `a256ca6`, Apache License 2.0). The Blender scripts that build them
are in that repository.

## Replacing helga.glb

Sizes are in meters, the nose points at -Z and up is +Y.

The export has its origin at the tail of the body, and `helga_hull.tscn`
shifts it back by half the body length (18.288) so the nose is at -18.29 and
the tail at +18.29. Those are the `fore` and `aft` socket positions in
`part_catalog.gd`. If a new export has a different length or origin, change
the shift in `helga_hull.tscn` and the two sockets to match, then run the
tests (see [CONTRIBUTING.md](../../CONTRIBUTING.md)): one of them checks
exactly this.

No UVs are needed. Skins are projected onto meshes that have none.
