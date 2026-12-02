//// Modeled figures: shapes with no single formula, built from simple 3D parts
//// (see extension.txt).
////
//// The primitive kit (ellipsoid, limb, block, ring, path) makes model-space
//// strips, each part placed by its own center, axis vectors, or end points. A
//// figure is the list of its parts' strips in drawing order, and it goes through
//// the same pipeline as the surfaces (surfaces.place_strips: centre, scale to
//// size, spin, tilt, drag camera, perspective), so it behaves exactly like them.
//// Coordinates are y up, with the figure's front facing the viewer (-z).

import gleam/float
import gleam/int
import gleam/list
import surfaces.{type Strip, type Stroke, type Vec3, Vec3}

const pi = 3.141592653589793

const tau = 6.283185307179586

@external(javascript, "./surfaces_ffi.mjs", "sin")
fn sin(x: Float) -> Float

@external(javascript, "./surfaces_ffi.mjs", "cos")
fn cos(x: Float) -> Float

// ── The primitive kit ─────────────────────────────────────────────────────────

/// A closed loop of n segments around center, in the plane of the vectors a and
/// b: the point at angle t is center + a·cos t + b·sin t. With a and b
/// perpendicular this is an ellipse whose semi-axes are a and b.
pub fn ring(center: Vec3, a: Vec3, b: Vec3, n: Int) -> Strip {
  list.map(upto(n), fn(i) {
    let t = tau *. fraction(i % n, n)
    add(center, add(scale(a, cos(t)), scale(b, sin(t))))
  })
}

/// An ellipsoid at center whose semi-axes are the vectors ax, ay (its "up"), and
/// az. It is drawn as rings rings around ay, bottom to top, then meridians
/// loops, each running over both poles (so 2 × meridians meridian lines).
pub fn ellipsoid(
  center: Vec3,
  ax: Vec3,
  ay: Vec3,
  az: Vec3,
  rings: Int,
  meridians: Int,
) -> List(Strip) {
  let latitudes =
    list.map(upto(rings - 1), fn(k) {
      let theta = pi *. fraction(k + 1, rings + 1)
      ring(
        sub(center, scale(ay, cos(theta))),
        scale(ax, sin(theta)),
        scale(az, sin(theta)),
        24,
      )
    })
  let loops =
    list.map(upto(meridians - 1), fn(i) {
      let phi = pi *. fraction(i, meridians)
      let side = add(scale(ax, cos(phi)), scale(az, sin(phi)))
      ring(center, scale(ay, -1.0), side, 24)
    })
  list.append(latitudes, loops)
}

/// An ellipsoid with semi-axes along x, y and z.
pub fn ovoid(
  center: Vec3,
  rx: Float,
  ry: Float,
  rz: Float,
  rings: Int,
  meridians: Int,
) -> List(Strip) {
  ellipsoid(
    center,
    Vec3(rx, 0.0, 0.0),
    Vec3(0.0, ry, 0.0),
    Vec3(0.0, 0.0, rz),
    rings,
    meridians,
  )
}

/// A tapered cylinder (a cone when one radius is 0) from a to b, with radius ra
/// at a and rb at b: its ring at a, then lines straight side lines from a to b,
/// then its ring at b. A ring of radius 0 is left out.
pub fn limb(a: Vec3, b: Vec3, ra: Float, rb: Float, lines: Int) -> List(Strip) {
  let #(u, w) = across(sub(b, a))
  let circle = fn(c, r) { ring(c, scale(u, r), scale(w, r), 12) }
  let sides =
    list.map(upto(lines - 1), fn(i) {
      let t = tau *. fraction(i, lines)
      let d = add(scale(u, cos(t)), scale(w, sin(t)))
      [add(a, scale(d, ra)), add(b, scale(d, rb))]
    })
  list.flatten([
    case ra >. 0.0 {
      True -> [circle(a, ra)]
      False -> []
    },
    sides,
    case rb >. 0.0 {
      True -> [circle(b, rb)]
      False -> []
    },
  ])
}

/// A six-sided block from its four bottom corners and four top corners, each in
/// order around the face: the bottom loop, the four uprights, then the top loop.
/// Unequal faces make a tapered block, a wedge, or a frustum.
pub fn block(bottom: List(Vec3), top: List(Vec3)) -> List(Strip) {
  let close = fn(face) {
    case face {
      [first, ..] -> list.append(face, [first])
      [] -> []
    }
  }
  list.flatten([
    [close(bottom)],
    list.map(list.zip(bottom, top), fn(pair) { [pair.0, pair.1] }),
    [close(top)],
  ])
}

