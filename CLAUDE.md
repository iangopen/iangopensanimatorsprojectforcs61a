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
