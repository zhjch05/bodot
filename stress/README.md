# Cascade

Double-click [Cascade-2d.command](Cascade-2d.command) or [Cascade-3d.command](Cascade-3d.command) in Finder on a Mac with Blood installed. Each launcher builds the editor and starts the simulation. Press Esc to pause or ⌘P to stop. To change the layout, open [the 2D scene](../scenes/cascade-2d.bdsn) or [the 3D scene](../scenes/cascade-3d.bdsn) in Bodot.

| 512 drops in 2D | 1,024 drops in 3D |
|---|---|
| ![Planar cascade](planar.png) | ![Spatial cascade](spatial.png) |

Watch the drops hit the pegs, roll down the banks and rebound from rotating paddles. Every 600 ticks the scene resets to its starting state. Each run spans five seconds of simulation at 120 Hz. The overlay shows awake bodies and contacts, then adds median and p95 physics times after the first 120 ticks. Live timings can vary with rendering load.

From the repository root, run either launcher directly.

```sh
./stress/Cascade-2d.command
./stress/Cascade-3d.command
```

The scenes are ready to use. Running `python3 stress/generate.py` overwrites both scene files with the generated layouts.

## Headless measurements

The [paired results](planar.csv) compare the build immediately before the planar solver changes with the new build and a [Rapier 0.36.1 reference](rapier/src/run.rs). All times are milliseconds per physics tick on an Apple M1 Max using Blood 0.0.25 and Rust 1.99.1.

| Metric | Before | After | Change | Rapier |
|---|---:|---:|---:|---:|
| 2D Median | 0.646 | 0.377 | -41.6% | 0.427 |
| 2D p95 | 0.865 | 0.499 | -42.3% | 0.605 |
| 2D Mean | 0.655 | 0.392 | -40.2% | 0.458 |
| 3D Median | 1.549 | 1.530 | -1.2% | 2.011 |
| 3D p95 | 2.563 | 2.493 | -2.7% | 2.608 |
| 3D Mean | 1.589 | 1.549 | -2.5% | 2.042 |

On Cascade the new 2D median fell 41.6% and was 11.8% below Rapier. The 2D p95 was lower than Rapier in all five pairs. The 3D contact and event counts matched the baseline on every run. Its small timing differences are within the observed run-to-run variability. In 2D the updated disk manifolds and solver ordering changed the average active contacts from 833 to 840 and total touch events from 14,571 to 14,451.

For a fair comparison the three binaries read the original Cascade files. The 2D viewer translates the legacy sphere and cube descriptions to unlit disks and rectangles in a single sprite draw. [Flat](../scenes/flat.bdsn) demonstrates the native sprite syntax. Neither rendering path runs in the timing harness.

Each statistic is the median across five runs. Run order reversed on alternate passes. Each run loaded the same generated scene, discarded the first 120 ticks and timed the remaining 480 at a fixed 120 Hz. The CSV records nanoseconds, mean awake bodies, mean contacts and total touch events. Earlier measurements cover [P0/P1 to P2](results.csv) and [the first optimization pass](optimized.csv).

Bodot times the full Blood `Physics.step`, including ECS synchronization and event publication. Bodot parallelizes contact preparation. The planar point solver iterates directly over packed XY and spin values. The coupled solver uses up to four workers by default. The release-mode Rust reference times Rapier’s default single-threaded pipeline with CCD enabled on all drops. It reads Cascade geometry, poses and paddle velocities, using the generator’s gravity, mass, friction, damping and restitution. Both exclude rendering and loading.

This comparison measures the cost of running each implementation on Cascade. Collision algorithms, rolling resistance, contact counts and trajectories differ. Rapier counts active contact pairs and leaves events blank. Bodot counts solver contact patches. Timings from this workload cannot establish general engine parity.

## Reproduce

Close the viewer before measuring. Run from the repository root. Cargo is optional and only used for the Rapier reference. The reference loader understands the generated Cascade scene format.

