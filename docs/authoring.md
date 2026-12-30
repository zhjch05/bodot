# Author, check and replay a scene

Build the editor from the repository root on macOS with Metal and Blood 0.0.26.

```sh
mkdir -p out
blood build . -o out/bodot
./out/bodot --scene scenes/moonwater.bdsn
```

See [Scene v2](scenes.md) for the record grammar, Blood API, stable references and agent commands.

## Try a change

1. Select Juniper in the scene tree. In **Inspector**, search for `fps`. Click the filter icon for modified fields. Escape restores the normal view and the existing folds.
2. Hover the field and open **…**. Copy a console command or just the argument for `--set`. The stable ID `@juniper` survives renames and runtime slot changes. Paste component applies the copied fields to compatible objects in one undo step. Identity, derived transforms and entity links stay with their owners. **±** indicates mixed values. Typing one position coordinate preserves the others.
3. Open **Sprites** in the bottom dock. Choose a project image from `sprites/`. The arrows edit the first frame and show its grid or packed crop. Use **Problems** to check an entire animation or map. Click a diagnostic to frame the entity, including objects beyond the regular tree limit. Refresh after edits.
4. Use **View → Isolate selection** to restrict drawing and picking in this tab. **Exit isolation** or Play restores the full view. The saved scene, simulation and authored visibility stay unchanged.
5. Drag an axis and type a signed displacement, angle in degrees or scale multiplier. Enter or release commits the drag. Escape rolls it back. **View** switches between local and world axes for translation and rotation. Scale uses object axes. Cycle **Pivot** between individual origins, active object and selection mean. Change the three snap increments under **Tools**.
6. **Duplicate branch** includes descendants. Plain Duplicate copies the selection. Links between copies are remapped, external links stay attached and selected roots get the offset. Use **Reparent** in the tree menu or palette to search by name or slot. The console equivalents are `reparent #1 #2` and `reparent #1 none`. Parenting preserves position, quaternion and componentwise scale in Bodot’s transform model. It cannot represent shear. Cycles and singular parent scales are rejected. Hiding a parent affects the branch’s appearance and picking. Physics stays active.

## Save and recover

**Scene → Save As** opens Tools. Enter an unused name without the extension. **Save All** queues a snapshot for each dirty tab. A successful write marks only that document revision clean. Undo to it clears the dot. Play saves the pre-play scene. Stop restores it.

The primary editor window checkpoints layout and dirty scenes under `.bodot/` every 90 display frames, skipping open transactions. After an interruption, **Tools → Restore copies** opens dirty scenes under unused names. **Discard** removes the pending snapshot at the next checkpoint. Until you choose, the editor preserves the pending recovery file. Changes since the last checkpoint can be lost. Scripted windows, extra instances, direct game launches and stress viewers do not own the workspace files. **Reset layout** restores panel and snap defaults.

Scene names and text containing embedded quotes or line breaks use tagged literals such as `@"say %22hi%22"`. Percent signs in tagged strings use `%25`. Existing quoted Windows paths keep their literal backslashes. Use `ecs.quote` when generating commands.

## Validate and reproduce

```sh
./out/bodot check --scene scenes/moonwater.bdsn
./out/bodot shot --scene scenes/moonwater.bdsn --frames 24 \
  --set '@juniper atlas.fps=8' --out out/variant.png
printf '1 w down\n24 space down\n25 space up\n90 w up\n' >out/jump.txt
./out/bodot shot --scene scenes/roll.bdsn --ticks 0,24,120 \
  --input out/jump.txt --out out/roll
```

`check` reports errors without opening Metal. Repeated `--set` arguments apply in order to a disposable world. One argument contains a target and one assignment. A failed override aborts before writing any image. `--frames` uses the existing visual simulation. `--ticks` runs gameplay at 120 Hz, sorting unique requested ticks and replaying once. Tick zero is the initial state. Each input line applies before the given positive tick. Use letters, arrows, `space`, `enter` or `pad_a`. The sequence above writes `out/roll.0.png`, `out/roll.24.png` and `out/roll.120.png`, with adjacent `.txt` input records. A single tick uses the exact output path.

To drive a running editor from another terminal, use the same project directory.

```sh
printf 'set @juniper atlas.fps=8\nset #20 body.bounce=0.2\n' | ./out/bodot ctl atomic -
./out/bodot ctl play
./out/bodot ctl pause
./out/bodot ctl step
./out/bodot ctl stats
./out/bodot ctl stop
```

`atomic` fails the batch together and returns a nonzero status on error. `run` keeps successful lines. Step queues one tick while paused. Profiler and stats report rolling frame and GPU p95 in microseconds. Simulation time includes the frame’s updates. Cascade times individual physics ticks separately.

## Blood APIs and tests

- [Input and time](../engine/input.blood) expose held keys, press and release edges, typed `Actions` and integer-tick `Timer` values. A zero period disables the timer. Edges settle after the first simulation tick. Roll uses a 12-tick jump cooldown. [Game notices](../game/game.blood) remain readable through the end of the tick and clear at the next update. Score and the editor log consume them.
- [Motion](../engine/motion.blood) provides cubic easing and an analytic scalar spring. [Mesh builders](../render/mesh.blood) produce indexed geometry for a profile of revolution or an open circular sweep. Bake geometry once. The sweep assumes a nondegenerate path and does not repair self-intersections.
- Run `./demo/road-check.sh` after building. It checks both sample projects, edit and reload, viewport isolation and restoration on Metal, cadence, Stop, input replay, rejected overrides and Blender reload. The two GLBs come from [this Blender 4.3 script](../demo/export-reload.py). The intentionally truncated file checks retention of both rendered and collision geometry. Tests use the checked-in exports. Regenerating them requires Blender or its Python module.
- See [Cascade](../stress/README.md) for before and after measurements and the two visible stress projects.
