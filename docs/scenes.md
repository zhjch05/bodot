# BDSN scene files (v2)

Bodot stores scenes in `.bdsn` files with one record per line. The `scene 2` header identifies the format version. Run the game that owns the systems and assets so schema lookup includes game-specific components. The commands below use the standalone Cascade executable. The repository editor exposes the same verbs for its own scenes.

## Agent workflow

```sh
g=./out/cascade3d
f=scenes/cascade-3d.bdsn
"$g" scene schema
"$g" scene index "$f" paddle
"$g" scene get "$f" @left/rotor
"$g" scene patch "$f" @left/rotor paddle.speed=-180 >out/candidate.bdsn
"$g" scene check out/candidate.bdsn
"$g" check-play --scene out/candidate.bdsn
```

Nested fields use the entire dotted path after the component name. For example, `patch demo/left/rotor paddle.motor.limit=60` changes one property. The sibling `paddle.motor.enabled` retains its own source and inheritance policy. Use the same path with `scene origin`, `scene patch`, reset and inherit.

The schema is JSON. Field defaults use scene literal spelling, with a kind, range, choices and active variant. The index returns JSON objects with stable ID, display label and last defining record. A filter limits the index to members of a component. `get` prints one resolved record. `check` emits a JSON diagnostic and exits nonzero on failure. Always check exit status before using stdout. Preview commands such as `patch` and `apply` write to stdout. Only `scene commit` publishes changes to disk. Redirect to a different file to avoid truncating the input.

For multiple changes, write an overlay and validate the resulting scene in one call.

```sh
printf '%s\n' 'patch left/rotor paddle.speed=-120' 'patch right/rotor -reversible' >out/change.txt
"$g" scene apply "$f" out/change.txt >out/candidate.bdsn
```

For an open editor, use `ctl schema json`, `ctl index paddle`, `ctl get @left/rotor` and `ctl atomic` with commands such as `set @left/rotor paddle.speed=-120`. Atomic edits share one undo transaction. Scene records and live commands use the same keys and reflected values.

## Field origins and conflict detection

Use the game executable so the revision includes the game's typed scene assets. The following example changes a temporary copy of the Cascade level.

```sh
set -eu
g=./out/cascade3d
level=$(mktemp -d out/edit.XXXXXX)/cascade.bdsn
cp scenes/cascade-3d.bdsn "$level"
rev=$("$g" scene revision "$level")
"$g" scene origin "$level" @left/rotor paddle.speed
"$g" scene origin "$level" @left/rotor transform.scale
"$g" scene origin "$level" @rain/drop_100 body.bounce
printf '%s\n' 'patch left/rotor paddle.speed=-120' >"$level.patch"
next=$("$g" scene commit "$level" "$rev" "$level.patch")
"$g" scene origin "$level" @left/rotor paddle.speed
```

| Field | Effective source in the shipped level |
|---|---|
| `@left/rotor paddle.speed` | The Blood asset supplies the component default. The root patch sets `-95` on line 38. |
| `@left/rotor transform.scale` | The assignment comes from `blood:rotor`, even though the level changes its position. |
| `@rain/drop_100 body.bounce` | The `drop` template on line 2 of `scenes/drops.bdsn` sets `0.35`. |

`origin` returns JSON with the resolved value, revision and ordered `chain`. Each entry identifies the file, one-based line, record type, local target, token and action. Follow the last entry for the effective source. A component added through a sibling field can supply a `default`. A `reset` explicitly requests the reflected default. A `remove` clears earlier assignments. Implicit engine defaults use `schema` and line 0. Blood asset lines refer to the virtual BDSN returned by `Scene.text()`. The token keeps local references and the resolved value includes the instance scope.

For an open tab, use **Inspector → property menu → Copy field origin** or `ctl origin @left/rotor paddle.speed`. Both describe the current serialized scene, including unsaved changes. Its revision can differ from the file on disk. Use `ctl atomic` to keep live edits in the editor's undo history.

### Three-way merges