```sh
./stress/measure.sh > current.csv
./stress/measure.sh --rapier > comparison.csv
./stress/measure.sh ./out/pre-planar --rapier > paired.csv
```

The baseline executable is local to the measurement machine. For a new comparison build `blood build bench -o out/my-baseline` before editing and pass `./out/my-baseline` to the script afterwards.

## Regression coverage

Run `blood test rigid`, `blood test engine`, `blood test game`, `blood test render` and `blood test editor`. To replay 256 seeds for each generated property, run `blood test rigid -k generated --seeds 0:256`.

Both worlds support triangle mesh casts, including casts against other meshes. Use `p.collider_shape(e)` to obtain a root collider in world space. Mesh sweeps and sensor overlaps operate on triangles. Dynamic solid models still use hulls or compound convex parts for physical response.

Sensors merge overlapping triangle intervals and preserve distinct entry and exit events within a tick. Rotational sweeps subdivide arcs using the cast tolerance of 0.00001 world units. Gaps at the scale of floating-point error can still merge.

## 2D asset regression check

The [Moonwater](../demo/README.md) changes were measured against the preceding native sprite build on an Apple M1 Max. A separate editor window was open. Times are milliseconds. For the [five pairs with Rapier](assets.csv) the same 120 warmup and 480 measured steps apply.

| Cascade | Before | With assets | Rapier |
|---|---:|---:|---:|
| 2D median | 0.329 | 0.330 | 0.324 |
| 2D p95 | 0.398 | 0.399 | 0.385 |
| 3D median | 1.336 | 1.334 | 1.539 |
| 3D p95 | 2.112 | 2.152 | 1.901 |

The 1.9% increase in 3D p95 prompted [20 further alternating pairs](assets-3d.csv) using the two Blood binaries. Median p95 was 2.149 → 2.148 ms and median tick time was 1.346 → 1.350 ms. The median of run means increased from 1.367 to 1.393 ms (+1.9%). Every 3D pair produced the same awake, contact and event counts. These measurements show variation in the mean and no sustained p95 change. The asset work leaves the physics solver unchanged.

The [3D rendering check](assets-render.csv) alternated five pairs of headless Cascade runs at 960×540 for 180 frames each. The final PNGs matched byte for byte in each pair. Median whole-frame time was 2.876 → 2.873 ms. Median GPU time was 1.462 → 1.306 ms and CPU packing plus encoding was 0.103 → 0.105 ms. These timings exclude startup. To repeat, run the following command with both editor binaries and compare their PNGs.

```sh
./out/bodot shot --scene scenes/cascade-3d.bdsn --frames 180 --width 960 --height 540 --out out/after.png
```

## Packed atlas, Unicode and tile collider benchmarks

Measurements on the M1 Max compare the previous native sprite build with the packed atlas build. [Physics samples](packed.csv) use five alternating pairs and the existing Rapier reference. Each row below is the median of five run statistics in milliseconds. The 3D p95 was lower in four pairs and higher in one. Comparing the two medians gives a 1.1% increase. Awake, contact and touch counts matched the previous build on every run in each dimension.

| Physics per tick | Before | After | Rapier |
|---|---:|---:|---:|
| 2D median | 0.336 | 0.338 | 0.326 |
| 2D p95 | 0.420 | 0.400 | 0.384 |
| 2D mean | 0.349 | 0.342 | 0.338 |
| 3D median | 1.299 | 1.292 | 1.524 |
| 3D p95 | 2.113 | 2.137 | 1.820 |
| 3D mean | 1.360 | 1.366 | 1.471 |

Cascade isolates the effect on existing workloads. It does not exercise the new packed assets. The [render script](render-pairs.sh) alternates nine pairs per dimension, each rendering 360 frames at 960×540. It checks the final PNG in every pair. To reproduce, keep copies of the previous bench and editor executables, then run the following commands from the project root.

