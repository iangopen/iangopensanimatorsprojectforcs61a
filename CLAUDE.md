# CS 61A Animator — standing rules for every session

Also follow everything in AGENTS.md.

## Rules

- Never edit, add, or delete anything in `test/`. The graders run their own copy of those files, and any compile break against them costs every point.
- Never rename or change the arguments of existing functions or types in `evaluator.gleam`, `parser.gleam`, `builtins.gleam`, `errors.gleam`, `limits.gleam`, or `mutable_dict.gleam`, or of `init`, `update`, `view`, `public_url`, or `video_url` in `app.gleam`. Only add new ones.
- Never modify the `Point`, `Line`, or `Path` types or constructors.
- Only ever open `localhost` (the app from `gleam dev`, at http://localhost:8000) in a browser. Never open any external animator site.
- Run the full `gleam test` suite after every change, and fix any failure before moving on.

## Design

The extension is described in `extension.txt`: a 3D wireframe system of surface built-ins
(torus, mobius, hyperboloid, klein, …). Each surface maps a 2-parameter grid to 3D points,
rotates them, perspective-projects them to 2D, and returns ordinary `List(Path)` values whose
lines are spread across a start..end time window.

- `src/surfaces.gleam` — the float 3D math (parametric grid, rotation, projection, wireframe
  segments). `src/surfaces_ffi.mjs` supplies `sin`/`cos`, which gleam/float lacks.
- `src/builtins.gleam` — registers each surface as a built-in and turns its segments into
  timed `Path` values (`timed_paths`).
- `src/examples.gleam` — demo drawings (e.g. `torus`).

## Status

Last updated 2026-12-01.

Working and verified:
- `torus(center, size, angle, start, end)` is registered in builtins.gleam. It returns 384 Paths: 12 rings of 16 lines, then 16 cross-sections of 12 lines. Their times split start..end evenly.
- Defaults: a 16×12 grid, tube radius 0.4·size, rotation by angle° about x plus a fixed 25° y tilt, camera distance 4·(size + tube), and thickness 2. A size of 0 or less draws nothing.
- One torus costs about 400 of the 250,000 evaluation steps. 50 tori in one drawing still fit. About 260 tori hit the 100,000-path limit and show a clean error.
- Bad calls show a type error in the app and nothing crashes: the wrong argument count gives "torus takes 5 argument(s)…", and wrong argument types give "torus expects a Point and four ints…". This was checked in the browser.
- The "torus" demo drawing is in examples.gleam. It was checked in the browser: it draws in over 4 s, and moving the slider rotates it.
- `gleam test`: 88 pass. The 2 failures were already there before this work: Problem 13 `public_url` and Problem 14 `video_url` are empty in app.gleam. `gleam test -- q1` passes.

Still open:
- More surfaces: mobius (its grid wraps with a twist, so it needs its own wrap rule in `wireframe`), hyperboloid, klein, and the others in extension.txt.
- Rotation about all 3 axes. Right now there is one angle plus a fixed tilt.
- The `detail` argument for grid density.
- Near angle 90° (slider ≈ 22–23) the torus is almost edge-on. That is expected for x-axis rotation.
