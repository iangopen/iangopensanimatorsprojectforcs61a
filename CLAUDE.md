# CS 61A Animator — standing rules for every session

Also follow everything in AGENTS.md.

## Rules

- Never edit, add, or delete anything in `test/`. The graders run their own copy of those files, and any compile break against them costs every point.
- Never rename or change the arguments of existing functions or types in `evaluator.gleam`, `parser.gleam`, `builtins.gleam`, `errors.gleam`, `limits.gleam`, or `mutable_dict.gleam`, or of `init`, `update`, `view`, `public_url`, or `video_url` in `app.gleam`. Only add new ones.
- Never modify the `Point`, `Line`, or `Path` types or constructors.
- Only ever open `localhost` (the app from `gleam dev`, at http://localhost:8000) in a browser. Never open any external animator site.
- Run the full `gleam test` suite after every change, and fix any failure before moving on.

## Design

The extension is described in `extension.txt`: a 3D wireframe system of six surface built-ins
(torus, mobius, hyperboloid, klein, gomboc, pentomino). All six take the same arguments,
`(center, size, spin, tilt, start, end)`, and return ordinary `List(Path)` values whose lines
are spread across the start..end time window. spin turns a surface about its vertical axis
and tilt tips it toward the viewer, both in degrees. Tilt 0 is a side view and 90 looks
straight down.

- `src/surfaces.gleam` holds the float 3D math. Each surface produces model-space 3D edges.
  Most come from a parametric `Grid` (through `grid_edges`, whose `Seam` handles twisted
  wraps), while the hyperboloid and pentomino list their edges directly. The gomboc uses
  `zigzag_edges` instead, which reverses every other cross-section, so its pole-to-pole
  meridians are drawn as one unbroken path. Then `place`
  centres them, scales them so `size` is the outer radius, rotates them by spin and
  then tilt (`rotate`), and perspective-projects them (`project`). A new surface needs only its own model edges.
  `src/surfaces_ffi.mjs` supplies `sin`/`cos`, which gleam/float lacks.
- `src/builtins.gleam` registers the surfaces. `torus` uses `builtin_torus`, and the
  others use `surface_builtins()`. Each one goes through `run_surface`, which checks the
  arguments, and `timed_paths`, which builds the Paths and spreads their times.
- `src/camera.gleam` and `src/camera_ffi.mjs` hold the drag camera (yaw, pitch). The state
  lives in JS, outside the app's `Model`, so `Model` stays exactly as the graders may build
  it. `surfaces.place` applies the camera through `orbit`, after spin and tilt. In
  `app.gleam`, `CameraMoved` re-runs the drawing without resetting the clock.
- `src/examples.gleam` has one demo drawing per surface. The drawing for the video must
  NOT go in examples.gleam, because the video has to use a draw function that isn't in
  that file.

## Status

Last updated 2026-12-01.

Working and verified:
- Gomboc draw-in (fixed the stutter):
  - Cause: its 16 meridians all ran from the top pole to the bottom one. Before each one, the pen leapt the body's full height back to the top: 16 leaps over 150 px, the longest 341 px at slider 10 (447 at slider 0). Every leap the torus makes is under 150 px.
  - Ruled out: segments under 2 px (none), duplicate segments (none), gaps or overlaps in the times (none: 368 lines evenly spread over 0..40 by index, like the torus), and frame rate. On a hard-refreshed page both run at 60 fps with no dropped frames.
  - Fix: `zigzag_edges` draws the meridians alternately up and down. Now the longest leap is 93 px and there are 11 lifts, all between rings. The gomboc keeps the same 368 lines, the same set of segments, and the same time slots. At 0.25× in the browser the meridians fan out as one continuous zigzag.
  - Every other example's output is byte-identical. Dragging, the slider, and double-click reset still work on the gomboc.
- Drag camera:
  - Dragging on the canvas orbits every surface at 0.5° per pixel. Horizontal drags turn it about the screen's vertical axis, and vertical drags about its horizontal axis. Double-click resets the camera to 0, 0.
  - Mouse, touch and pen all use Pointer Events. The canvas has `touch-action: none`, so a touch drag doesn't scroll the page.
  - Re-evaluation is throttled to one per animation frame.
  - A hint, "Drag to rotate, double-click to reset", sits at the bottom-left of the canvas.
- Checked in the browser:
  - Möbius orbits both ways.
  - A drag in the middle of the draw-in keeps the lines already drawn and doesn't restart.
  - Double-click restores the code's own view.
  - The slider still changes spin and tilt with the camera applied on top.
  - The Line-only tree, and a plain Line next to a torus, don't move.
  - Edits autosave and the selected drawing reopens after a reload. The camera resets on reload and carries over when you switch drawings.
- With the camera at 0, 0, every example's output is byte-identical to before the camera existed. With the camera turned, only the six surfaces change.
- The tests in test/ only call `app.init`, `update` and `view` (through Lustre's simulator, which runs no effects), and they read `public_url` and `video_url`. `Model`, those functions, both URLs, and the canvas (`id="animation-canvas"`, `class="canvas"`) are unchanged. `Msg` only gained `CameraMoved`.
- All six surfaces take `(center, size, spin, tilt, start, end)`. Both rotations happen in `surfaces.rotate`, so all six behave the same way. There is no built-in tilt or wobble anymore. The line counts are torus 384, mobius 360, hyperboloid 216, klein 480, gomboc 368 and pentomino 44. A size of 0 or less draws nothing.
- Tilt 0 is a side view. A flat surface shows edge-on as a thin band, but perspective keeps it from becoming a line: the torus is 208 px high at size 300. Tilt 90 looks straight down, and a negative tilt looks up from below.
- Checked in the browser with a scratch grid of 8 copies per surface:
  - torus, mobius and klein at spin 0 with tilt 0/30/60/90 visibly tip from side-on to top-down
  - at tilt 40, spin 0/30/60/90 visibly turns them
- Every example renders in the browser: fan, square_spiral, string_art, tree, and the six surfaces. Each surface demo uses `spin = shape_slider * 4` and `tilt = 30 + shape_slider * 2`, so it tumbles on two axes. The 30° offset keeps the default view from starting edge-on.
- Errors: an old 5-argument call says "torus takes 6 argument(s) but was given 5". Wrong types give "… expects a Point and five ints: center, size, spin, tilt, start, end".
- A scene with all six surfaces stays near 1,850 paths and about 3,800 of the 250,000 steps. The rotation change doesn't change either number.
- `gleam test`: 88 pass. The only failures are the expected Problem 13 (`public_url`) and Problem 14 (`video_url`). `gleam test -- q1`, `-- q9`, `-- q10` and `-- q11` pass.

Still open:
- Browsers that saved an example under the old 5-argument signature keep their saved code, because saved code always wins. Those examples now show the argument-count error until they are edited. The dev browser's copies were updated (only exact, unedited old defaults were replaced), but other browsers and a deployed site's visitors are not migrated.
- The gomboc is a visual stand-in, not a true mono-monostatic body. The pentomino is fixed to the F shape. extension.txt originally said "groombuk" and "pentominoe()"; these were read as Gömböc and pentomino.
- There is no `detail` argument (grid density is fixed per surface), and no roll about the viewing axis.
- Path times are integers in tenths of a second, so every surface draws in as bursts at 10 Hz. Each tenth, about 8 lines appear at once and one more slides in. This is shared by all six surfaces and was left alone.
- At slider 10 the mobius, hyperboloid and pentomino also lift the pen more than 150 px (between neighbouring rungs, rulings or cube edges). They weren't reported as stuttering, so their order is unchanged. If one ever is, check its pen lifts first: see the gomboc entry above.
- Drag camera:
  - Touch drag and double-tap to reset have not been tried on a real touch device. Double-tap depends on the browser sending `dblclick` for a touch.
  - The camera is not saved across reloads, and pitch is not clamped, so a surface can be turned upside down.
- Deploying (`public_url`), the video (`video_url`), and the video's own draw function are not done. The video's draw function must not go in examples.gleam.