```sh
blood build . -o out/bodot
./stress/measure.sh ./out/pre-packed --rapier > out/physics.csv
./stress/render-pairs.sh ./out/pre-packed-editor ./out/bodot > out/render.csv
```

All 18 final-frame comparisons matched byte for byte. The [render timings](packed-render.csv) give these medians in milliseconds. GPU and CPU work overlap. Whole-frame time is the elapsed time per frame averaged within each run, excluding asset loading, text rasterization on initial load and PNG encoding.

| Cascade | Before | After | Change |
|---|---:|---:|---:|
| 2D GPU | 0.095 | 0.095 | 0% |
| 2D whole frame | 0.679 | 0.690 | +1.6% |
| 3D GPU | 1.668 | 1.635 | −2.0% |
| 3D whole frame | 2.632 | 2.614 | −0.7% |

[Moonwater samples](packed-moonwater.csv) cover five runs per configuration at the same resolution and duration. The original scene took 0.213 ms per frame on the previous editor and 0.212 ms on the new editor. The original scene's final images matched. The updated scene took 0.218 ms on the new editor. It adds a falling body, three generated shore colliders, the mixed-size actor texture and shaped text. This last comparison includes scene changes.

## Engine and editor P0/P1 measurements

The baseline was built from the workspace immediately before this milestone, including the packed atlas, Unicode and tile collider changes. The [raw physics data](road.csv) covers three invocations of `./stress/measure.sh ./out/pre-road --rapier` on Apple M1 Max with Blood 0.0.25. Runs 1–5, 6–10 and 11–15 are the three batches. Each process warms up for 120 ticks and measures 480 ticks at 120 Hz. The table reports the median of 15 per-run statistics in milliseconds. All samples are retained, including a 2.568 ms baseline 2D p95 in the first run.

| Physics per tick | Before | After | Change | Rapier |
|---|---:|---:|---:|---:|
| 2D median | 0.332 | 0.332 | +0.0% | 0.327 |
| 2D p95 | 0.397 | 0.401 | +0.9% | 0.387 |
| 2D mean | 0.339 | 0.340 | +0.3% | 0.334 |
| 3D median | 1.335 | 1.331 | −0.2% | 1.532 |
| 3D p95 | 2.203 | 2.185 | −0.8% | 1.883 |
| 3D mean | 1.367 | 1.358 | −0.7% | 1.507 |

Changes are calculated before rounding. Treat the sub-1% physics differences as comparable performance on these scenes. Rapier’s p95 was lower in both dimensions. Simulation results stayed stable across all Bodot pairs. The 2D workload reported 512 awake, 840 contacts and 14,451 events. The 3D workload reported 1,021 awake, 1,663 contacts and 23,792 events. The engines use different solvers and contact counts.

The [paired visual runs](road-render.csv) use `./stress/render-pairs.sh ./out/pre-road-editor ./out/bodot` at 960×540 with 360 display frames per run. All 18 pairs produced byte-identical final PNGs. Times below are medians of nine runs per dimension in milliseconds. Whole frame includes simulation and waiting. GPU work overlaps CPU work. This measures the existing headless visual path, excluding editor UI, validation and PNG encoding.

| Visual workload | Before | After | Change |
|---|---:|---:|---:|
| 2D CPU pack and encode | 0.052 | 0.056 | +7.7% |
| 2D GPU | 0.095 | 0.095 | 0.0% |
| 2D whole frame | 0.750 | 0.755 | +0.7% |
| 3D CPU pack and encode | 0.116 | 0.110 | −5.2% |
| 3D GPU | 1.717 | 1.746 | +1.7% |
| 3D whole frame | 3.102 | 2.790 | −10.1% |

The 3D whole-frame difference tracks simulation time in these runs. The separate physics benchmark shows a much smaller difference, so the frame result alone does not establish a solver speedup. For gameplay and editor coverage, run [the acceptance checks](../demo/road-check.sh) on Moonwater and Roll.
