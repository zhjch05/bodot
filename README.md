# Bodot

Bodot is a **highly experimental** game engine and editor written in [Blood](https://github.com/anomalyco/blood) for developers and AI coding agents.

> [!WARNING]
> Long-term maintenance will require substantial work and is **not guaranteed**. Expect breaking changes to APIs, scene files and editor workflows.

## Why Bodot exists

Our first goal is to turn the challenges of building a game engine in Blood into [issues for the Blood language](https://github.com/anomalyco/blood/issues). We use real games like Cascade 3D to test API and architectural designs, then distill the gaps into small, reproducible examples and language proposals.

We’re aiming for the developer experience of two engines we admire.

- **[Bevy](https://bevy.org/)** heavily influences Bodot’s code-first syntax and architecture. We borrow ideas from its entity component system, typed queries and dependency injection so a gameplay function’s signature can describe what it reads and writes.
- **[Godot](https://godotengine.org/)** is our model for the editor experience. We aim to ship frequent editor updates that shorten the loop between editing a scene, pressing Play and inspecting the result.

Write gameplay in Blood, define scenes in code or in `.bdsn` text files, and inspect the same world in the editor or from the terminal.

## Cascade 3D in the editor

[![Cascade 3D running in Bodot with the Profiler showing live frame and GPU timings](docs/cascade-3d.jpg)](docs/cascade-3d.mp4)

[▶ Watch the demo (MP4, 10 seconds)](docs/cascade-3d.mp4) · Follow the simulation, frame and GPU timings in the Profiler as the balls fall through the paddles.

## Run the editor

You’ll need an Apple silicon Mac, Metal and the Blood CLI. From the repository root, run

```sh
blood toolchain install 0.0.26
mkdir -p out
blood --frozen build . -o out/bodot
./out/bodot
```

Press **Space** to play and **⌘P** to stop. Select a sphere and drag **Roughness** in the inspector.

## Try Cascade 3D

```sh
blood --frozen run games/cascade3d -- --play
```

Click the viewport and press **Space** to reverse both paddles. The [game entry point](games/cascade3d/main.blood) shows how to register startup and fixed-step systems. For larger games, [typed systems](docs/systems.md) let Bodot discover components and schedule independent work in parallel from function signatures.

## Try a scene edit from the terminal

Inspect the camera, widen its field of view from 55° to 60° in a separate file, then check that the edited scene can enter and leave play mode.

```sh
./out/bodot scene get scenes/roll.bdsn @camera
./out/bodot scene patch scenes/roll.bdsn @camera camera.fov=60 > out/wide.bdsn
./out/bodot check-play --scene out/wide.bdsn
```

The [scene format](docs/scenes.md) gives each entity a stable ID. The editor tracks field origins and reports conflicts when a file edit overlaps a local change.

## Learn more

- [User guide and standalone game setup](docs/guide.md)
- [Author, check and replay a scene](docs/authoring.md)
- [Roadmap and limitations](docs/roadmap.md)

## License

[MIT](LICENSE)