/// A box at center whose half-extents are the vectors ex, ey (its "up"), and ez.
pub fn cuboid(center: Vec3, ex: Vec3, ey: Vec3, ez: Vec3) -> List(Strip) {
  let corner = fn(sx, sy, sz) {
    add(center, add(scale(ex, sx), add(scale(ey, sy), scale(ez, sz))))
  }
  block(
    [
      corner(-1.0, -1.0, -1.0),
      corner(1.0, -1.0, -1.0),
      corner(1.0, -1.0, 1.0),
      corner(-1.0, -1.0, 1.0),
    ],
    [
      corner(-1.0, 1.0, -1.0),
      corner(1.0, 1.0, -1.0),
      corner(1.0, 1.0, 1.0),
      corner(-1.0, 1.0, 1.0),
    ],
  )
}

/// An axis-aligned box at center with half-extents hx, hy, hz.
pub fn box(center: Vec3, hx: Float, hy: Float, hz: Float) -> List(Strip) {
  cuboid(center, Vec3(hx, 0.0, 0.0), Vec3(0.0, hy, 0.0), Vec3(0.0, 0.0, hz))
}

/// A swept path: the points of f(t) for n + 1 evenly spaced t from 0 to 1, as
/// one strip.
pub fn path(n: Int, f: fn(Float) -> Vec3) -> Strip {
  list.map(upto(n), fn(i) { f(fraction(i, n)) })
}

// ── The figures ───────────────────────────────────────────────────────────────
//
// Each takes (cx, cy, size, spin, tilt) like the surfaces and returns its placed
// strokes, in the order they draw. Each stays under about 80 strokes.

/// The Tower of Babel: 7 stacked tiers, each a little narrower than the one
/// below, drawn base up (bottom ring, 8 uprights, top ring), then a ramp winding
/// 3.5 times round the outside from the ground to the top as one long stroke.
/// 71 strokes.
pub fn babel_strokes(
  cx: Int,
  cy: Int,
  size: Int,
  spin: Int,
  tilt: Int,
) -> List(Stroke) {
  let tiers = 7
  let height = 0.34
  let radius = fn(k) { 1.0 -. 0.11 *. int.to_float(k) }
  let tier = fn(k) {
    let y = height *. int.to_float(k)
    limb(
      Vec3(0.0, y, 0.0),
      Vec3(0.0, y +. height, 0.0),
      radius(k),
      radius(k) *. 0.93,
      8,
    )
  }
  let total = height *. int.to_float(tiers)
  let ramp =
    path(160, fn(t) {
      let y = total *. t
      let k = int.min(float.truncate(y /. height), tiers - 1)
      let inside = height *. int.to_float(k)
      // Follow the tier's taper, a little outside its wall.
      let r = radius(k) *. { 1.0 -. 0.07 *. { y -. inside } /. height } +. 0.06
      let a = tau *. 3.5 *. t
      Vec3(r *. cos(a), y, r *. sin(a))
    })
  list.append(list.flat_map(upto(tiers - 1), tier), [ramp])
  |> surfaces.place_strips(cx, cy, size, spin, tilt)
}

