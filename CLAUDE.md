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
`(center, size, spin, tilt, start, end)`, and return ordinary `List(Path)` values whose strokes
are spread across the start..end time window. spin turns a surface about its vertical axis
and tilt tips it toward the viewer, both in degrees. Tilt 0 is a side view and 90 looks
straight down.

- `src/shape.gleam` has a `Polyline(points: List(Point))` shape beside `Line`: one continuous
  stroke, revealed by cumulative length across its single start..end window
  (`canvas.mjs` `drawUpToU`; a 2-point path keeps the old per-segment code path, so Lines
  draw exactly as before). It is in `evaluator.constructors`, `drawing.to_shape`,
  `render.render_path` and the editor's reference list, so user code can build one too.
- `src/surfaces.gleam` holds the float 3D math. Each surface produces model-space 3D strips
  (`Strip`: points drawn as one stroke). Most come from a parametric `Grid` (through
  `grid_strips`: one strip per ring and per cross-section; a twisted `Seam` joins a ring and
  its partner into one loop, which is the Möbius edge). The hyperboloid lists its rings and
  rulings as strips. The gomboc uses `zigzag_strips`, which reverses every other
  cross-section, so each meridian starts where the last ended. Then `place_strips`
  centres them, scales them so `size` is the outer radius, rotates them by spin and
  then tilt (`rotate`), and perspective-projects them (`project`), returning `Stroke`s that
  carry their scaled model-space length. The pentomino lists cube edges and uses `place`,
  which is `place_strips` on 2-point strips turned back into segments. A new surface needs
  only its own model strips.
  `src/surfaces_ffi.mjs` supplies `sin`/`cos`, which gleam/float lacks.
