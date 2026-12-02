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
  wraps), while the hyperboloid and pentomino list their edges directly. Then `place`
  centres them, scales them so `size` is the outer radius, rotates them by spin and
  then tilt (`rotate`), and perspective-projects them (`project`). A new surface needs only its own model edges.
  `src/surfaces_ffi.mjs` supplies `sin`/`cos`, which gleam/float lacks.
- `src/builtins.gleam` registers the surfaces. `torus` uses `builtin_torus`, and the
  others use `surface_builtins()`. Each one goes through `run_surface`, which checks the
  arguments, and `timed_paths`, which builds the Paths and spreads their times.
- `src/examples.gleam` has one demo drawing per surface. The drawing for the video must
  NOT go in examples.gleam, because the video has to use a draw function that isn't in
  that file.

## Status

Last updated 2026-12-01.

Working and verified:
- All six surfaces take `(center, size, spin, tilt, start, end)`. Both rotations happen in `surfaces.rotate`, so all six behave the same way. There is no built-in tilt or wobble anymore. The line counts are torus 384, mobius 360, hyperboloid 216, klein 480, gomboc 368 and pentomino 44. A size of 0 or less draws nothing.
- Tilt 0 is a side view. A flat surface shows edge-on as a thin band, but perspective keeps it from becoming a line: the torus is 208 px high at size 300. Tilt 90 looks straight down, and a negative tilt looks up from below.
- Checked in the browser with a scratch grid of 8 copies per surface:
  - torus, mobius and klein at spin 0 with tilt 0/30/60/90 visibly tip from side-on to top-down
  - at tilt 40, spin 0/30/60/90 visibly turns them
- Every example renders in the browser: fan, square_spiral, string_art, tree, and the six surfaces. Each surface demo uses `spin = shape_slider * 4` and `tilt = 30 + shape_slider * 2`, so it tumbles on two axes. The 30° offset keeps the default view from starting edge-on.
- Errors: an old 5-argument call says "torus takes 6 argument(s) but was given 5". Wrong types give "… expects a Point and five ints: center, size, spin, tilt, start, end".
- A scene with all six surfaces stays near 1,850 paths and about 3,800 of the 250,000 steps. The rotation change doesn't change either number.
- `gleam test`: 88 pass. The only failures are the expected Problem 13 (`public_url`) and Problem 14 (`video_url`). `gleam test -- q1` passes.

Still open:
- Browsers that saved an example under the old 5-argument signature keep their saved code, because saved code always wins. Those examples now show the argument-count error until they are edited. The dev browser's copies were updated (only exact, unedited old defaults were replaced), but other browsers and a deployed site's visitors are not migrated.
- The gomboc is a visual stand-in, not a true mono-monostatic body. The pentomino is fixed to the F shape. extension.txt originally said "groombuk" and "pentominoe()"; these were read as Gömböc and pentomino.
- There is no `detail` argument (grid density is fixed per surface), and no roll about the viewing axis.
- Drag-to-rotate in the UI is out of scope.
- Deploying (`public_url`), the video (`video_url`), and the video's own draw function are not done. The video's draw function must not go in examples.gleam.
