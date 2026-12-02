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
`(center, size, angle, start, end)`, and return ordinary `List(Path)` values whose lines are
spread across the start..end time window.

- `src/surfaces.gleam` holds the float 3D math. Each surface produces model-space 3D edges.
  Most come from a parametric `Grid` (through `grid_edges`, whose `Seam` handles twisted
  wraps), while the hyperboloid and pentomino list their edges directly. Then `place`
  centres them, scales them so `size` is the outer radius, rotates them (`rotate`), and
  perspective-projects them (`project`). A new surface needs only its own model edges.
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
- All six surfaces are built-ins with one shared argument order. The line counts are torus 384, mobius 360, hyperboloid 216, klein 480, gomboc 368 and pentomino 44. A size of 0 or less draws nothing.
- Rotation: the angle spins a surface about its vertical axis, and the view elevation wobbles between 20° and 50° (35° ± 15°·sin angle). The camera distance is 4·size and the thickness is 2. In the browser, every surface was checked at sliders 0, 12, 23, 35 and 50: each was recognizable, turned with the slider, and never went flat. The thinnest projected height/width ratio over sliders 0–100 is 0.40 (klein).
- Shape checks:
  - The Möbius strip's single edge draws first, as one closed 80-line loop.
  - The hyperboloid shows both families of straight rulings.
  - The Klein bottle is the bottle immersion, laid flat so its outline never turns edge-on.
- A scene with all six surfaces in one draw renders in the browser. It uses 1,851 paths and 3,792 of the 250,000 steps (1.5%).
- Bad calls (wrong argument count or wrong types) give a type error naming the surface. The app keeps running.
- `gleam test`: 88 pass. The only failures are the expected Problem 13 (`public_url`) and Problem 14 (`video_url`). `gleam test -- q1` passes.

Still open:
- The gomboc is a visual stand-in, not a true mono-monostatic body. The pentomino is fixed to the F shape. extension.txt originally said "groombuk" and "pentominoe()"; these were read as Gömböc and pentomino.
- There is no `detail` argument (grid density is fixed per surface), and no independent control of a third rotation axis.
- The torus's `size` now means the outer radius, not the large radius, so a saved torus drawing renders about 30% smaller than before.
- Deploying (`public_url`), the video (`video_url`), and the video's own draw function are not done.