- `src/builtins.gleam` registers the surfaces. `torus` uses `builtin_torus`, and the
  others use `surface_builtins()`. Torus, mobius, hyperboloid, klein and gomboc go through
  `run_strokes` and `timed_strokes`: one `Path(Polyline)` per stroke, strokes one after
  another, each getting a share of the window in proportion to its model-space length
  (so timing doesn't shift as spin, tilt or the camera turn it), and at least one tick so
  nothing pops in. The pentomino still goes through `run_surface` and `timed_paths` (one
  `Path(Line)` per edge). Both share `with_surface_args`, which checks the arguments.
- `src/figures.gleam` holds eight modeled figures (babel, liberty, tesseract, dna, penrose,
  moai, campanile, grizzly) with the same six arguments as the surfaces, registered with `stroked` in
  `surface_builtins()`. They are built from a primitive kit of model-space strips:
  `ellipsoid`/`ovoid`, `limb` (tapered cylinder between two points), `block`/`cuboid`/`box`,
  `ring` and `path`. Most go through `surfaces.place_strips`; tesseract and penrose use
  `surfaces.place_strips_about` (a fixed middle and radius) so the tesseract doesn't rescale
  as it turns and the penrose knows exactly where the camera is (`surfaces.camera_distance`).
- `src/camera.gleam` and `src/camera_ffi.mjs` hold the drag camera (yaw, pitch). The state
  lives in JS, outside the app's `Model`, so `Model` stays exactly as the graders may build
  it. `surfaces.place_strips` applies the camera through `orbit`, after spin and tilt. In
  `app.gleam`, `CameraMoved` re-runs the drawing without resetting the clock.
- `src/examples.gleam` has one demo drawing per surface and per figure. The drawing for the video must
  NOT go in examples.gleam, because the video has to use a draw function that isn't in
  that file.

## Status

Last updated 2026-12-01.

Working and verified:
- Campanile and grizzly figures (extension.txt not updated by Claude; the user is doing it):
  - campanile (Sather Tower): 29 strokes, 358 steps. Base, shaft, four clock faces, clock
    band, ledge, belfry with two arched windows per side, cornice, pyramid spire, lantern,
    drawn base up. Its blocks use `solid` (2 strokes each). With 6-stroke boxes the thin
    slabs' short uprights each got the one-tick minimum and several started in the same
    tick: a 5.9x burst in the browser.
  - grizzly: 68 strokes, 1,253 steps. Faces -x, so spin 0 is its profile. Second attempt:
    the first (thin limbs, stick snout, small hump) read as a generic quadruped in
    profile. Legs need 4 side lines; `limb`'s 2 lines overlap when seen from the side.
  - Draw-in, measured as lit-pixel rate per ms over three replays each (Replay button;
    switching drawings and replaying at once skews the numbers): campanile 2.4x the
    median rate, grizzly 2.7x, no frame over 3x, no long frames.
  - Recognizability: the campanile reads as Sather Tower from every side (spin 0 and 90
    match, since it's four-way symmetric). The grizzly reads as a bear in profile and at
    3/4 (stylized; the leg-top rings show through the body). Drag and double-click
    reset work on both.
  - Every earlier example (surfaces, figures, Lines) is byte-identical at sliders
    0/10/37/100. The grizzly example uses size 320 so it fits the canvas.
- Modeled figures (babel, liberty, tesseract, dna, penrose, moai):
  - Paths and steps (example at slider 10): babel 71 paths, 476 steps; liberty 73, 646;
    tesseract 20, 73; dna 27, 253; penrose 19, 64; moai 60, 201. All 12 surfaces and
    figures in one scene: 496 paths, 4,239 of 250,000 steps.
  - Draw-in in the browser at 60 fps (lit pixels per frame): peak/median ink babel 3.0,
    liberty 2.6, tesseract 2.3, dna 2.1, penrose 1.5, moai 2.3, with no instant paths.
    Penrose pauses about 17 frames while its seam edges retrace beam-1 edges already on
    screen; that is the illusion, not a burst.
  - Recognizability, checked at spin 0/90 and tilt 0/30: babel reads as a tiered tower
    with a spiral ramp from any side. Liberty is clear from the front (torch arm, spiked
    crown, tablet) and a narrow profile from the side; it is stylized, with a ball-like
    torso. Tesseract: spin 0 and 90 look identical (a quarter turn in x-w maps the
    hypercube onto itself); spins 0-100 show the inner cell sliding out through a side.
    DNA reads clearly. Moai reads clearly from the front and in profile.
  - Penrose: the default example (slider 10 -> spin 0, tilt 0, camera at rest) shows the
    classic impossible triangle, apex up and centred; dragging pulls it into three
    separate beams, and double-click restores it. Seam corners land on identical pixels
    at the default view and on none when turned.
  - Gorilla: attempted twice (ellipsoid torso, then a chest-and-hips build with a big low
    head and vertical arms) and left out. The profile read as a hunched quadruped, but
    from the front and at 3/4 it was a tangle of ellipsoids, not a gorilla.
  - Every example that existed before is byte-identical at sliders 0/10/37/100, and so
    is every surface's output (place_strips now calls place_strips_about).
- Smooth draw-in for torus, mobius, hyperboloid, klein and gomboc (Polyline strokes):
  - Cause: Path times are whole tenths, and each surface split its 0..40 window evenly
    over 216-480 one-segment Lines. Integer division gave 9 of every 10 lines end == start
    (torus 344 of 384, mobius 320/360, hyperboloid 176/216, klein 440/480, gomboc
    328/368), and those appear complete the instant their tick arrives, so about 9 lines
    popped in together every tenth. Replaying canvas.mjs at 60 fps, peak ink per frame was
    9-23x the mean. The pentomino (44 lines, 1.1 per tick, 4 instant) was barely affected.
  - Fix: each ring, cross-section, meridian, ruling and the Möbius edge loop is one
    `Path(Polyline)`, revealed by length, with strokes timed by model-space length.
  - After (node replay, slider 0): 0 instant paths on all five; peak/mean ink 1.8-3.0x.
    In the browser at 60 fps (lit-pixel count per frame, no interaction): peak/median
    ink torus 2.6, mobius 1.6, hyperboloid 2.8, klein 1.4, gomboc 2.2, no frame over 3x
    the median, no stalls. The unchanged pentomino still shows 9.2x (its 4 instant edges).
  - Paths and steps (example at slider 0, before -> after): torus 384 -> 28 paths, 416 ->
    444 steps; mobius 360 -> 43, 392 -> 435; hyperboloid 216 -> 55, 248 -> 303; klein
    480 -> 29, 512 -> 541; gomboc 368 -> 27, 400 -> 427; pentomino 44, 76 (unchanged).
    Steps are charged per stroke point.
  - Appearance: every surface draws exactly the same set of segments as before at sliders
    0/10/37/100. Fan, square_spiral, string_art, tree and pentomino produce byte-identical
    paths, and replaying old vs new `drawUpToU` gives identical canvas calls for every
    Line path at 201 reveal points.
  - Checked in the browser: all six draw in smoothly; a mid-draw drag keeps the ink
    already drawn; double-click resets; the slider changes the picture and returning to
    the same value restores it pixel for pixel (a slider change replays the draw-in from
    the start, as `rerun` always has when the paths change); fan and tree render
    normally; no console errors.
  - Remaining unevenness is pen speed, not pops: a stroke deserving about 1.4 ticks gets
    1 or 2 whole ticks, so e.g. gomboc meridians alternate about 2x in speed. A stroke that
    would round to no time gets one tick and overlaps the next one's start.
- Gomboc draw-in (fixed the stutter):
  - Cause: its 16 meridians all ran from the top pole to the bottom one. Before each one, the pen leapt the body's full height back to the top: 16 leaps over 150 px, the longest 341 px at slider 10 (447 at slider 0). Every leap the torus makes is under 150 px.
  - Ruled out: segments under 2 px (none), duplicate segments (none), gaps or overlaps in the times (none: 368 lines evenly spread over 0..40 by index, like the torus), and frame rate. On a hard-refreshed page both run at 60 fps with no dropped frames.
  - Fix: `zigzag_edges` (now `zigzag_strips`) draws the meridians alternately up and down. Now the longest leap is 93 px and there are 11 lifts, all between rings. The gomboc keeps the same 368 lines, the same set of segments, and the same time slots. At 0.25× in the browser the meridians fan out as one continuous zigzag.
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
- The tests in test/ only call `app.init`, `update` and `view` (through Lustre's simulator, which runs no effects), and they read `public_url` and `video_url`. `Model`, those functions, both URLs, and the canvas (`id="animation-canvas"`, `class="canvas"`) are unchanged. `Msg` only gained `CameraMoved`. No file in test/ imports `shape`, so adding `Polyline` can't break their compilation.
- All six surfaces take `(center, size, spin, tilt, start, end)`. Both rotations happen in `surfaces.rotate`, so all six behave the same way. There is no built-in tilt or wobble anymore. The line counts are torus 384, mobius 360, hyperboloid 216, klein 480, gomboc 368 and pentomino 44, drawn as 28, 43, 55, 29, 27 and 44 paths. A size of 0 or less draws nothing.
- Tilt 0 is a side view. A flat surface shows edge-on as a thin band, but perspective keeps it from becoming a line: the torus is 208 px high at size 300. Tilt 90 looks straight down, and a negative tilt looks up from below.
- Checked in the browser with a scratch grid of 8 copies per surface:
  - torus, mobius and klein at spin 0 with tilt 0/30/60/90 visibly tip from side-on to top-down
  - at tilt 40, spin 0/30/60/90 visibly turns them
- Every example renders in the browser: fan, square_spiral, string_art, tree, and the six surfaces. Each surface demo uses `spin = shape_slider * 4` and `tilt = 30 + shape_slider * 2`, so it tumbles on two axes. The 30° offset keeps the default view from starting edge-on.
- Errors: an old 5-argument call says "torus takes 6 argument(s) but was given 5". Wrong types give "… expects a Point and five ints: center, size, spin, tilt, start, end".
- A scene with all six surfaces (size 150, slider 10) is 226 paths and 2,367 of the 250,000 steps (it was 1,852 paths and 3,811 steps with one Line per segment).
- `gleam test`: 89 pass. The only failure is the expected Problem 14 (`video_url`); Problem 13 passes now that `public_url` is set (committed as "Set public_url"). `gleam test -- q1`, `-- q9`, `-- q10` and `-- q11` pass.

Still open:
- Browsers that saved an example under the old 5-argument signature keep their saved code, because saved code always wins. Those examples now show the argument-count error until they are edited. The dev browser's copies were updated (only exact, unedited old defaults were replaced), but other browsers and a deployed site's visitors are not migrated.
- Figures: the penrose draws only the edges visible from its default view, so from other
  angles it shows three open beam outlines, not full boxes. Liberty's crown spikes and
  torch handle are single lines. The tesseract's 3D spin is fixed at 0 (spin drives the
  4D turn); tilt and the camera turn it in 3D. No gorilla. The campanile has no
  ornament (no pilasters, louvres or bells), and its belfry has two arches per side.
- The gomboc is a visual stand-in, not a true mono-monostatic body. The pentomino is fixed to the F shape. extension.txt originally said "groombuk" and "pentominoe()"; these were read as Gömböc and pentomino.
- There is no `detail` argument (grid density is fixed per surface), and no roll about the viewing axis.
- Path times are still whole tenths, so a surface stroke's pen speed is quantized (see the smooth draw-in entry). The pentomino still uses one Line per edge, with 4 edges that appear instantly; it isn't reported as stuttering.
- At slider 10 the mobius, hyperboloid and pentomino also lift the pen more than 150 px (between neighbouring rungs, rulings or cube edges). They weren't reported as stuttering, so their order is unchanged. If one ever is, check its pen lifts first: see the gomboc entry above.
- Drag camera:
  - Touch drag and double-tap to reset have not been tried on a real touch device. Double-tap depends on the browser sending `dblclick` for a touch.
  - The camera is not saved across reloads, and pitch is not clamped, so a surface can be turned upside down.
- The video (`video_url`) and the video's own draw function are not done. The video's draw function must not go in examples.gleam.
