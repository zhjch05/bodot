# Bodot user guide

A code-first, data-first game engine and editor written in [Blood](https://github.com/anomalyco/blood). The ECS, the Metal renderer, the editor UI and the agent layer are all Blood. The shaders use embedded MSL. Standalone games register typed systems directly in Blood.

![The editor reviewing an agent's change](editor.png)

See [Author, check and replay a scene](authoring.md) for the editor and CLI workflows and the [roadmap](roadmap.md) for scope and release checks.

See [field origins and conflict detection](scenes.md#field-origins-and-conflict-detection) for tracing overrides and coordinating scene edits between agents and the editor.

## Run it

Needs macOS on Apple silicon and Blood 0.0.26.

```bash
blood build . -o out/bodot
```

```bash
./out/bodot
```

Run it from this folder: scenes are read from `scenes/`. Pass `--scene scenes/ball-pit.bdsn` to open another one.

### A two-minute demo

1. Press **Space** to play the showcase, then **⌘P** to stop. The scene goes back to how it was.
2. Click a gold sphere. Drag the gizmo, then drag Roughness in the inspector.
3. Press **⌘K** and type `build a circle of 12 gold pillars`. Watch it build, then accept or reject.
4. Type `make it night`, then `drop 60 bouncy balls`, accept, and press **Space**.
5. Press **⌘K**, type `stress`, press Enter: 100,000 moving shapes. Open the Profiler tab.

| Input | Does |
|---|---|
| Drag, wheel, right-drag | Orbit, zoom, pan |
| Right-click | Menu for the object under the pointer |
| Q W E R | Select, move, rotate, scale |
| N, G | Snap on or off (or hold ⌘), grid |
| F, or double-click in the tree | Fly to the selection |
| F2, H | Rename, hide |
| Space, ⌘P | Play or pause, stop |
| ⌘K | Search objects, run any action or command, or ask the agent |
| ⌘Return, Esc | Accept, reject the agent's change |
| ⌘Z, ⇧⌘Z, ⌘D, ⌘S, ⌘N, Delete | Undo, redo, duplicate, save, new scene, delete |
| ⌘. | Viewport only |

### Scene assets and Blood scenes

The [BDSN scene format](scenes.md) gives agents stable IDs, scoped mounts, field patches and JSON discovery. Inspect the shipped examples with `./out/bodot scene schema`, `./out/bodot scene index scenes/moonwater.bdsn atlas` and `./out/bodot scene get scenes/moonwater.bdsn @juniper`.

### Typed systems and queries

[Write a typed system](systems.md) with `ecs.Component` for per-entity data and `ecs.Resource` for world data. Use `mut` for writes. Bodot discovers the component schema and [schedules independent systems in parallel](systems.md#automatic-parallel-execution).

```blood
namespace resources
@derive(ecs.Resource)
pub struct MotorTuning { pub scale: f32 = 1.0 }

namespace cascade3d
@derive(Copy, ecs.Component)
struct Paddle { speed: f32 = 95.0 }

@derive(bodot.IntoSystem)
fn drive(mut body: engine.Body, paddle: Paddle, motor: resources.MotorTuning) {
    body.turn.z = paddle.speed * motor.scale
}

@derive(bodot.Schedule)
fn systems(mut app: bodot.Systems) {
    app.add_systems(.FixedUpdate, [bodot.schedule(drive_system).on_change()])
}
```

The [standalone game API](systems.md) supports [borrowing native buffers](systems.md#borrow-a-resource-without-copying-its-buffers) and [scheduling individual fields](systems.md#schedule-individual-resource-fields) when needed.

### Write a game in Blood

[Cascade 3D](../games/cascade3d/main.blood) has its own [package](../games/cascade3d/package.blood) and executable. Run these commands from the workspace root.

```bash
blood run games/cascade3d -- --play
blood test games/cascade3d
blood run games/cascade3d -- check-play
```

Click the viewport and press **Space** to reverse both paddles. Use **Esc** to pause and **⌘P** to stop. The [stress launcher](../stress/Cascade-3d.command) runs the same package with the five-second replay monitor.

```blood
let app = bodot.Project.new("scenes/cascade-3d.bdsn")
app.add_startup(start_paddles)
app.add_system(.FixedUpdate, reverse_paddles)
```

The game passes this project to `bodot.run` from its own `main`. Startup systems receive the mutable ECS world once per play or restart. Each tick runs `.FixedUpdate`, physics, then `.AfterPhysics` at 120 Hz. Systems within a stage run in registration order and receive the world, input and step duration. The same schedule runs in `shot --ticks` and `check-play`. The plain `shot --frames` renderer is a physics benchmark.

To add a game, copy the package into a new folder under `games/`, rename its package, entry and namespaces, and choose a scene relative to the workspace root. Blood discovers `games/*` automatically. The package depends on `bodot` for the host, `ecs` for queries and `engine` for components and input. Games share the built-in component schema in `engine.Table` and can also attach their own runtime components. Rerun the game after editing its Blood sources. The editor's automatic rebuild and saved workspace are specific to the built-in editor.

### Use Bodot from a separate game workspace

Blood 0.0.26 restricts path dependencies to workspace members. It also rejects the native Metal host as a fetched Git dependency because the host uses `std.Unsafe`. Export the engine packages into the game's own workspace from a trusted checkout.

```sh
tools/export-runtime.sh ../mygame/vendor/bodot
cp -R components resources ../mygame/
```

In the game root, use `Workspace { members: [".", "components", "resources", "vendor/bodot/*"], toolchain: "0.0.26" }` in `workspace.blood`. Put game code under `src/` and scenes under `scenes/`. Declare each package your game uses directly in `package.blood`. This example includes the dependencies used by standalone Cascade 3D.

```blood
Package {
    name: "mygame"
    src: "src"
    entry: "mygame.main"
    ffi: Ffi {}
    deps: [
        Dep { name: "ecs" }
        Dep { name: "engine" }
        Dep { name: "resources" }
        Dep { name: "math", source: .Blood }
        Dep { name: "bodot", source: .Path { path: "vendor/bodot/editor" }, allow_ffi: true }
    ]
}
```

Use the [embedded entry point](../games/cascade3d/main.blood) with your namespace, scene and systems. Run `blood pkg lock` and `blood run . -- --play` in the game root. Keep the exported source and lockfile with the project. Editing the original engine checkout does not change the game until you refresh its dependency.

For typed systems, follow [the game workspace setup](systems.md#configure-a-game-workspace) before building.

### Sparse runtime components

Define a reflected struct in the game package. In startup, attach it to a live entity with `w.attach(entity, Paddle { speed: 95.0 })`. In an update system, query and replace it with the same type.

```blood
@derive(Copy, ecs.Reflect)
pub struct Paddle { pub speed: f32 = 0.0 }

fn reverse(mut w: ecs.World<engine.Table>, input: engine.Input, _dt: f32) {
    if !input.hit(engine.KEY_SPACE) { return }
    for entity in w.with_component(Paddle {}) {
        let .Some(paddle) = w.component(entity, Paddle {}) else { continue }
        let _ = w.attach(entity, Paddle { speed: -paddle.speed })
    }
}
```

These components use sparse storage keyed by reflected type name and entity slot. Use a unique struct name for each type. Reads return copies. `w.detach(entity, Paddle {})` removes one component, and despawning removes all components on the entity. They follow entities across archetype changes and are cloned with the world. For scene serialization, inspector editing and undo, derive `components.Component` and request the type in an installed typed system. A manual attachment alone supplies no scene schema.

### Play and change Roll

![Roll, the sample game, running in the editor](game.png)

```bash
./out/bodot --scene scenes/roll.bdsn
```

Press **Space**. Roll the ball with **WASD** or the arrows, jump with **Space**, turn the camera by dragging. Collect the 12 rings and stay away from the red balls. A gamepad works too: sticks to roll and look, A to jump.

While a game runs it owns the keyboard. **Esc** pauses, **⌘P** stops and puts the scene back, **⌘G** switches between the game's camera and the free one.

The rules are in `game/game.blood`. Save a change while the editor is open and it builds in the background, in a few seconds. Then press **⌘R**: the editor restarts into the new code with your open scenes, unsaved work, cameras and layout in place. Undo history does not survive the restart. Build errors appear in the Console, and the running version keeps working.

### Physics

![Crates, a wrecking ball, dominoes and a chain, playing in the editor](physics.png)

```bash
./out/bodot --scene scenes/physics.bdsn
```

Press **Space**. For 2D, open [Flat](../scenes/flat.bdsn) or choose **Scene → New 2D scene**. Drag the canvas to pan and scroll to zoom. **Create** offers rectangles, disks, atlas sprites, tilemaps, text, dynamic bodies, platforms and triggers. The orthographic camera uses `camera.height` world units vertically. Sprite size stays constant across Z layers, and picking follows the same order as drawing.

Open [Moonwater](../demo/README.md) to see a packed animation atlas, automatic terrain collisions and Unicode text together. Double-click [Moonwater.command](../demo/Moonwater.command) to play it or edit [the scene](../scenes/moonwater.bdsn) directly.

A minimal 2D scene uses the regular ECS transform, a sprite and a body.

```text
spawn "World" rules.flat=true
spawn "Camera" camera.height=12 transform.position=(0, 5, 0)
spawn "Floor" sprite.color=#536c96 collider transform.position=(0, 0, -1) transform.scale=(18, 0.5, 1)
spawn "Ball" sprite.disk=true sprite.color=#ffc34a body.bounce=0.8 transform.position=(0, 7, 0)
```

Single-point planar contacts have a dedicated solver that packs XY velocity and angular velocity into one SIMD vector. Joints, multi-point manifolds and follow-up impact solves use the shared constraint solver with planar inertia and one friction tangent.

With `rules.flat=true`, the simulation uses XY and turns about Z. Drawing depth and thickness are independent of collisions. Balls become disks, capsules keep their rounded ends, and cylinders and cones project to rectangles and triangles. Hulls use the convex outline of the source points. Fixed meshes use projected triangles. Compound mass follows area. Each convex pair has up to two contact points and one friction tangent. Rays and disk casts use the same XY shapes.

The default 3D world uses volume, full inertia tensors, spatial contacts and two friction tangents. Both worlds sweep fast solid parts using their linear and angular motion. The solver advances to the first impact, applies the collision response and continues through the remaining time. A fast body can enter and leave a sensor within one step. Each distinct overlap interval generates its own events in `p.touches`. Overlapping triangles on the same collider count as one interval.

Use `p.cast_shape(w, from, delta, turn, mask, but)` to sweep a convex shape or a triangle mesh. Get a root collider with `p.collider_shape(e)` or construct a `rigid.Placed` shape. Supply a displacement and a rotation vector in radians. The hit fraction measures progress through the sweep, including rotation. For low-level access, keep `BodyId`, `PartId` and `LinkId` within their originating `rigid.Space`. The checked APIs reject stale generations when slots are reused.

Open the [Cascade stress project](../stress/README.md) to watch 512 drops in 2D or 1,024 in 3D with live physics timings. The project includes the editable scenes, paired benchmarks and raw measurements.

Removing or rebuilding a touching collider queues an end event for the next step. The event keeps the original entity generation. Check `w.alive(e)` before looking up a deleted participant.

Everything is a component, in the inspector, in scene files and in the agent's schema:

| Component | Makes an entity |
|---|---|
| `body` | Move, fall, bounce and turn. It collides as what it looks like. With `mass=0` nothing can push it, but it pushes others: a lift, a paddle |
| `collider` | A fixed wall, or one part of the body above it in the tree. It also picks another shape with its own size, an offset, layers, or a trigger that only notices |
| `joint` | Hold on to another entity or to the world: ball, hinge, slider, fixed or rope, with limits, a motor, a spring and a breaking force |
| `lock` | Unable to move or turn along chosen axes |
| `rules` | Set the scene's gravity, whether there is ground at `y = 0`, and 2D |

A collider's `form` and a joint's `kind` decide which other settings exist: a rope has a `length`, a hinge has `low`, `high` and `torque`, a fixed joint has neither. The inspector, scene files and the agent's schema show only those, and asking for one that does not apply is an error that says so.

To join two things, select both and click **Join to** in the Joint panel. Selecting something draws its collider and joints.

Game code gets answers from the same world: `p.cast` (a ray or a thick ray), `p.around`, `p.grounded`, and `p.touches`, the list of what began or stopped touching in the last step. To push something, change `body.velocity`; to teleport it, change `transform`. Physics notices.

### Bring in your own models

![Crates and fences with textures, in the yard scene](models.png)

```bash
./out/bodot --scene scenes/yard.bdsn
```

Press **+** next to Models in the Files panel, or type `import` in **⌘K**, and choose a `.glb` or `.gltf` file. The model and the files it needs are copied into `models/`, and it lands in the scene at the point you are looking at. Click it in the Files panel to add another.

- Save the file again from Blender or any other tool and the editor reloads it within a few seconds. If the new version is broken, the old one stays.
- Paint a material from the Library onto a model to replace its look; remove the Material component to get its own back.
- A file that cannot be read shows as a magenta cube, and the inspector says why.
- Read: meshes, node hierarchies, PNG, JPEG and WebP textures, metallic-roughness materials, normal, occlusion and glow maps, vertex colours, cut-outs and glass. Not read: animation, skinning and morphs (the model shows at rest), KTX2 textures, and Draco or meshopt compression.

### The window

The layout is Godot's: menus, scene tabs, the scene tree and files on the left, the inspector and history on the right, a panel along the bottom. Drag the gaps between panels to resize them, or switch panels off at the top right.

- **Scene tabs** each keep their own world, undo history and camera. An orange dot means unsaved.
- **Inspector** numbers scrub when dragged and open for typing when clicked; Tab moves to the next one. Open **…** for reset, copy as command and component copy/paste. Search by component or field and toggle modified fields.
- **History** lists every step, yours and the agent's. Click one to go there.
- **Library** adds shapes and paints materials onto the selection. **Sprites**, **Tools**, **Problems**, **Profiler** and **Console** sit beside it.
- **The viewport's outline** says who is in charge: orange for the agent, green while the scene plays.

## How it is built

| Package | Lines | Holds |
|---|---|---|
| `ecs` | 1,210 | Archetype storage, reflection, enum and table derivers, undo history |
| `parts` | 40 | Your game's components |
| `rigid` | 3,590 | Rigid bodies: shapes, contacts, joints, the solver. Knows nothing of the ECS |
| `engine` | 2,540 | Built-in components, systems, input, the bridge to `rigid`, the command language, the planner |
| `game` | 270 | Your game's rules; the sample game with its tests |
| `pad` | 70 | Gamepads |
| `gltf` | 710 | glTF reader: bytes in, meshes and pictures out |
| `render` | 1,930 | GPU-driven Metal renderer |
| `dialog` | 50 | The system's file chooser |
| `editor` | 4,450 | The editor, live rebuilds, `shot` (headless images) and `ctl` (agent endpoint) |

**One struct is the whole component.** From Bevy comes the archetype ECS; from Blood come the compile-time derivers. For built-in components, `engine.Table` holds one typed column per component and the deriver writes the row plumbing. A system is a function over those columns.

```
@derive(Copy, ecs.Reflect)
pub struct Spin {
    pub axis: math.Vec3 = math.Vec3.Y,
    @ecs.Reflect(min: "-360", max: "360") pub speed: f32 = 45.0,
}
```

Bodot [discovers runtime components](systems.md#introduce-a-component-from-any-typed-system) independently from each typed system. The same types support [scene editing](systems.md#scene-editing-and-reflection), undo and the agent schema.

**Nothing changes unnoticed.** Every column of every table has a stamp of when it was last written. Reading goes through `all()` and writing through `edit()`, and the compiler refuses any other way in, so a system cannot forget to report a change:

```
let body = w.tables[i].body.edit()    // stamps this one column
body[r].velocity.y = 5.0
```

Physics, parents and the renderer keep the stamps they last saw and skip whatever still has them. A scene that stands still is not packed or sent to the GPU again, a hierarchy is worked out only where something above it moved, and renaming a lamp does not make physics look at its bodies. Call `edit()` once before a loop, and not at all when there is nothing to write.

**A game is three functions.** The editor calls `start` once, then `update` before and `after` behind each physics step, always 120 steps a second whatever the display does. Input arrives as plain data, so tests and agents play the same way a person does.

```
pub fn Game.update(mut g: Game, mut w: ecs.World<engine.Table>, p: engine.Physics, input: engine.Input, dt: f32) {
    let d = input.move_dir()                      // WASD, arrows or the left stick
    if input.hit(engine.KEY_SPACE) { ... }        // went down since the last step
    for i in 0..w.tables.len() {
        if !ecs.matches(w.tables[i], PLAYER | engine.BODY, 0) { continue }
        for r in 0..w.tables[i].player.len() { ... w.tables[i].body.all()[r].velocity ... }
    }
}
```

**Live commands** use the same reflected fields and values as scene records. Agents can address entities by stable ID.

```
spawn "Lamp" transform.position=(0, 3, 0) light.color=#ffb04a light.intensity=40
set with:light light.intensity*=0.5
add "Probe*" spin.speed=90
```

**Agents work inside the undo system.** A plan runs a few lines per frame inside an open transaction, so you see the real result, not a description. Accept makes it one undo step credited to the agent. Reject restores the scene exactly.

**Physics lives in the components, as in Avian, and is solved in packed arrays, as in Rapier.**

- *From Avian:* components are the only interface. There are no handles to keep and no second world to sync by hand. A collider on a child joins its parent's body, a body without a collider takes its mesh's shape, and joints are components on entities.
- *From Rapier:* the solver does not walk the ECS. It keeps its own flat arrays, solves four contacts at a time, schedules independent constraints across cores, puts resting groups to sleep, and gives the same result bit for bit on one core or many.
- *From Box2D v3, which both of them now follow:* small substeps with soft contacts, and a separate pass for bounce. This is why tall stacks stand still.
- *What Blood adds:* the bridge is one loop over typed columns. It compares each value with what physics last wrote, so an inspector drag, an undo, a script or an agent can change anything in the middle of play. Joints and colliders are enums whose variants carry their own settings, so a combination that means nothing cannot be written down:

```
@derive(Copy, ecs.Prop)
pub enum JointKind { Ball(Swivel), Hinge(Hinge), Slider(Slider), Fixed, Rope(Rope) }
```

**A link never changes its mind.** `parent.entity` and `joint.to` hold the whole entity, slot and generation, not only the slot number. When the target is deleted the link goes dead: a child goes by its own transform again, a joint lets go, and whatever reuses the slot is not picked up by mistake. Undo of the delete brings the link back. In text a link is written `#12` or `none`. Scenes that still say `parent.slot` or `joint.slot` load too.

**The GPU decides what to draw.** One buffer holds all instances. A compute pass culls them and picks a level of detail, then each mesh is one indirect draw. Shading has cascaded shadows, GGX materials, up to 256 point lights, ambient occlusion, bloom and ACES tone mapping, with 4x MSAA.

## Agents

- **Offline planner** (default). A small set of rules for common requests: creating shapes in patterns, materials, lights, time of day, bulk edits. It is not a language model. It says so when it does not understand.
- **Claude.** Click "Offline planner" in the prompt bar to switch. Requests then go to your own `claude` command, which receives the component schema and the scene text. It gets no tools.
- **Any other agent**, through a socket only your user can open:

```bash
./out/bodot ctl help
```

`ctl propose` previews changes. `ctl run` keeps successful lines. `ctl atomic -` reads a batch from stdin and rolls it back on the first error. An agent can also write and test game code: `code` and `log` report the build, `reload` switches to it, and `play`, `keys w space` and `hud` play it.

## Performance

Apple M1 Max, 1600x900 with 4x MSAA, headless, simulation included:

| Scene | Drawn after culling | Triangles | Whole frame |
|---|---|---|---|
| Showcase, 141 instances, 7 lights | 77 | 83k | 0.9 ms |
| 100,000 spinning | 32,731 | 2.2M | 4.2 ms |
| 1,000,000 spinning | 235,890 | 15.8M | 18.4 ms |

Physics, one step of 1/120 s with four substeps and everything awake:

| Bodies | Contact patches | All cores | One core |
|---|---|---|---|
| 1,830 boxes in a pyramid | 4,138 | 1.1 ms | 2.6 ms |
| 5,000 balls in a pile | 10,157 | 3.7 ms | 10.0 ms |
| 5,000 mixed shapes in a pile | 11,212 | 6.0 ms | 26.4 ms |

These are best times on a machine that was also doing other work. They have not been compared with Rapier or Avian on the same scenes.

What standing still saves, simulation and packing on the CPU for each frame at 640x400, before and after change tracking:

| Scene | Before | After |
|---|---|---|
| 100,000 cubes, nothing moving | 609 us | 58 us |
| 2,000 parents with 6,000 children, nothing moving | 641 us | 57 us |
| 5,000 fixed colliders | 403 us | 172 us |
| 5,000 bodies coming to rest | 746 us | 501 us |
| 100,000 spinning | 1,243 us | 1,248 us |

ECS: spawn 24 ns per entity, add a component 33 ns, of which about 8 ns is the stamp, integrate one million entities in 0.44 ms on one core. Using every core only brings that to 0.36 ms, because memory bandwidth is the limit.

```bash
blood build bench -o out/bench
```

```bash
./out/bodot shot --stress 100000 --out out/stress.png
```

![100,000 instances in the editor](stress.png)

## Limits

- macOS with Metal only.
- Animation is limited to sprite sheets and scripted motion. Audio and textures on built-in 3D primitives are unavailable.
- Models have one level of detail, so many copies of a heavy one cost full price: 400 copies of a 95,000-triangle model take 26 ms a frame.
- One game per build, and it runs inside the editor. There is no export to a standalone app yet.
- Gamepad support is written against Apple's API but has not been tried with a real controller.
- Physics has no soft bodies, cloth, vehicles, height fields or ready-made character controller. A moving model collides as its convex hull, so a loose cup is solid; build it from child colliders instead. Fixed models use every triangle.
- The 2D sprite pass accepts grids and axis-aligned packed frames. Add `collider` to a tilemap for merged solid boxes. System text uses the fonts installed on the Mac. Use a 3D scene for lit meshes and imported models.
- A pendulum loses up to 8% of its height in ten seconds. A flat slab that bounces hard drifts a few centimetres over eight bounces.
- Fast bodies are stopped from passing through fixed things, not through each other.
- Glass works only in models and is not sorted, so overlapping panes can blend in the wrong order. Reflections come from the sky, not from other objects.
- The scene tree lists the first 300 entities; filter to reach the rest.
- Panels resize and hide but cannot be moved to another side, and the layout is not remembered between runs.
- Entities cannot be re-parented by dragging in the tree.
- Scene v2 preserves original comments and records. Flattening a scene with `scene expand` discards comments and composition.

## Tests

```bash
blood test editor
```

Run the same for `ecs`, `rigid`, `engine`, `game`, `gltf` and `render`. The editor can also be driven by a script through the window's real event queue:

```bash
./out/bodot --headless-render out/ui.png --do "20 click 467 428; 60 quit"
```
