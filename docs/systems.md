# Typed systems in Blood

The game registers ordinary Blood functions using typed query bindings. Blood checks callback parameters, and Bodot infers the read and write sets from the bindings at startup. There is no source preprocessor or generated system file.

## Configure a game workspace

Follow [the runtime export instructions](guide.md#use-bodot-from-a-separate-game-workspace). The game owns the `components` and `resources` packages alongside `src` and `scenes`. Keep both packages even when empty. Declare direct dependencies for every package referenced by the executable, including `bodot`.

## Introduce a component from any typed system

Put the type beside the system that uses it. The [component derive](../ecs/component.blood) supplies defaults and field reflection. Add `Copy` only for types that support it. Components and resources must own their stored data. If a derive flags a field that may borrow, store an owned value such as `str` and borrow it in the system.

```blood
namespace cascade3d

@derive(Copy, ecs.Component)
struct Boost { amount: f32 = 0.0 }

@derive(bodot.IntoSystem)
fn charge(mut boost: Boost, motor: Paddle) {
    boost.amount += motor.speed
}
```

Register `bodot.schedule(charge_system)` in the schedule. Bodot discovers `Boost` while inspecting that system. A second file can introduce another component independently.

```blood
namespace cascade3d

@derive(Copy, ecs.Component)
struct Brake { amount: f32 = 0.0 }

@derive(bodot.IntoSystem)
fn brake(mut drag: Brake) { drag.amount += 1.0 }

@derive(bodot.IntoSystem)
fn accelerate(boost: Boost, drag: Option<Brake>, mut body: engine.Body) {
    body.turn.z = boost.amount
    if drag is .Some(value) { body.turn.z -= value.amount }
}
```

When all three systems are installed in this order, `charge` and `brake` can run together. `accelerate` waits for both. Its optional read still creates a dependency.

Discovery registers access. Entity membership is separate. In a startup callback or other code with a mutable world, call `w.attach(entity, Boost { amount: 10.0 })` to give one rotor a boost. Use `w.component(entity, Boost {})` to read a copy and `w.detach(entity, Boost {})` to remove it. Systems never add a missing required component implicitly.

## Scene editing and reflection

`Project.install` collects [component descriptions](../ecs/schema.blood) from installed systems, including optional parameters, groups and typed filters. Each description includes the type path, scene key, fields, defaults and editor attributes. The launcher builds a world from these descriptions before parsing the first line of a scene. Components can live in the executable or in the shared components package. For example, Cascade defines a motor inside its paddle component.

```blood
namespace cascade3d

@derive(Copy)
pub struct Motor {
    @ecs.Reflect(min: "0", max: "360") pub limit: f32 = 360.0,
    pub enabled: bool = true,
}

@derive(Copy, ecs.Component)
pub struct Paddle {
    @ecs.Reflect(min: "-360", max: "360") pub speed: f32 = 95.0,
    pub motor: Motor = Motor {},
}

@derive(Copy, ecs.Component)
pub struct Reversible {}
```

The [Scene v2 format](scenes.md) uses stable IDs. A field assignment adds the component. A bare key adds a marker or a component with its defaults.

```
scene 2 Test
entity rotor "Rotor" body.mass=0 paddle.speed=-95 paddle.motor.limit=60 reversible
```

The [reflection derive](../ecs/reflect.blood) follows concrete nested structs in declaration order. Each leaf contributes one dotted field with its own default, range and editor widget. Set `@ecs.Reflect(doc: "Maximum speed.")` for explicit inspector help text. The nested motor is part of the paddle and has no separate component ID. `math.Vec3`, `math.Quat` and `ecs.Entity` retain their existing property types. Use `@ecs.Reflect(leaf: true)` on a field whose struct supplies a custom `ecs.Prop` implementation. Keep an enum with variant settings last in the flattened field order.

The inspector can edit, reset, add and remove these components. Scene commands, undo, redo, and the agent schema use the same world metadata. When running a test or writing a custom host, create a world from the installed project before loading game data.

```blood
let app = bodot.Project.new("")
assert app.install(bodot.collect_systems(systems)) == ""
let w = app.world()
assert engine.load(mut w, "scene 2 Test\nentity rotor \"Rotor\" paddle reversible body").ok
let h = ecs.History.new()
assert engine.run(mut w, mut h, [], "set @rotor paddle.motor.limit=42").ok
h.commit()
assert h.undo(mut w)
```

Use `w.lookup("paddle")` for a field's component index and `engine.world_schema(w)` for the available keys and ranges. Indices belong to a world and its history. Files store names. Game keys use the lowercase type name. Installation rejects collisions with built-ins or other discovered types. Component membership grows with the set of active component indices. Unknown scene keys fail loading without replacing the current world. Typed scene builders also contribute component descriptions. A type used only by a manual `w.attach` call has no system signature to supply its schema.

### Component membership

Systems and typed queries discover gameplay components as usual. A world can register more than 64 components. The first membership word is inline. Extra words are allocated when high indices are present. Scene text and agent commands continue to use stable names.

For tooling, `w.has(entity, index)` checks a single component. `w.members(entity)` returns the complete `ecs.Membership` set. Use `ecs.single(index)`, `put`, `plus` and `minus` to build filters and changes. The older `w.mask(entity)` returns only indices 0 through 63. Operations accepting a single word preserve higher memberships on existing entities.

```blood
if w.lookup("paddle") is .Some(index) {
    let motor = ecs.single(index)
    if w.matches_members(e, motor, ecs.Membership {}) {
        commands.remove_members(e, motor)
    }
}
```

Dense table queries use `prepare_members`. Sparse components vary by row, so use `matches_members` for mixed filters. Deferred commands accept `spawn_members`, `insert_members` and `remove_members`. Scheduling for game components tracks access by type path, independently of their scene indices.


The [runtime store](../ecs/components.blood) maps each full reflected type path to a stable pool index per world. Installed systems place sparse parameters in signature order before filter-only pools. The derive uses these offsets directly inside the row loop. [Typed queries](../editor/sparse.blood) read one matching row at a time and write back mutable values. Runtime components share the entity mask used by scene tools while remaining independent of dense table membership. Parallel readers snapshot their pools. Change detection operates at pool granularity, so changing one entity can rerun the query for other matching entities.

## Bind the systems

In `src/systems.blood`, add `@derive(bodot.IntoSystem)` to a plain function. The [system derive](../editor/system_fn.blood) reads the parameter types and `mut` annotations. It supplies a binding named after the function with a `_system` suffix.

```blood
namespace cascade3d

@derive(bodot.Schedule)
fn systems(mut app: bodot.Systems) {
    app.add_systems(.FixedUpdate, [
        bodot.schedule(reverse_system).on_press(engine.KEY_SPACE),
        bodot.schedule(drive_system).on_change(),
    ])
}

@derive(bodot.IntoSystem)
fn drive(mut body: engine.Body, paddle: Paddle) { body.turn.z = paddle.speed }

@derive(bodot.IntoSystem)
fn reverse(_marker: Reversible, mut paddle: Paddle) {
    paddle.speed = -paddle.speed
}
```

`bodot.schedule(reverse_system)` gets the name `reverse` from the derived function during installation. The same inspection discovers its component and resource access. Use `bodot.system("custom", reverse_system)` to supply an explicit label, for example when installing the same handler twice. Manual query callbacks require an explicit name. Run `./game plan --verbose` to check the resulting order.

### Parameter injection

Write a plain function and request only the data it uses. `IntoSystem` resolves each parameter independently in the order written. A system with components runs for each matching entity. A system without components runs once per stage invocation, even in an empty world.

| Parameter | What the system receives |
|---|---|
| `p: Paddle` | Shared access to a required component |
| `mut body: engine.Body` | In-place write access to a required component |
| `id: ecs.Entity` | Handle for this row, requiring at least one component |
| `time: engine.Time`, `input: engine.Input` | Step duration and input snapshot, both read-only |
| `mut commands: engine.Commands` | Deferred structural edits applied at the end of the stage |
| `motor: DriveScale.View` or `mut motor: DriveScale.Mut` | Read or write only the projected scale through `motor.scale` |
| `motor: resources.MotorTuning` | Read the world resource through `motor.scale` |
| `history: RotorHistory.View` | Borrowed access to `history.trace.samples` |
| `mut history: RotorHistory.Mut` | Exclusive access to the same fields for writing |
| `mut stats: resources.MotorStats` | Write access to a world resource |

Components can appear in any order, including multiple reads and writes. Repeating a type, taking ownership, or asking for a mutable time, input or entity is a compile-time error. A system returns unit and declares no effects. The manual query API remains available for low-level bindings.

### Inject game resources

Use the same `mut` convention for components and resources. In the game executable, put the shared type in `namespace resources`. It can live in its own file in `src`. Here is the standalone Cascade control code.

```blood
namespace resources

/// The world-wide speed multiplier. Each Paddle keeps its own signed speed.
@derive(ecs.Resource)
pub struct MotorTuning { pub scale: f32 = 1.0 }

namespace cascade3d

@derive(bodot.IntoSystem)
fn drive(mut body: engine.Body, paddle: Paddle, motor: resources.MotorTuning) {
    if !paddle.motor.enabled {
        body.turn.z = 0.0
        return
    }
    let speed = paddle.speed * motor.scale
    let limit = paddle.motor.limit
    body.turn.z = std.num.max(-limit, std.num.min(limit, speed))
}

@derive(bodot.IntoSystem)
fn slow_down(mut motor: resources.MotorTuning) { motor.scale *= 0.5 }
```

The resource defaults to 1.0 on first read. To override it from the host after startup, use `w.state.data.set(resources.MotorTuning { scale: 0.5 })`. The world owns the value and restarting play clears the override. A direct read on a parallel worker takes an owned snapshot. For a large native buffer, use the [borrowed view](#borrow-a-resource-without-copying-its-buffers).

For a resource outside `namespace resources`, add `@bodot.IntoSystem(resource: true)` to its type declaration alongside `@derive(ecs.Resource)` for direct parameter injection. Blood's derive schema exposes attributes for the current derive and does not list all traits implemented by a parameter. The explicit marker avoids guessing from the type name. The existing `T.View` and `T.Mut` companions also work outside the namespace.

The separate `resources` library sits below `ecs` in the dependency graph. Use its original `@derive(Resource)` spelling for types declared inside that library. The game executable can use `ecs.Resource` directly.

When upgrading, refresh [access.blood](../resources/access.blood), [fields.blood](../resources/fields.blood) and [native.blood](../resources/native.blood) from the same engine checkout. Remove the former `State` declaration and derive on the individual types.

```blood
namespace resources

@derive(Resource)
pub struct MotorStats { pub updates: u64 = 0 }
@derive(Resource)
pub struct Score { pub points: u64 = 0 }
@derive(Resource)
pub struct Counter { pub count: u64 = 0 }
@derive(Message)
pub struct Reversed { pub speed: f32 }
```

The planner uses qualified type paths with a separate key for each message channel. There is no 64-field registry. Parallel workers borrow the world for reads and own their writable records or individual leaves until the join. Injecting the entire `resources.State` requests exclusive access. A row query using `.on_change()` also checks stamps for resources it reads. A mutable resource parameter counts as a write whenever its binding runs.

### Schedule individual resource fields

This optional optimization is covered by Cascade’s nested resource tests. The playable game only needs the simple resource above. Declare a reusable subset with `@derive(resources.Projection)`. Each field names a leaf and its type identifies the owning resource. For example, `scale: TestTuning` selects the unique `drive.scale` leaf inside `TestTuning`. Blood infers `f32` and supplies `DriveScale.View` and `DriveScale.Mut`. The declaration itself is compile-time metadata. Only the selected fields are passed to the callback.

```blood
struct DriveSettings { scale: f32 = 1.0, ticks: u64 = 0 }
@derive(ecs.Resource)
struct TestTuning { drive: DriveSettings = DriveSettings {} }
@derive(resources.Projection)
struct DriveScale { scale: TestTuning }
@derive(resources.Projection)
struct DriveClock { ticks: TestTuning }

@derive(bodot.IntoSystem)
fn count_ticks(mut clock: DriveClock.Mut) {
    clock.ticks += 1
}

@derive(bodot.IntoSystem)
fn reduce_scale(mut motor: DriveScale.Mut) {
    motor.scale *= 0.5
}
```

These writers can run together. The projected test system `drive_projected` waits for `reduce_scale` and can run alongside `count_ticks`. Two readers of the same field can also share a batch. `Project.explain()` uses keys such as `cascade3d.TestTuning#drive.scale`. A row system with `.on_change()` tracks that leaf independently. Whole-resource writes, including `State.set`, invalidate every leaf. Whole-resource reads wait for all writers of the resource.

A projection may select several fields. Each field in a `.Mut` counts as a write. Use separate projections for different access modes. A native buffer in a `.View` is automatically borrowed. This example reads a nested vector and updates a sibling.

```blood
@derive(resources.Projection)
struct Samples { samples: RotorHistory }
@derive(resources.Projection)
struct HistoryClock { ticks: RotorHistory }

@derive(bodot.IntoSystem)
fn sample_count(trace: Samples.View, mut history: HistoryClock.Mut) {
    history.ticks += trace.samples.len()
}
```

Missing and ambiguous names are compile-time errors. If both `left` and `right` contain a `scale`, use a fully qualified identifier such as `left__scale` in the declaration and access it as `motor.left__scale`. The [projection tests](../editor/schedule_tests.blood) cover repeated groups, multi-field writes and sibling preservation. The system derive rejects overlapping requests, including whole-resource and projected access to the same owner.

The lower-level `resources.At<T, F>` parameter remains available for existing systems. It accepts a top-level parameter name or an explicit `@bodot.IntoSystem(field: "drive.scale")` path. Both APIs use the same scheduler and field storage.

### Borrow a resource without copying its buffers

For a resource named `RotorHistory`, request `RotorHistory.View`. Cascade’s history test installs one writer and two readers. Both readers can borrow the same vector concurrently.

```blood
@derive(resources.Group)
struct RotorTrace { samples: Vec<u64> }

@derive(resources.Resource)
struct RotorHistory { trace: RotorTrace.Data = RotorTrace.Data { samples: [] }, ticks: u64 = 0 }

@derive(bodot.IntoSystem)
fn record_speed(mut history: RotorHistory.Mut) {
    history.ticks += 1
    history.trace.samples.push(history.ticks)
}

@derive(bodot.IntoSystem)
fn inspect_history(history: RotorHistory.View) {
    assert history.trace.samples.len() == history.ticks
}
```

The [system derive](../editor/system_fn.blood) binds fields by slot once per matching table or once for a system without rows. Blood checks the field names and types at compile time. It also rejects a mutable view or two parameters requesting overlapping access. The view carries scalar values and borrows vectors and strings until the call returns. If the resource is absent, the view uses its declared defaults without inserting a record. The full `T.View` and `T.Mut` companions request the parent resource key. A system can use a view and a writable companion for different resources together.

### Nested resource groups

A resource can contain any number of nested groups within Blood’s normal compilation budgets. Each group with a string or vector, including groups containing those fields indirectly, derives `resources.Group`. Use the generated `GroupName.Data` in its parent. The group supplies its own borrowed `GroupName.View`, which the parent reuses. Each leaf can be scheduled by its dotted path. Scalar-only groups such as `DriveSettings` remain ordinary structs.

To migrate an existing borrowed group, add the derive, change its type and constructors to `.Data`, and supply computed defaults such as `samples: []` in the initializer. Literal defaults carry over. Field access inside systems stays the same. The names `View`, `Mut`, `Data`, `__resource` and `__shape` are used by the derives.

For dynamic inspection, a host can still use `w.state.data.read<RotorHistory>().field("trace.samples").get<Vec<u64>>()`. This lookup returns `.None` for a missing record, missing field or mismatched type.

| Access | Ownership and cost |
|---|---|
| `RotorHistory.View` | Reads scalars and borrows buffers with compile-time field checks in serial and parallel execution. |
| `resources.Read<T>` | Borrows stored fields by runtime name and type. |
| `mut history: RotorHistory.Mut`, `mut resources.Res<T>` or `mut resources.Local<T>` | Exchanges native fields with a typed local and returns them after the binding runs. Moving a vector preserves its buffer. |
| Immutable `resources.Res<T>` or direct resource parameter | Supplies a typed value with defaults. Serial execution exchanges fields. A worker reading a shared resource takes an owned snapshot, which can copy buffers. |
| `State.set(move value)` and `State.get<T>()` | Set transfers ownership. Get returns an independent snapshot or the default. |

Blood 0.0.26 lacks a general dynamic downcast. Bodot erases each resource into a record of tagged native fields. The [native derive](../resources/native.blood) supplies the exchanges, snapshot and field lookup. Use concrete, nonrecursive, non-generic structs as groups. The native fast path covers `bool`, `str`, `u32`, `u64`, `i32`, `i64`, `f32`, `f64`, and vectors of `u8`, `u64`, `f32` or `str`. For other defaultable leaves the derive uses `bind.Pack` automatically. For example, `Vec<i32>`, `u8` and `Vec<Calibration>` with `@derive(bind.Pack)` on the element need no engine changes. A packed write encodes the leaf. A read decodes it into temporary storage, which may allocate. A full `T.View` decodes every packed leaf, while a projection decodes only selected packed leaves. These fields are owned for the duration of the call. Use a projection or `State.get<T>()` for packed data. The dynamic borrowed getter and `At<T, view F>` require native storage. Types without a native representation or a suitable codec remain unsupported.

First insertion, allocating defaults, buffer growth, worker scheduling and explicit world clones can allocate. The zero-copy guarantee applies to borrowed field payloads and ownership transfers.

### Local state and events

The following two systems use the same local counter type. Each schedule slot owns its own counter in each world. Starting a fresh session resets all slots. The default comes from the local type. Locals introduce no scheduling conflicts.

```blood
@derive(bodot.IntoSystem)
fn send_speed(mut out: resources.Writer<resources.Reversed>, mut stats: resources.MotorStats, mut counter: resources.Local<resources.Counter>) {
    counter.value.count += 1
    stats.updates += counter.value.count
    out.send(resources.Reversed { speed: 95.0 })
}

@derive(bodot.IntoSystem)
fn track_score(mut score: resources.Score, mut calls: resources.Local<resources.Counter>) {
    calls.value.count += 1
    score.points += calls.value.count
}
```

These writers run in the same batch. A downstream `events: resources.Reader<resources.Reversed>` system sees the messages with `events.read()`. Readers can run together and each sees the same ordered slice. Reading does not consume a message. Writers publish at the system boundary and messages expire after AfterPhysics. These are tick-scoped broadcasts with no per-reader backlog.

### Optional components and independent queries

Use `Option<C>` for a read-only snapshot. It participates in dependency analysis and change detection without excluding entities missing that component. A mutable component still requires membership.

```blood
@derive(bodot.IntoSystem)
fn optional_motor(mut b: engine.Body, motor: Option<Paddle>, reversible: Option<Reversible>) {
    if motor is .Some(p) { b.turn.z = if reversible is .Some(_) { -p.speed } else { p.speed } }
    else { b.turn.z = 7.0 }
}
```

Use `bodot.Rows<C>` when each parameter needs a different set of entities. The following system runs once and can see bodies without motors as well as motors without bodies.

```blood
@derive(bodot.IntoSystem)
fn independent(motors: bodot.Rows<Paddle>, mut bodies: bodot.Rows<engine.Body>) {
    if motors.len() == 0 { return }
    bodies.edit({ _e, mut body => body.turn.z += 1.0 })
}
```

Each group supports `len()` and `each`. Mutable groups also support `edit`. Grouped queries take exclusive access, snapshot entity IDs and move dense column handles or gather sparse values for the duration of the call. They can inject resources, input, time and commands. Use one distinct component type per group. Do not combine groups with row parameters, membership filters or change detection in the same system.


### Add a system

For example, to remove bodies that fall below the world, add this function to `src/systems.blood`.

```blood
@derive(bodot.IntoSystem)
fn remove_fallen(e: ecs.Entity, t: engine.Transform, mut commands: engine.Commands) {
    if t.position.y < -100.0 { commands.despawn(e) }
}
```

Add `app.add_systems(.AfterPhysics, [bodot.schedule(remove_fallen_system)])` in the schedule function. This query matches every transform. To restrict it to bodies, chain `.requiring<engine.Body>()` on the system. The callback reads the transform. Despawns apply after the stage.

| Schedule option | Behavior |
|---|---|
| `.requiring<engine.Body>()` | Require membership without reading the body |
| `.excluding<engine.Hidden>()` | Skip entities with a hidden marker |
| `.on_press(engine.KEY_SPACE)` | Run on the key-down edge |
| `.on_change()` | Run on the first match or a read-column, read-resource or membership change |
| `.in_phase(.AfterPhysics)` | Choose the phase for a standalone descriptor. In a builder, the phase passed to `add_systems` takes precedence |
| `.depends_on("prepare")` | Wait for another system in the same phase even if the queries are independent |

Typed filters use the full reflected type path. For example, `engine.Environment` resolves to the scene key `env`. A runtime filter on an unattached type matches no entities for `requiring` and all entities for `excluding`. Runtime filters require an injected row query. Contradictory filters fail schedule installation. Use `ecs.column_bit<engine.Table, engine.Environment>()` to look up the optional column index directly.

## Automatic parallel execution

Add `@derive(bodot.Schedule)` to the function taking `mut app: bodot.Systems`. Group entries by phase with `app.add_systems`. Repeat the call as needed. The [schedule derive](../editor/launch.blood) provides `systems_workers` for both startup and worker lookup. The original fixed-array registration remains compatible.

Keep registration pure, cheap and deterministic. Workers replay it to select a callback by slot. The builder collects a vector once at startup and keeps just the requested slot during lookup. Blood 0.0.26 rejects a shared worker layer carrying a vector of function pointers. Arbitrarily typed gameplay functions also cannot be passed directly as `System` entries. The `_system` adapters give them a uniform callback signature.

Cascade’s executable grants host services in `main`. Blood requires `std.Unsafe` to be explicitly provided outside the host bundle.

```blood
namespace cascade3d

const SCENE: str = "scenes/cascade-3d.bdsn"

pub fn main() -> u8 {
    provide { std.Unsafe, bodot.Host, systems_workers } {
        return bodot.Project.new(SCENE)
            .template("rotor", rotor())
            .run()
    }
}
```

`.template("rotor", rotor())` registers `blood:rotor` and keeps the first setup error for launch. `Project.run` validates the schedule before opening the editor. For headless tests, use `app.install(bodot.collect_systems(systems))`. It returns an empty string on success and preserves the previous schedule on failure.

Each phase runs separately. Startup runs once, followed by FixedUpdate, physics and AfterPhysics on each tick. Within a phase the planner resolves an optional `after` predecessor, breaking ties in registration order. It assigns each system to the earliest batch after all conflicting predecessors. Readers may share a column. A write conflicts with another read or write of the same column. Command producers stay ordered. A derived system without component parameters runs once and can share a batch when its resource dependencies permit. The manual `q.once` API takes exclusive access.

Workers share dense read columns and temporarily own the writable column handles. Bodot joins the workers and restores those handles before the next batch. Single-system batches run inline. The launcher defaults to parallel execution. Use `--serial` to compare results.

```sh
blood pkg lock
blood --frozen test .
blood --frozen run . -- plan --verbose
blood --frozen run . -- --play
blood --frozen run . -- --play --serial
```

Cascade schedules `reverse` before `drive` because both access Paddle and one writes it. [The scheduler tests](../editor/schedule_tests.blood) show independent writes sharing a batch before a dependent system runs.


Run `plan --verbose` to inspect the inferred access and ordering. For example, the line `after reverse    shared paddle` means that `drive` waits for the paddle write. A missing system, a dependency in another phase or a cycle produces an error identifying the systems involved.