/// The Statue of Liberty on her pedestal: a base slab and tapered pedestal, a
/// flared robe, torso, head, a crown band with 7 spikes, the raised right arm
/// holding the torch and its flame, then the left arm and the tablet it holds.
/// 73 strokes.
pub fn liberty_strokes(
  cx: Int,
  cy: Int,
  size: Int,
  spin: Int,
  tilt: Int,
) -> List(Stroke) {
  let head = Vec3(0.0, 3.36, 0.0)
  let crown =
    list.map(upto(6), fn(i) {
      let a = { -72.0 +. 24.0 *. int.to_float(i) } *. pi /. 180.0
      let d = Vec3(sin(a), cos(a), 0.15)
      let from = add(head, Vec3(0.16 *. sin(a), 0.1 +. 0.08 *. cos(a), 0.0))
      [from, add(from, scale(d, 0.34))]
    })
  // Her right hand (the viewer's left) is raised; her left holds the tablet.
  let shoulder_r = Vec3(-0.26, 3.02, 0.0)
  let hand_r = Vec3(-0.4, 3.98, 0.04)
  let torch_top = Vec3(-0.42, 4.2, 0.04)
  let cup_top = Vec3(-0.43, 4.3, 0.04)
  let shoulder_l = Vec3(0.26, 3.02, 0.0)
  let elbow_l = Vec3(0.38, 2.62, -0.02)
  let hand_l = Vec3(0.24, 2.78, -0.2)
  let up = rotate_z(Vec3(0.0, 0.28, 0.0), 14.0)
  let wide = rotate_z(Vec3(0.15, 0.0, 0.0), 14.0)
  list.flatten([
    box(Vec3(0.0, 0.25, 0.0), 0.75, 0.25, 0.75),
    block(square(0.5, 0.55), square(1.4, 0.45)),
    limb(Vec3(0.0, 1.4, 0.0), Vec3(0.0, 2.62, 0.0), 0.42, 0.26, 8),
    ovoid(Vec3(0.0, 2.86, 0.0), 0.3, 0.34, 0.22, 2, 3),
    ovoid(head, 0.15, 0.19, 0.16, 2, 3),
    [
      ring(
        add(head, Vec3(0.0, 0.1, 0.0)),
        Vec3(0.17, 0.0, 0.0),
        Vec3(0.0, 0.0, 0.17),
        16,
      ),
    ],
    crown,
    limb(shoulder_r, hand_r, 0.08, 0.06, 3),
    limb(hand_r, torch_top, 0.04, 0.05, 2),
    limb(torch_top, cup_top, 0.07, 0.11, 4),
    ellipsoid(
      add(cup_top, Vec3(0.0, 0.13, 0.0)),
      Vec3(0.07, 0.0, 0.0),
      Vec3(0.0, 0.13, 0.0),
      Vec3(0.0, 0.0, 0.07),
      2,
      2,
    ),
    limb(shoulder_l, elbow_l, 0.07, 0.06, 2),
    limb(elbow_l, hand_l, 0.06, 0.05, 2),
    cuboid(Vec3(0.34, 2.68, -0.2), wide, up, Vec3(0.0, 0.0, 0.04)),
  ])
  |> surfaces.place_strips(cx, cy, size, spin, tilt)
}

// A square face of half-width h at height y, corners in order.
fn square(y: Float, h: Float) -> List(Vec3) {
  [
    Vec3(0.0 -. h, y, 0.0 -. h),
    Vec3(h, y, 0.0 -. h),
    Vec3(h, y, h),
    Vec3(0.0 -. h, y, h),
  ]
}

/// A tesseract (4D hypercube): its 16 vertices (±1, ±1, ±1, ±1) turned by spin
/// degrees in the x-w plane, then seen in perspective from a 4D eye on the w axis,
/// which makes the cell nearer it the outer cube and the farther one the inner
/// cube. Turning in x-w swaps them, so as spin grows the inner cube swells
/// through the outer one and turns the hypercube inside out. Tilt and the drag
/// camera then turn the 3D shadow as usual. The w = -1 cell draws first (bottom
/// loop, uprights, top loop), then the w = +1 cell, then the 8 edges joining
/// them: 20 strokes holding all 32 edges.
pub fn tesseract_strokes(
  cx: Int,
  cy: Int,
  size: Int,
  spin: Int,
  tilt: Int,
) -> List(Stroke) {
  let a = int.to_float(spin) *. pi /. 180.0
  let eye = 3.0
  let vertex = fn(x, y, z, w) {
    let x2 = x *. cos(a) -. w *. sin(a)
    let w2 = x *. sin(a) +. w *. cos(a)
    scale(Vec3(x2, y, z), eye /. { eye -. w2 })
  }
  let cell = fn(w) {
    block(
      [
        vertex(-1.0, -1.0, -1.0, w),
        vertex(1.0, -1.0, -1.0, w),
        vertex(1.0, -1.0, 1.0, w),
        vertex(-1.0, -1.0, 1.0, w),
      ],
      [
        vertex(-1.0, 1.0, -1.0, w),
        vertex(1.0, 1.0, -1.0, w),
        vertex(1.0, 1.0, 1.0, w),
        vertex(-1.0, 1.0, 1.0, w),
      ],
    )
  }
  let joins =
    list.flat_map([-1.0, 1.0], fn(x) {
      list.flat_map([-1.0, 1.0], fn(y) {
        list.map([-1.0, 1.0], fn(z) {
          [vertex(x, y, z, -1.0), vertex(x, y, z, 1.0)]
        })
      })
    })
  // A fixed frame, so the shadow doesn't rescale itself as it turns: no
  // vertex's shadow is farther than 2.7 from the middle at any angle.
  list.flatten([cell(-1.0), cell(1.0), joins])
  |> surfaces.place_strips_about(
    Vec3(0.0, 0.0, 0.0),
    2.7,
    cx,
    cy,
    size,
    0,
    tilt,
  )
}

