# Moonwater

Double-click [Moonwater.command](Moonwater.command) on a Mac with Blood installed. Watch Juniper fall onto the island. The coins, lanterns and rabbit share [one packed texture](../sprites/actors.png). The flowers are a separate, passable layer. Press ⌘P to return to editing or open [the scene](../scenes/moonwater.bdsn) in Bodot.

![Moonwater captured by Bodot](preview.png)

## Build a scene

Choose **Scene → New 2D scene** and use **Create → Packed sprite**, **Solid tilemap** or **Unicode text**. The inspector edits the same components stored in the scene. Press Space to play.

```text
spawn "World" rules.flat=true rules.ground=false
spawn "Camera" camera.height=12
spawn "Rabbit" body atlas.file=sprites/actors.png atlas.rects="0,0,16,16/17,0,16,16/34,0,16,16/51,0,16,16" atlas.frames=4 atlas.fps=4
spawn "Ledge" collider atlas.file=sprites/moonwater.png atlas.columns=8 atlas.rows=4 tilemap.cells="0,1,2/3,.,5" transform.position=(-1,-2,0)
spawn "Title" text2d.value="灯りの湖|Lantern Lake" transform.position=(0,3,1)
```

## Pack artwork

Run `./demo/pack.sh` to rebuild the actor sheet from the original art. To make a new one, pass the output PNG, maximum width and source files in frame order. An optional suffix crops a source by top-left X, Y, width and height in pixels.

```sh
./out/bodot pack out/example.png 128 'sprites/moonwater.png#3,18,10,12' 'sprites/moonwater.png#0,32,16,16'
```

Copy the printed `atlas.file` and `atlas.rects` into a spawn command. Packing uses height-sorted shelves with a one-pixel gutter and keeps the original frame IDs. Output is capped at 16,384 pixels per axis and 64 megapixels. Packed frames are axis-aligned. No rotation or trim offsets are applied. For grids, leave `rects` empty and set `columns` and `rows` to divide the image evenly.

Frames start at zero. Set `frame`, `frames` and `fps` for looping animation. XY scale sets the displayed size. Z orders layers. Project-relative images reload on file changes. A failed reload keeps the previous texture. An out-of-image crop appears magenta. Physics uses scene metadata independently of loaded pixels.

## Terrain

Each number in `tilemap.cells` selects a frame. Commas advance columns, slashes start rows below and dots leave holes. Position anchors the first cell’s center. XY scale sets a cell’s size. An automatic `collider` merges horizontal spans, then identical spans vertically. Empty or invalid IDs leave gaps. Changing the cells or layout rebuilds the compound on the next physics step. Remove `collider` for decoration. Sensor and layer settings apply to the whole map. To mix materials, use separate maps. An explicit collider form overrides automatic generation.

## Text

Non-ASCII labels automatically use Core Text for the whole label. Set `text2d.font=system` to use it for ASCII too. Each line is shaped and cached with system font fallback. Use `|` to break lines. Alignment 0, 1 or 2 anchors the left edge, center or right edge. Equal XY scale preserves proportions. Spacing scales the shaped line horizontally. Picking covers its line box, including internal spaces. Lines use a 64-point font in a 96-pixel-high raster with a maximum advance of 16,368 pixels. Split longer lines manually. Fonts vary by system.

ASCII pixel labels retain the 16×6 [bitmap font](../sprites/pixel.png). Scale sets glyph size and spacing multiplies advance. Picking skips spaces. Transparent pixels inside sprite quads remain selectable.

## Verify

Run `./demo/check.sh` to rebuild the atlas into a temporary path, compare its bytes, check the 60-frame Metal capture and verify that the scene changes from frame one. The reference capture assumes the same system fonts, rasterization and PNG encoder.
