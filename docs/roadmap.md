# Bodot roadmap

## Next steps for agents and Blood games

Use [BDSN files and typed Blood scenes](scenes.md) together in standalone Cascade 3D for these checks. The embedded demo exercises the built-in schema. The standalone game also exercises discovered game types, two Blood mounts and a file dependency.

| Priority | Current limit | Proposed change and acceptance check |
|---|---|---|
| 1. Template and mount definitions | [Structural merging](scenes.md#structural-edits-and-inheritance) supports entity and component edits, pins, resets and inherited values. Definition changes still require editing source. | Reconcile template and mount edits by scope and dependency. Reject cycles and incompatible replacement of a referenced scope. |
| 2. Cache size | [Automatic retention](scenes.md#revision-retention) bounds the number of recent snapshots. Large mounted files can repeat across many revisions. | Measure disk usage on Cascade and evaluate shared content storage or a byte budget. |
| 3. Large schemas | [Growable component sets](systems.md#component-membership) support indices above 63. Sparse pool lookup still scans type paths. | Profile large mixed worlds and measure an indexed pool lookup against the current implementation. |

Blood scene functions run when the game constructs its assets. Changing those functions requires a rebuild. Keep data files declarative. Measure parsing, dependency resolution and world construction separately on Cascade before adding a binary cache.

## Completed milestone

**First milestone — make a scene safe to edit, save and replay.** Use Moonwater and Roll as the two acceptance projects. A creator should be able to duplicate a connected object, change a property, undo back to a clean file, and reproduce a gameplay bug one tick at a time.

**Implementation status** — P0 covers the eight quick wins below. P1 covers R1–R6, E1–E7 and D1–D7. The scoped workflows are implemented. See [the guide](authoring.md), [executable acceptance checks](../demo/road-check.sh) and [Cascade results](../stress/README.md). The tables retain the original design brief and planning estimates for traceability. The larger gaps below remain future work.

## Original milestone plan

Each row is small enough to review independently. Estimates in days are for the bounded scope in the last column.

| Order | Area | Change | Days | Why now and how to verify |
|---:|---|---|---:|---|
| 1 | Engine | Lossless scene strings | 1–2 | [Value formatting](../ecs/value.blood) substitutes apostrophes for quotes. [Scene names and tokenization](../engine/command.blood) also assume unescaped quotes. Use one reversible encoding for names and fields. Preserve old literal backslashes. Round-trip quotes, paths, line breaks and Unicode through save, load and commands. |
| 2 | Editor | Undo-aware save points | 0.5–1 | [Undo and redo](../editor/app.blood) both increment the revision. Track the saved history state per tab with a unique identity. Save → edit → undo must be clean. Redo and a different branch at the same depth must be dirty. Failed saves must leave the marker alone. |
| 3 | Engine | Atomic command batches | 0.5–1 | [ctl run](../editor/link.blood) currently commits successful lines even after an error. Add an explicit atomic mode using [history rollback](../ecs/history.blood). A bad middle command leaves the scene, selection and undo stack unchanged. Keep existing best-effort mode explicit for compatibility. |
| 4 | Editor | Inspector search and changed-only filter | 0.5–1 | [Inspector](../editor/inspector.blood) already enumerates fields, compares defaults and offers reset. Search component and field labels, show matching groups without changing saved folds, and clear the filter with Escape. Include modified transforms even where reset is currently hidden. |
| 5 | Engine | Input release edges and bounds | 0.5–1 | [Input](../engine/input.blood) tracks held and pressed keys. Add release events, guard reads above key 127, and keep edges until the first simulation tick. Test a tap between ticks, repeat events, loss of focus and two ticks in one frame. |
| 6 | Editor | Frame and GPU p95 in Profiler and ctl | 0.5–1 | [Profiler](../editor/dock.blood) has rolling samples and [Cascade](../editor/stage.blood) computes p95. Reuse one percentile function. Show sample count and units. Keep physics tick time distinct from whole-frame simulation time. Test empty, warm-up and spike windows. |
| 7 | Engine | Fixed-tick timers | 0.5–1 | Add plain Blood values for one-shot and repeating timers. Return completion count and preserve the remainder. Test pause, restart, exact boundaries and multiple expirations. Use a real cooldown in a sample before expanding the API. |
| 8 | Editor | Remember layout and snap increments | 1–2 | [Forge](../editor/forge.blood) already saves panel state during reload. Extract preferences without serializing worlds. Expose the [hard-coded increments](../editor/gizmo.blood) for translation, rotation and scale. Restore on normal launch, clamp to the current window and offer Reset. |

**First five engineer-days.** Start with 1–3. Pull in 4 and 5 as capacity allows. The first five total 3–6 days. If only one engine and one editor change fit, ship 1 and 2. All eight quick wins total 5–10 days if delivered together.

## What Bloodshot and Blender change

**Keep the first five days. Move validation and reproducible captures ahead of expanding the gameplay API.** Bevy remains the reference for simulation and Godot for project workflows. Use Bloodshot for Blood API design, automation and visual checks. Use Blender for precision editing and asset handoff.

Bloodshot’s [architecture](https://github.com/anomalyco/bloodshot/blob/dev/ARCHITECTURE.md) separates verification from GPU and file operations. Its [Celadon example](https://github.com/anomalyco/bloodshot/blob/dev/src/examples/flagship/celadon.blood) exposes typed lighting and material controls. Its [editing guide](https://github.com/anomalyco/bloodshot/blob/dev/docs/editing.md) describes overrides scoped to a single render. Adapt these patterns through Bodot’s existing reflection and commands. The [dev README](https://github.com/anomalyco/bloodshot/blob/dev/README.md) targets Blood 0.0.23 and warns of API changes. Bodot targets 0.0.26. Treat library reuse as unverified until a small example builds and meets a frame budget.

### Recommended sequence after the first five changes

1. Pull **E1** forward. Let the engine validate a loaded world without file or GPU access. The host adds file and image checks. One diagnostic format feeds the CLI and **D2**.
2. Ship **R1 + R2** together, estimated at 1.5–3 days beyond E1. Both use the same typed assignment. This gives artists and agents a fast way to compare changes before adding presets or a timeline.
3. Pair **E2 + D3** with **R3**. A film frame can be evaluated independently in Bloodshot. A game tick depends on previous inputs and contacts. Replay from an initial world and recorded inputs. Defer random seeking and snapshot caches until replay agrees.
4. Then choose **R4** for frequent scene authoring, **R5** for crowded levels or **R6** for a team exchanging model assets. These are independent. Items 6–8 in the quick-win table can still ship separately.

| ID | Proposed change | Days | Smallest useful result and regression check |
|---|---|---:|---|
| R1 | Temporary overrides for `shot` | 1–2 | Accept repeated `--set` arguments containing a target and assignment through [the shot host](../editor/main.blood). Apply to a scratch world before simulation using the parser from [engine commands](../engine/command.blood). Reject unknown fields, invalid values and missing targets before rendering. A failed override produces no image. The source file and live editor history stay untouched. |
| R2 | Copy property as command | 0.5–1 | Adapt Blender’s [Copy Data Path](https://docs.blender.org/manual/en/5.0/interface/controls/buttons/menus.html) to the [inspector](../editor/inspector.blood). Offer a full `set` command for the console and a target plus assignment for `--set`. Round-trip a quoted label and a material field through R1. Use the entity slot for this scene revision only. Avoid promising persistent identity across edits. |
| R3 | Capture a small set of ticks | 1–2 | After E2, accept tick numbers, replay once in ascending order and write separate PNGs with tick and input metadata. Compare tick 120 alone and in a sequence on the same machine. Start with Moonwater’s landing and Roll’s jump. Keep the existing display-frame capture available. |
| R4 | Type a precise gizmo delta | 1–2 | Adapt Blender’s [numeric input](https://docs.blender.org/manual/en/5.2/scene_layout/object/editing/transform/control/numeric_input.html) to the active [axis drag](../editor/gizmo.blood). Enter a signed distance, degrees or scale factor. Enter commits once, Escape restores the original poses. Cover XY and 3D. Preserve existing shortcuts and inspector number entry. |
| R5 | Isolate selection in the viewport | 2–3 | Adapt Blender’s [Local View](https://docs.blender.org/manual/en/latest/editors/3dview/navigate/local_view.html). Share a temporary per-tab filter between drawing and picking. Show an obvious exit control. Preserve authored hidden flags, physics, undo history and saved data. Verify both render paths and exit isolation on Play. |
| R6 | Blender-to-Bodot import check | 0.5–1 | Use Blender’s [GLB export](https://docs.blender.org/manual/en/dev/addons/scene_gltf2.html) and the existing [model reload path](../editor/models.blood). Test one small authored fixture with known dimensions, facing direction and material. Verify a re-export replaces the rendered and collision geometry, and a broken export keeps the previous asset. Defer a live bridge. |

**R1 + R2 workflow.** Copy the frame-rate assignment from Juniper in the current [Moonwater scene](../scenes/moonwater.bdsn), change the value and capture a variant.

```sh
./out/bodot shot --scene scenes/moonwater.bdsn --frames 24 \
  --set '#20 atlas.fps=8' --out out/juniper-fast.png
```

The acceptance script compares the original Moonwater image, the override and a fresh render without the override. Entity slots are local to a scene revision. Persistent identity belongs with reusable scenes.

[Indexed procedural mesh builders](../render/mesh.blood) support individual lathes and circular sweeps. A modeling workspace, timeline, live Blender bridge and offline rendering remain outside this milestone.

## Next engine work — Bevy as the reference

Bevy separates fixed gameplay updates from display updates, tracks button transitions and exposes timers that count multiple completions. These behaviors fit Bodot’s current clock and plain data structures. [FixedUpdate](https://docs.rs/bevy/latest/bevy/app/struct.FixedUpdate.html), [ButtonInput](https://docs.rs/bevy/latest/bevy/input/struct.ButtonInput.html), [Timer](https://docs.rs/bevy/latest/bevy/time/struct.Timer.html)

| Order | Deliverable | Days | Scope and exit test |
|---|---|---:|---|
| E1 | Scene diagnostics and a headless check command | 1–2 | Reuse [load](../engine/command.blood) and reflection. After all forward references resolve, report dangling links, parent cycles, missing required components and invalid atlas IDs. Check asset paths and image bounds in the host. Report entity, field and severity. Exit nonzero for errors without opening Metal. |
| E2 | Shared gameplay tick and explicit simulation capture | 2–3 | [Play](../editor/app.blood) runs game update, physics, game after and input settlement. [Shot](../editor/shot.blood) calls [engine.step](../engine/systems.blood), which rounds display time to at least one physics tick and skips game hooks. Extract a game-aware driver above engine. Keep the existing visual capture mode. Add exact tick counts from the same initial state, including zero. Compare Roll and Moonwater at tick 120 under different display cadences. |
| E3 | Named actions | 1–2 | After 5, move jump, restart and movement bindings out of [Roll](../game/game.blood). Start with typed actions and a small binding table. Keyboard, pad and scripted input must agree. Releasing one of two held bindings keeps the action down. Defer an interactive rebinding UI. |
| E4 | Safe hierarchy operations | 2–3 | Reuse E1 validation. Provide a command to change or clear a parent while preserving world pose. Reject cycles and non-invertible transforms before mutation. Test rotated parents, non-uniform scales, undo and child colliders in both dimensions. Document what the transform representation can preserve. |
| E5 | Clone a selection with internal links intact | 2–3 | [Duplicate](../editor/app.blood) currently replays each entity’s scene line and offsets each copy. Allocate all copies first, remap reflected entity links in a second pass, retain live external targets and offset only selected roots. One undo removes all copies. Test a joint pair and a parent with children. |
| E6 | Inherited visibility | 1–2 | After E4, derive effective visibility alongside [transform propagation](../engine/systems.blood). Drawing and picking must agree in 2D and 3D. Showing a parent preserves a child’s own hidden state. Keep collision participation independent. |
| E7 | Tick-scoped gameplay messages | 1–2 | Start with a typed buffer for pickup and damage notifications. Define when readers see and clear messages, including two ticks per frame. Keep physics contacts and editor history separate. Add it when two consumers need the same event. |

Bevy’s parent relationships and entity mapping are useful models for E4–E6. Reuse Bodot’s generation-checked entities, reflected link fields and column stamps. Keep a general scheduler, runtime plugin registry and new ECS storage out of this milestone. [ChildOf](https://docs.rs/bevy/latest/bevy/ecs/hierarchy/struct.ChildOf.html), [MapEntities](https://docs.rs/bevy/latest/bevy/ecs/entity/trait.MapEntities.html), [Messages](https://docs.rs/bevy/latest/bevy/ecs/message/struct.Messages.html)

## Next editor work — Godot as the reference

Godot’s inspector supports filtering, its editor can restore layouts, and its node API offers reparenting with global transforms preserved. Use these as workflow targets. [Inspector Dock](https://docs.godotengine.org/en/stable/tutorials/editor/inspector_dock.html), [Editor layouts](https://docs.godotengine.org/en/stable/tutorials/editor/customizing_editor.html), [Node.reparent](https://docs.godotengine.org/en/stable/classes/class_node.html#class-node-method-reparent)

| Order | Deliverable | Days | Scope and exit test |
|---|---|---:|---|
| D1 | Save As and Save All | 1–2 | After 2, bind each queued save to the correct tab, snapshot and revision. [The current save handler](../editor/main.blood) reads the active world when the queue drains. Protect existing files and other open tabs. Save the pre-play world. A failed tab stays dirty. |
| D2 | Problems list with jump to entity | 1–2 | After E1, surface the same diagnostics in the dock. Select and frame the affected entity, including one outside the first 300 [tree rows](../editor/tree.blood). Refresh on relevant edits or explicit validation, never by scanning every display frame. |
| D3 | Pause and advance one simulation tick | 0.5–1 | After E2, expose Step in the toolbar, palette and ctl. Remain paused, advance exactly 1/120 s, update contacts and transforms once and preserve Stop’s original snapshot. |
| D4 | Mixed values and component copy/paste | 2–3 | After 3 and 4, show common fields and an explicit mixed state. Write only the edited axis. Paste compatible fields in one transaction. Exclude identity, derived fields and links until remapping is available. |
| D5 | Reparent and duplicate branch | 1–2 | After E4 and E5, add a searchable parent picker and explicit Duplicate Branch action. Use the same commands from the palette and tree. Follow with drag-and-drop after the semantics are tested. |
| D6 | Crash recovery for dirty tabs | 2–3 | After 1, 2 and D1, atomically write separate recovery snapshots when edits settle. Offer restore or discard after an interrupted session. Never overwrite source scenes or recover play-mode mutations as authored edits. |
| D7 | Sprite browser and frame preview | 1–2 | Extend [asset loading](../editor/models.blood) and the [inspector](../editor/inspector.blood) with file selection and a grid or packed-frame preview. Use the same layout as rendering. Flag missing and out-of-bounds regions. Start with a picker before a full asset database. |

For the second milestone, connect **E1 + D2** to the capture workflow above. After **E2 + D3**, use **E4 + E5 + D5** for reusable scene branches. D1 can proceed immediately after save points. Godot’s action mapping and undo model also inform E3 and D4. [InputMap](https://docs.godotengine.org/en/stable/classes/class_inputmap.html), [UndoRedo](https://docs.godotengine.org/en/stable/classes/class_undoredo.html)

## Larger gaps to schedule separately

1. **A playable build outside the editor and basic sound effects.** Start with one macOS player and one sample game. Budget separately for packaging assets, locating project files, device setup and resource lifetime. Move this first if the next goal is distributing a game.
2. **Reusable scenes and prefabs.** Start with one-shot scene insertion after E5. Linked instances need stable identity, overrides and reload rules. Keep cross-file links out of the first clone operation.
3. **A content workflow that scales.** Add asset dependency tracking, move/rename repair, a virtualized scene tree and tile painting when projects outgrow file pickers and text maps.
4. **Specialized runtime systems.** Choose character movement, skeletal animation, navigation or additional platforms against a specific game. Each needs its own acceptance scene and performance budget.

## Release checks

- Run the affected Blood package tests. For shared scene changes, exercise both [Moonwater](../scenes/moonwater.bdsn) and [Roll](../scenes/roll.bdsn) through edit, save, reload, play and stop.
- Keep legacy scene fixtures. Confirm invalid input leaves the current world untouched. Exercise branch undo, agent rollback and stale entity generations when editing references.
- For frame-loop or ECS changes, compare both [Cascade workloads](../stress/README.md) against a saved baseline. Report median and p95, frame time, contacts and events. Investigate repeatable shifts and inspect image differences. Keep editor-only work outside the physics benchmark.