/// A DNA double helix, 2.5 turns standing upright: its two backbones, each one
/// stroke from bottom to top, offset round the axis by 150° (so the grooves
/// between them are unequal, as in real DNA), then 25 base-pair rungs from the
/// bottom up. 27 strokes.
pub fn dna_strokes(
  cx: Int,
  cy: Int,
  size: Int,
  spin: Int,
  tilt: Int,
) -> List(Stroke) {
  let turns = 2.5
  let height = 7.0
  let at = fn(t, phase) {
    let a = tau *. turns *. t +. phase
    Vec3(cos(a), height *. { t -. 0.5 }, sin(a))
  }
  let offset = 150.0 *. pi /. 180.0
  let rungs = 25
  list.flatten([
    [path(90, at(_, 0.0)), path(90, at(_, offset))],
    list.map(upto(rungs - 1), fn(i) {
      let t = { int.to_float(i) +. 0.5 } /. int.to_float(rungs)
      [at(t, 0.0), at(t, offset)]
    }),
  ])
  |> surfaces.place_strips(cx, cy, size, spin, tilt)
}

/// The Penrose triangle, as the real sculptures make it: three square beams that
/// meet only from one viewpoint. The beams run along x, then y, then z through a
/// grid of unit cubes, so the last beam's end cube lies straight behind the first
/// beam's start cube along the (1, 1, 1) diagonal. That diagonal is turned to
/// point away from the viewer, so at spin 0, tilt 0 with the camera at rest the
/// ends overlap and the triangle looks closed; any turn pulls them apart.
///
/// Perspective would make the far end look smaller than the near one, so every
/// point is first pushed out along its sight line by D / (D - z), where D is the
/// camera's distance. That map keeps straight lines straight, and the camera's
/// projection exactly undoes it, so the default view is the exact (orthographic)
/// drawing: the two ends land on the same pixels. Only the edges seen from that
/// view are drawn (visible_edges), as on the sculptures, since a wireframe with
/// every edge shows through the joints and spoils the illusion. 19 strokes.
pub fn penrose_strokes(
  cx: Int,
  cy: Int,
  size: Int,
  spin: Int,
  tilt: Int,
) -> List(Stroke) {
  let n = 4.0
  let m = n +. 1.0
  let beams = [
    #(Vec3(0.0, 0.0, 0.0), Vec3(m, 1.0, 1.0)),
    #(Vec3(n, 1.0, 0.0), Vec3(m, m, 1.0)),
    #(Vec3(n, n, 1.0), Vec3(m, m, m)),
  ]
  // The view frame: e3 along the (1, 1, 1) diagonal (away from the viewer), e2
  // up the screen, e1 = e2 × e3 across it. The shape's middle is the origin.
  let r3 = 1.7320508075688772
  let r6 = 2.449489742783178
  let r2 = 1.4142135623730951
  let e3 = Vec3(1.0 /. r3, 1.0 /. r3, 1.0 /. r3)
  let e2 = Vec3(-1.0 /. r2, 0.0, 1.0 /. r2)
  let e1 = Vec3(-1.0 /. r6, 2.0 /. r6, -1.0 /. r6)
  let middle = Vec3(m /. 2.0, m /. 2.0, m /. 2.0)
  let to_view = fn(p) {
    let q = sub(p, middle)
    Vec3(dot(q, e1), dot(q, e2), dot(q, e3))
  }
  let radius = 5.0
  let d = surfaces.camera_distance *. radius
  let undo_perspective = fn(p: Vec3) { scale(p, d /. { d -. p.z }) }
  // Centre the drawing on its own extent across the screen (a sideways shift
  // in the view frame keeps the seam on the sight line).
  let edges = list.map(visible_edges(beams), list.map(_, to_view))
  let points = list.flatten(edges)
  let extent = fn(get) {
    let values = list.map(points, get)
    case values {
      [first, ..] ->
        {
          list.fold(values, first, float.min)
          +. list.fold(values, first, float.max)
        }
        /. 2.0
      [] -> 0.0
    }
  }
  let shift =
    Vec3(extent(fn(p: Vec3) { p.x }), extent(fn(p: Vec3) { p.y }), 0.0)
  list.map(edges, list.map(_, fn(p) { undo_perspective(sub(p, shift)) }))
  |> surfaces.place_strips_about(
    Vec3(0.0, 0.0, 0.0),
    radius,
    cx,
    cy,
    size,
    spin,
    tilt,
  )
}