Obtain a revision **before** planning an edit. `scene revision`, file-based `scene origin` and successful `scene commit` calls save the root and its transitive mounted sources under `.bodot/bases/`. The digest includes the mounted Blood assets actually used. A missing or corrupt base blocks a stale commit. [Pin the base](#revision-retention) for a long-running job.

Try two writers against the same temporary copy created above. Both start from `next`.

```sh
printf '%s\n' 'patch left/rotor paddle.speed=-135' >"$level.left"
printf '%s\n' 'patch right/rotor paddle.speed=110' >"$level.right"
"$g" scene commit "$level" "$next" "$level.left"
"$g" scene commit "$level" "$next" "$level.right"
"$g" scene get "$level" @left/rotor
"$g" scene get "$level" @right/rotor
```

Bodot compares the base, the proposed result and the current file by scoped ID and reflected field. Each vector is one field. References use symbolic IDs. Disjoint changes combine, including separate properties of one entity. Identical edits converge. A conflicting commit exits nonzero and reports the first divergent field. For example, a third writer setting the left speed to `-160` against the same base receives the following response.

```json
{"ok":false,"message":"field conflict","id":"left/rotor","field":"paddle.speed","base":"-120.0","local":"-160.0","external":"-135.0"}
```

Read the latest origin and decide which change to keep before retrying. A stale commit checks the original authored records against changes on disk and replays compatible records onto the latest source.

`scene commit FILE REVISION PATCHFILE` accepts `entity`, `patch` and `omit` records, blank lines and comments. Writers in one project serialize on `.bodot/scenes.lock`. Bodot validates the merged result, checks disk contents again and publishes by atomic replacement. Success prints the new revision. Programs that bypass the lock can race the final check and replacement.

### Revision retention

Bodot keeps **64 recent unpinned bases per project** plus explicitly pinned revisions. The limit counts snapshots, so disk usage varies with the size of each root and its mounts. A revision lookup, file-based origin query or successful commit refreshes the returned base. Cleanup runs under the same project lock as commits. Open editor tabs carry their own base in memory.

For a long-running edit, pin the base when taking the snapshot. Release it when the work is complete.

```sh
rev=$("$g" scene revision "$level" --pin)
# Work against this snapshot and submit the edit.
"$g" scene commit "$level" "$rev" "$level.left"
"$g" scene unpin "$rev"
```

Use `scene pin REVISION` for an existing cached base. Pins are shared by digest and persist until explicitly released. Coordinate the release when multiple agents use the same base. A pin protects against automatic eviction. It does not lock the scene or prevent other agents from publishing. If a stale revision has expired, Bodot refuses the commit and leaves the file intact. Inspect the current scene and reconcile the intended edits before trying again.

### Structural edits and inheritance

A commit can create an entity, add or remove components, set individual fields, or omit an entity. Use a fresh scoped ID for an insertion. A symbolic link can point to another insertion in the same batch. The loader resolves links after collecting all records. A deletion that leaves a dangling link or a cycle fails before publication.

The following edits run on a temporary copy of Cascade 3D. Two writers start from one revision. The sensor refers to the existing left rotor and the second writer removes a marker on the right rotor.

```sh
set -eu
g=./out/cascade3d
level=$(mktemp -d out/structure.XXXXXX)/level.bdsn
cp scenes/cascade-3d.bdsn "$level"
rev=$("$g" scene revision "$level")
printf '%s\n' 'entity sensor "Sensor" parent.entity=@left/rotor hidden' >"$level.a"
printf '%s\n' 'patch right/rotor -reversible' >"$level.b"
"$g" scene commit "$level" "$rev" "$level.a"
"$g" scene commit "$level" "$rev" "$level.b"
"$g" scene get "$level" @sensor
"$g" scene index "$level" reversible
```

| Record | Effect |
|---|---|
| `patch left/rotor hidden` | Add a marker component |
| `patch right/rotor -reversible` | Remove the gameplay marker |
| `omit sensor` | Remove the entity and reserve its identity |
| `patch rain/drop_100 body.bounce=0.35` | Pin this value even if the template changes |
| `patch rain/drop_100 ~body.bounce` | Use the reflected schema default |
| `patch rain/drop_100 ^body.bounce` | Follow the template or mounted scene again |

All three bounce examples initially resolve to `0.35` in Cascade. After changing the drop template to `0.49`, only the inherited example follows it. A new schema default would instead affect the reset. The inspector offers **Pin current value**, **Reset property** and **Inherit property**. Preview the last operation without writing to the root using `scene patch FILE @rain/drop_100 '^body.bounce'`. The `mode` and `chain` fields of `scene origin` report the policy and its sources.

Inheritance resolves at the current document boundary. An entity follows its local template, and a mounted member follows the child scene's resolved value. Repeated patches in the same file share that boundary. Without an inherited assignment, the component supplies its default. Explicit edits to a mounted member stay in the parent file.

Bodot rejects conflicting insertions at one ID, delete versus edit, component removal versus edits to that component, and incompatible field policies even when the numeric results coincide. The same additions can converge. When both writers add the same missing component with different contents, reconcile it manually. New template definitions and mount declarations still require source editing. `scene apply` can validate those changes as a candidate.


### Incremental editor reload

Use `--watch-scenes` to poll the active BDSN tab and its mounted files every 60 frames. Dirty tabs participate after the edit transaction closes. Playback, typing and pending agent reviews pause automatic reload. Editor saves also attempt reconciliation if the root or a dependency changed. A conflict keeps the pending edits and history intact. Use `ctl conflict` for the latest report and `ctl scene` to inspect the proposed document.

The editor parses the incoming scene in scratch storage. With compatible slots it writes just the changed fields into the live world. Reordering remaps selection, isolation and field history by stable ID. Undo and redo keep compatible operations and omit writes superseded by external changes. For example, edit the left speed, change the drop template externally, then undo. The original speed returns and the updated bounce stays.

Structural reload remaps entity handles, captured component values, links, selection and compatible undo and redo operations. Pending deletions reserve handles so undo can restore them after an external insertion. The editor stops when it cannot safely remap references, overlapping component operations or incompatible variants. Rebuild the game to change Blood code.


## File contract

```text
scene 2 Level
// Shared component defaults
template motor mesh.shape=cube body.mass=0 paddle reversible
entity deck "Deck" mesh.shape=cube
entity left "Left rotor" :motor transform.position=(-3.8,2.7,0) paddle.speed=-95
entity right "Right rotor" :motor transform.position=(3.8,2.7,0)
entity hub "Hub" parent.entity=@left
patch right -reversible
```

| Record | Operation |
|---|---|
| `scene 2 ID` | First noncomment line of each document |
| `template ID [:base] fields...` | Define local reusable defaults before use |
| `entity ID ["display name"] [:template] fields...` | Declare a persistent identity |
| `mount SCOPE "scenes/sub.bdsn"` | Instantiate the file under a unique prefix |
| `mount SCOPE "blood:rotor"` | Instantiate an explicitly provided Blood asset |
| `patch ID fields...` | Update an earlier entity or a mounted member |
| `omit ID` | Suppress an earlier entity |

- Use ASCII letters, digits, underscores and hyphens in IDs. Slash separates scopes. Names are editable and may repeat. File order controls spawn order. IDs control links. A name change or reorder preserves symbolic references.
- A bare component adds defaults. A field assignment implies membership. Later layers replace individual fields. Use `-component` to drop the whole component and `~component.field` to return a field to its reflected default. Use `^component.field` to follow the inherited value again.
- Use `parent.entity=@base`, `joint.to=@anchor` or another reflected link field. References resolve after collecting entities, including forward references. A link inside a mounted file is local to that instance. A parent document can target `@left/rotor`. Use `none` for an empty link.
- Fields use the [game schema](systems.md). Vectors use parentheses, colors accept sRGB hex or linear triples, and text can be quoted with `ecs.quote`. Keep comments on their own lines. Use project-root paths under `scenes/` for mounted files.
- Installation supplies defaults and types before loading. Unknown keys, duplicate identities, invalid links, parent cycles, recursive mounts and out-of-range assignments fail loading. The previous world remains intact.
- The editor keeps the source and a baseline indexed by persistent identity. Saving records the difference as local patches, omissions and new entities. The editor and `scene commit` update matching assignments in the last local patch for an entity when all requested keys already exist there. Templates and mounted assets stay intact. Undo back to the original state restores the original bytes. Opening an edited document establishes a new baseline. Structural changes, new keys and complex batches can still add patch records.
- `scene fmt FILE` normalizes whitespace. `scene expand FILE` makes a self-contained resolved scene with symbolic references, intentionally flattening mounts and templates. `scene snapshot FILE` emits a slot-based diagnostic dump. `scene migrate FILE` turns command-style input into resolved v2 records. Review generated IDs before referencing them elsewhere.

## Blood authoring

```blood
fn rotor() -> engine.Scene {
    let scene = engine.Scene.new("Rotor")
    scene.add(engine.SceneEntity.new("rotor","Rotor")
        .with(engine.Transform { scale:math.Vec3.new(4.6,0.32,8.7) })
        .with(engine.Mesh {})
        .with(engine.Body { mass:0.0 })
        .with(components.Paddle {})
        .with(components.Reversible {}))
    scene
}
```

Use ordinary Blood parameters, loops and functions to construct scenes. `.with` reflects typed values. Use `.parent("id")` or `.link("joint.to","id")` for references. `scene.mount("left","blood:rotor")` composes a registered asset. `scene.text()` emits v2. `scene.instantiate(mut world)` resolves against the world's in-memory library without filesystem effects.

```blood
let app = bodot.Project.new("scenes/cascade-3d.bdsn")
assert app.add_scene("blood:rotor",rotor()) == ""
return bodot.launch_project(move app)
```

Call within the same providers as `bodot.launch`. Use `Project.new("blood:rotor")` for a code-only root. Types introduced by a typed scene are registered even without a system parameter. Blood assets are prepared by the host. Data files cannot execute arbitrary functions. Editing a mounted instance writes local overrides. Use Save As to export a directly opened Blood root.

For custom hosts use `app.load_scene(mut world,path)` with `std.sys.Fs` to load dependencies and the root atomically. For a live editor tab use `editor.reload_from(project)` to reconcile with the file. It returns an empty string on success or a diagnostic on failure.