// The edges of a union of axis-aligned boxes that a viewer looking along
// (1, 1, 1) sees, as the solid would show them: each box's 12 edges are cut into
// short steps, and a step is kept when it is a real crease of the solid's surface
// (not a seam across a flat face, nor buried inside), no box lies between it and
// the viewer, and no earlier box already drew it. Each run of kept steps is one
// straight strip. This is computed once from the beams, at the default view, so
// the drawing is the sculpture's: turned, the same edges show the beams apart.
fn visible_edges(boxes: List(#(Vec3, Vec3))) -> List(Strip) {
  let tiny = 0.001
  let occupied = fn(p: Vec3) {
    list.any(boxes, fn(b) {
      let #(lo, hi) = b
      p.x >. lo.x
      && p.x <. hi.x
      && p.y >. lo.y
      && p.y <. hi.y
      && p.z >. lo.z
      && p.z <. hi.z
    })
  }
  // Toward the viewer is -(1, 1, 1). Does that ray from p pass through the
  // inside of a box?
  let hidden = fn(p: Vec3) {
    list.any(boxes, fn(b) {
      let #(lo, hi) = b
      // Along every axis the ray runs at -1 per unit t, so the box's slab on an
      // axis is crossed for t between p - hi and p - lo.
      let enter =
        float.max(p.x -. hi.x, float.max(p.y -. hi.y, p.z -. hi.z)) +. tiny
      let leave =
        float.min(p.x -. lo.x, float.min(p.y -. lo.y, p.z -. lo.z)) -. tiny
      leave >. float.max(enter, tiny)
    })
  }
  // Is the point on box b's edge running along axis (0 x, 1 y, 2 z)?
  let on_edge = fn(b: #(Vec3, Vec3), p: Vec3, axis) {
    let #(lo, hi) = b
    let at = fn(v, l, h) {
      float.absolute_value(v -. l) <. tiny
      || float.absolute_value(v -. h) <. tiny
    }
    let within = fn(v, l, h) { v >. l -. tiny && v <. h +. tiny }
    case axis {
      0 -> within(p.x, lo.x, hi.x) && at(p.y, lo.y, hi.y) && at(p.z, lo.z, hi.z)
      1 -> within(p.y, lo.y, hi.y) && at(p.x, lo.x, hi.x) && at(p.z, lo.z, hi.z)
      _ -> within(p.z, lo.z, hi.z) && at(p.x, lo.x, hi.x) && at(p.y, lo.y, hi.y)
    }
  }
  // The four points just off p around an edge along axis, in turn round it.
  let around = fn(p: Vec3, axis) {
    let #(a, b) = case axis {
      0 -> #(Vec3(0.0, tiny, 0.0), Vec3(0.0, 0.0, tiny))
      1 -> #(Vec3(tiny, 0.0, 0.0), Vec3(0.0, 0.0, tiny))
      _ -> #(Vec3(tiny, 0.0, 0.0), Vec3(0.0, tiny, 0.0))
    }
    [
      add(p, add(a, b)),
      add(p, sub(a, b)),
      sub(p, add(a, b)),
      sub(p, sub(a, b)),
    ]
  }
  // A crease: the solid fills one or three of the four quarters round the edge,
  // or two opposite ones. Two side by side is a flat face; none or four is no
  // surface at all.
  let crease = fn(p, axis) {
    let filled = list.map(around(p, axis), occupied)
    case filled {
      [True, False, False, False]
      | [False, True, False, False]
      | [False, False, True, False]
      | [False, False, False, True]
      | [True, True, True, False]
      | [True, True, False, True]
      | [True, False, True, True]
      | [False, True, True, True]
      | [True, False, True, False]
      | [False, True, False, True] -> True
      _ -> False
    }
  }
  list.index_map(boxes, fn(b, k) { #(b, list.take(boxes, k)) })
  |> list.flat_map(fn(pair) {
    let #(#(lo, hi), earlier) = pair
    list.flat_map([0, 1, 2], fn(axis) {
      list.flat_map([#(0, 0), #(1, 0), #(0, 1), #(1, 1)], fn(sides) {
        let #(s, t) = sides
        // The edge along axis at the chosen low/high sides of the other two.
        let point = fn(along) {
          case axis {
            0 -> Vec3(along, pick(s, lo.y, hi.y), pick(t, lo.z, hi.z))
            1 -> Vec3(pick(s, lo.x, hi.x), along, pick(t, lo.z, hi.z))
            _ -> Vec3(pick(s, lo.x, hi.x), pick(t, lo.y, hi.y), along)
          }
        }
        let #(from, to) = case axis {
          0 -> #(lo.x, hi.x)
          1 -> #(lo.y, hi.y)
          _ -> #(lo.z, hi.z)
        }
        let n = float.round({ to -. from } *. 64.0)
        let at = fn(i) { from +. { to -. from } *. fraction(i, n) }
        let kept =
          list.map(upto(n - 1), fn(i) {
            let mid = point({ at(i) +. at(i + 1) } /. 2.0)
            crease(mid, axis)
            && !hidden(mid)
            && !list.any(earlier, on_edge(_, mid, axis))
          })
        runs(kept, 0, [])
        |> list.map(fn(run) { [point(at(run.0)), point(at(run.1))] })
      })
    })
  })
}

// The runs of True in flags, as #(first step, one past the last step), given
// that flags starts at step i.
fn runs(
  flags: List(Bool),
  i: Int,
  acc: List(#(Int, Int)),
) -> List(#(Int, Int)) {
  case flags {
    [] -> list.reverse(acc)
    [False, ..rest] -> runs(rest, i + 1, acc)
    [True, ..] -> {
      let length = count_true(flags, 0)
      runs(list.drop(flags, length), i + length, [#(i, i + length), ..acc])
    }
  }
}

fn count_true(flags: List(Bool), n: Int) -> Int {
  case flags {
    [True, ..rest] -> count_true(rest, n + 1)
    _ -> n
  }
}

fn pick(which: Int, low: Float, high: Float) -> Float {
  case which {
    0 -> low
    _ -> high
  }
}

/// A moai, an Easter Island head: a slab torso, then the tall head (a block that
/// widens slightly upward), the heavy brow ridge, the deep eye sockets beneath
/// it, the long wedge of the nose, the pursed lips and jutting chin, and the long
/// ears. 60 strokes.
pub fn moai_strokes(
  cx: Int,
  cy: Int,
  size: Int,
  spin: Int,
  tilt: Int,
) -> List(Stroke) {
  let face = -0.46
  list.flatten([
    box(Vec3(0.0, 0.5, 0.05), 0.78, 0.5, 0.38),
    block(
      [
        Vec3(-0.5, 1.0, face),
        Vec3(0.5, 1.0, face),
        Vec3(0.5, 1.0, 0.42),
        Vec3(-0.5, 1.0, 0.42),
      ],
      [
        Vec3(-0.56, 3.0, face),
        Vec3(0.56, 3.0, face),
        Vec3(0.56, 3.0, 0.42),
        Vec3(-0.56, 3.0, 0.42),
      ],
    ),
    box(Vec3(0.0, 2.42, face -. 0.1), 0.56, 0.09, 0.12),
    box(Vec3(-0.25, 2.2, face +. 0.02), 0.15, 0.09, 0.07),
    box(Vec3(0.25, 2.2, face +. 0.02), 0.15, 0.09, 0.07),
    block(
      [
        Vec3(-0.17, 1.6, face),
        Vec3(0.17, 1.6, face),
        Vec3(0.17, 1.6, -0.8),
        Vec3(-0.17, 1.6, -0.8),
      ],
      [
        Vec3(-0.06, 2.3, face),
        Vec3(0.06, 2.3, face),
        Vec3(0.06, 2.3, -0.58),
        Vec3(-0.06, 2.3, -0.58),
      ],
    ),
    box(Vec3(0.0, 1.4, face -. 0.06), 0.22, 0.05, 0.06),
    box(Vec3(0.0, 1.14, face -. 0.07), 0.32, 0.12, 0.07),
    box(Vec3(-0.57, 2.0, 0.02), 0.05, 0.48, 0.13),
    box(Vec3(0.57, 2.0, 0.02), 0.05, 0.48, 0.13),
  ])
  |> surfaces.place_strips(cx, cy, size, spin, tilt)
}

/// The Campanile (Sather Tower), drawn base up: a slightly wider base, the tall
/// square shaft, a clock face on each side near its top, the clock band, a
/// balcony ledge, the belfry with two open arched windows on each side, its
/// cornice, then the pointed pyramidal spire and the lantern at its tip.
/// 29 strokes.
pub fn campanile_strokes(
  cx: Int,
  cy: Int,
  size: Int,
  spin: Int,
  tilt: Int,
) -> List(Stroke) {
  let half = 0.5
  let x = Vec3(1.0, 0.0, 0.0)
  let z = Vec3(0.0, 0.0, 1.0)
  // The four sides, each as (its outward normal, the direction across it).
  let sides = [
    #(scale(z, -1.0), x),
    #(x, z),
    #(z, scale(x, -1.0)),
    #(scale(x, -1.0), scale(z, -1.0)),
  ]
  let clocks =
    list.map(sides, fn(side) {
      let #(out, _) = side
      ring(
        add(Vec3(0.0, 5.55, 0.0), scale(out, half +. 0.01)),
        scale(side.1, 0.27),
        Vec3(0.0, 0.27, 0.0),
        20,
      )
    })
  let windows =
    list.flat_map(sides, fn(side) {
      let #(out, along) = side
      list.map([-0.2, 0.2], fn(offset) {
        arch(
          add(Vec3(0.0, 6.4, 0.0), add(scale(out, half), scale(along, offset))),
          along,
          0.12,
          0.55,
        )
      })
    })
  // A square block from height y0 to y1, half-width h0 at the bottom and h1
  // at the top (0 makes a pyramid), drawn as two strokes (see solid).
  let tier = fn(y0, y1, h0, h1) { solid(square(y0, h0), square(y1, h1)) }
  list.flatten([
    tier(0.0, 0.6, 0.62, 0.62),
    tier(0.6, 6.0, half, half),
    clocks,
    tier(5.98, 6.1, 0.54, 0.54),
    tier(6.1, 6.18, 0.64, 0.64),
    tier(6.18, 7.32, half, half),
    windows,
    tier(7.32, 7.42, 0.58, 0.58),
    tier(7.42, 9.3, half, 0.0),
    tier(9.3, 9.54, 0.07, 0.07),
    [[Vec3(0.0, 9.54, 0.0), Vec3(0.0, 9.8, 0.0)]],
  ])
  |> surfaces.place_strips(cx, cy, size, spin, tilt)
}

// A block as two strokes instead of six (bottom and top corners in order round
// their faces): round the bottom, up the first corner and round the top; then
// down the second corner, along the bottom to the third, up it, along the top
// to the fourth, and down it. The second stroke retraces one bottom edge and
// one top edge. A squat block's short uprights would otherwise each be a
// stroke given at least a tenth of a second, and several would start in the
// same tenth and draw in as a burst.
fn solid(bottom: List(Vec3), top: List(Vec3)) -> List(Strip) {
  case bottom, top {
    [b0, b1, b2, b3], [t0, t1, t2, t3] -> [
      [b0, b1, b2, b3, b0, t0, t1, t2, t3, t0],
      [t1, b1, b2, t2, t3, b3],
    ]
    _, _ -> block(bottom, top)
  }
}

// An arched window as one closed stroke: from the sill at bottom-left up its
// side, over a round arch of radius r, down the other side, and back along the
// sill. bottom is the middle of the sill; across runs along the wall; the
// straight sides are tall high.
fn arch(bottom: Vec3, across: Vec3, r: Float, tall: Float) -> Strip {
  let up = Vec3(0.0, 1.0, 0.0)
  let spring = add(bottom, scale(up, tall))
  let curve =
    path(12, fn(t) {
      let a = pi *. { 1.0 -. t }
      add(spring, add(scale(across, r *. cos(a)), scale(up, r *. sin(a))))
    })
  list.flatten([
    [add(bottom, scale(across, 0.0 -. r))],
    curve,
    [add(bottom, scale(across, r)), add(bottom, scale(across, 0.0 -. r))],
  ])
}

/// A grizzly bear on all fours, side on at spin 0 (it faces -x): four thick,
/// short legs with their broad paws first, then the long body sloping down to
/// the rump, the high shoulder hump that grizzlies have, the heavy head slung
/// below the hump with its tapering muzzle and nose, the rounded ears, and the
/// small tail. Each leg has four side lines, so it shows its thickness from the
/// side as well as the front. 68 strokes.
pub fn grizzly_strokes(
  cx: Int,
  cy: Int,
  size: Int,
  spin: Int,
  tilt: Int,
) -> List(Stroke) {
  let leg = fn(x, z, top) {
    list.append(
      limb(Vec3(x, top, z), Vec3(x, 0.12, z), 0.27, 0.22, 4),
      ovoid(Vec3(x -. 0.08, 0.07, z), 0.24, 0.07, 0.19, 1, 2),
    )
  }
  let ear = fn(z) { ovoid(Vec3(-1.02, 1.46, z), 0.1, 0.1, 0.05, 1, 2) }
  list.flatten([
    leg(-0.6, -0.3, 0.85),
    leg(-0.6, 0.3, 0.85),
    leg(0.6, -0.3, 0.8),
    leg(0.6, 0.3, 0.8),
    ellipsoid(
      Vec3(0.05, 0.98, 0.0),
      Vec3(1.0, -0.08, 0.0),
      Vec3(0.04, 0.5, 0.0),
      Vec3(0.0, 0.0, 0.52),
      3,
      3,
    ),
    ovoid(Vec3(-0.5, 1.4, 0.0), 0.46, 0.36, 0.42, 2, 3),
    ovoid(Vec3(-1.12, 1.18, 0.0), 0.33, 0.28, 0.28, 2, 3),
    ovoid(Vec3(-1.42, 1.06, 0.0), 0.22, 0.14, 0.15, 2, 2),
    ovoid(Vec3(-1.63, 1.08, 0.0), 0.05, 0.05, 0.07, 1, 2),
    ear(-0.19),
    ear(0.19),
    ovoid(Vec3(1.04, 1.0, 0.0), 0.09, 0.08, 0.08, 1, 2),
  ])
  |> surfaces.place_strips(cx, cy, size, spin, tilt)
}

// ── Helpers ───────────────────────────────────────────────────────────────────

// Two unit vectors perpendicular to d and to each other.
fn across(d: Vec3) -> #(Vec3, Vec3) {
  let d = normalize(d)
  let helper = case float.absolute_value(d.y) >. 0.9 {
    True -> Vec3(1.0, 0.0, 0.0)
    False -> Vec3(0.0, 1.0, 0.0)
  }
  let u = normalize(cross(d, helper))
  #(u, cross(d, u))
}

fn rotate_z(p: Vec3, degrees: Float) -> Vec3 {
  let a = degrees *. pi /. 180.0
  Vec3(p.x *. cos(a) -. p.y *. sin(a), p.x *. sin(a) +. p.y *. cos(a), p.z)
}

// 0, 1, ..., n.
fn upto(n: Int) -> List(Int) {
  int.range(from: n, to: -1, with: [], run: fn(acc, i) { [i, ..acc] })
}

fn fraction(i: Int, n: Int) -> Float {
  int.to_float(i) /. int.to_float(n)
}

fn add(a: Vec3, b: Vec3) -> Vec3 {
  Vec3(a.x +. b.x, a.y +. b.y, a.z +. b.z)
}

fn sub(a: Vec3, b: Vec3) -> Vec3 {
  Vec3(a.x -. b.x, a.y -. b.y, a.z -. b.z)
}

fn scale(a: Vec3, k: Float) -> Vec3 {
  Vec3(a.x *. k, a.y *. k, a.z *. k)
}

fn dot(a: Vec3, b: Vec3) -> Float {
  a.x *. b.x +. a.y *. b.y +. a.z *. b.z
}

fn cross(a: Vec3, b: Vec3) -> Vec3 {
  Vec3(
    a.y *. b.z -. a.z *. b.y,
    a.z *. b.x -. a.x *. b.z,
    a.x *. b.y -. a.y *. b.x,
  )
}

fn normalize(a: Vec3) -> Vec3 {
  let l = case float.square_root(dot(a, a)) {
    Ok(l) -> l
    Error(_) -> 0.0
  }
  case l == 0.0 {
    True -> a
    False -> scale(a, 1.0 /. l)
  }
}
