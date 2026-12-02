//// The 3D math behind the wireframe surface built-ins (see extension.txt).
////
//// Every surface is built the same way:
////
//// 1. Its shape produces a list of 3D strips in its own model space, with y up.
////    A strip is a run of points drawn as one continuous stroke: a ring, a
////    cross-section, a ruling, or the Möbius strip's edge loop. Most shapes are a
////    parametric Grid that maps grid steps (i, j) to 3D points (grid_strips turns
////    its rows and columns into strips); the hyperboloid lists its strips directly.
////    The pentomino lists its cube edges, each a separate line.
//// 2. place_strips centres those strips on the origin and scales them so that the
////    farthest point is size away, so size means the same thing for every surface:
////    its outer radius on the canvas.
//// 3. Each point is rotated by the code's spin and tilt (rotate), then by the
////    user's drag camera (orbit), then perspective-projected (project), rounded
////    to the canvas's integer coordinates, and offset by the surface's center.
////
//// The draw language only has integers, so all of this runs in Gleam with floats;
//// builtins.gleam turns each resulting Stroke into one Path(Polyline(...)), and each
//// pentomino segment into one Path(Line(...)).

import camera
import gleam/float
import gleam/int
import gleam/list

/// A point in 3D model space: x to the right, y up, z away from the viewer.
pub type Vec3 {
  Vec3(x: Float, y: Float, z: Float)
}

/// A projected 2D canvas point, in the canvas's integer units (y down).
pub type Point2 =
  #(Int, Int)

/// A wireframe line from one projected point to another.
pub type Segment =
  #(Point2, Point2)

/// A wireframe line in a surface's own 3D model space, before it is placed.
pub type Edge =
  #(Vec3, Vec3)

/// A run of model points joined in order, drawn as one continuous stroke.
pub type Strip =
  List(Vec3)

/// A placed strip: its projected canvas points, and its length in model space
/// once scaled to size. The length ignores spin, tilt, and the camera, so a
/// stroke's share of the draw-in time doesn't change as the surface turns.
pub type Stroke {
  Stroke(points: List(Point2), length: Float)
}

/// How a grid's u direction closes up after its last step.
pub type Seam {
  /// The last step is not joined back to the first.
  Open
  /// Step nu - 1 joins step 0 along the same row j.
  Closed
  /// Step nu - 1 of row j joins step 0 of row across(j). This is the half-twist
  /// of a Möbius strip or the reversed tube of a Klein bottle. across must undo
  /// itself: across(across(j)) == j.
  Twisted(across: fn(Int) -> Int)
}

/// A parametric surface sampled on an nu by nv grid. point(i, j) is the model
/// point at step i of the u parameter and step j of the v parameter. A ring is
/// the strip along u at a fixed j, and a cross-section is the strip along v at a
/// fixed i.
pub type Grid {
  Grid(
    nu: Int,
    nv: Int,
    u_seam: Seam,
    v_closed: Bool,
    point: fn(Int, Int) -> Vec3,
  )
}

const pi = 3.141592653589793

const tau = 6.283185307179586

// ── Viewing ───────────────────────────────────────────────────────────────────

// How far the camera sits from the surface's center, as a multiple of size (the
// surface's outer radius). Larger is flatter.
pub const camera_distance = 4.0

@external(javascript, "./surfaces_ffi.mjs", "sin")
fn sin(x: Float) -> Float

@external(javascript, "./surfaces_ffi.mjs", "cos")
fn cos(x: Float) -> Float

/// The canvas strokes of the model strips, centred on (cx, cy), scaled so the
/// farthest point is size from the center, rotated by spin and tilt degrees (see
/// rotate), and then turned by the drag camera (see orbit). A size of zero or
/// less draws nothing. A point that rounds to the same canvas point as the one
/// before it is dropped, and a stroke left with fewer than two points is dropped,
/// because it would draw nothing.
pub fn place_strips(
  strips: List(Strip),
  cx: Int,
  cy: Int,
  size: Int,
  spin: Int,
  tilt: Int,
) -> List(Stroke) {
  let points = list.flatten(strips)
  case size <= 0, points {
    True, _ | _, [] -> []
    False, [first, ..] -> {
      let low =
        list.fold(points, first, fn(m, p) { componentwise(m, p, float.min) })
      let high =
        list.fold(points, first, fn(m, p) { componentwise(m, p, float.max) })
      let middle = scale(add(low, high), 0.5)
      let radius =
        list.fold(points, 0.0, fn(r, p) { float.max(r, length(sub(p, middle))) })
      place_strips_about(strips, middle, radius, cx, cy, size, spin, tilt)
    }
  }
}

/// Like place_strips, but around a fixed model-space middle and radius rather
/// than the strips' own bounding box: middle lands on (cx, cy), and a point
/// radius from middle lands size away. A figure whose points move from call to
/// call (the tesseract turning in 4D) uses this so it doesn't rescale itself,
/// and one that must line up with the camera exactly (the Penrose triangle) uses
/// it to know where the camera sits in model space: on the -z axis through
/// middle, camera_distance * radius from it.
pub fn place_strips_about(
  strips: List(Strip),
  middle: Vec3,
  radius: Float,
  cx: Int,
  cy: Int,
  size: Int,
  spin: Int,
  tilt: Int,
) -> List(Stroke) {
  case size <= 0 || radius <=. 0.0 {
    True -> []
    False -> {
      let extent = int.to_float(size)
      let k = extent /. radius
      let #(yaw, pitch) = camera.angles()
      let at = fn(p) {
        scale(sub(p, middle), k)
        |> rotate(int.to_float(spin), int.to_float(tilt))
        |> orbit(yaw, pitch)
        |> project(extent, cx, cy)
      }
      list.filter_map(strips, fn(strip) {
        case distinct_runs(list.map(strip, at)) {
          [_, _, ..] as placed -> Ok(Stroke(placed, k *. strip_length(strip)))
          _ -> Error(Nil)
        }
      })
    }
  }
}

/// The canvas segments of the model edges, placed as place_strips places them.
/// A segment whose two ends round to the same canvas point is dropped.
pub fn place(
  edges: List(Edge),
  cx: Int,
  cy: Int,
  size: Int,
  spin: Int,
  tilt: Int,
) -> List(Segment) {
  list.map(edges, fn(edge) { [edge.0, edge.1] })
  |> place_strips(cx, cy, size, spin, tilt)
  |> list.filter_map(fn(stroke) {
    case stroke.points {
      [a, b] -> Ok(#(a, b))
      _ -> Error(Nil)
    }
  })
}

// The points with each run of equal neighbours kept once.
fn distinct_runs(points: List(Point2)) -> List(Point2) {
  list.fold(points, [], fn(kept, p) {
    case kept {
      [last, ..] if last == p -> kept
      _ -> [p, ..kept]
    }
  })
  |> list.reverse
}

// The total length of a strip's joins, in model units.
fn strip_length(strip: Strip) -> Float {
  case strip {
    [first, ..rest] ->
      list.fold(rest, #(first, 0.0), fn(acc, p) {
        #(p, acc.1 +. length(sub(p, acc.0)))
      }).1
    [] -> 0.0
  }
}

/// Turn p by spin degrees about the vertical (y) axis, like a turntable. Then
/// tip it by tilt degrees about the horizontal (x) axis. A positive tilt tips the
/// top toward the viewer.
///
/// At tilt 0 a surface is seen from exactly the side, so a flat one such as the
/// torus or the Möbius strip shows edge-on as a thin band. Perspective keeps it
/// from becoming a single line. Tilt 90 looks straight down on it, and a negative
/// tilt looks up at it from below.
pub fn rotate(p: Vec3, spin: Float, tilt: Float) -> Vec3 {
  let a = radians(spin)
  let p =
    Vec3(p.x *. cos(a) +. p.z *. sin(a), p.y, p.z *. cos(a) -. p.x *. sin(a))
  let e = radians(tilt)
  Vec3(p.x, p.y *. cos(e) +. p.z *. sin(e), p.z *. cos(e) -. p.y *. sin(e))
}

/// Turn p by the drag camera, in screen space, after the code's own rotation.
/// Yaw turns it about the screen's vertical axis, so dragging right carries the
/// near side to the right. Pitch then turns it about the screen's horizontal axis,
/// so dragging down carries the near side down and tips the top toward the
/// viewer. At 0, 0 (the camera's resting state) p is returned unchanged.
pub fn orbit(p: Vec3, yaw: Float, pitch: Float) -> Vec3 {
  case yaw == 0.0 && pitch == 0.0 {
    True -> p
    False -> {
      let a = radians(yaw)
      let p =
        Vec3(
          p.x *. cos(a) -. p.z *. sin(a),
          p.y,
          p.z *. cos(a) +. p.x *. sin(a),
        )
      let e = radians(pitch)
      Vec3(p.x, p.y *. cos(e) +. p.z *. sin(e), p.z *. cos(e) -. p.y *. sin(e))
    }
  }
}

/// Perspective-project p onto the canvas around (cx, cy), flipping y so up is up.
/// The camera sits camera_distance extents in front of the origin. Every placed
/// point is within extent of the origin, so it is in front of the camera and the
/// divisor stays positive.
pub fn project(p: Vec3, extent: Float, cx: Int, cy: Int) -> Point2 {
  let d = camera_distance *. extent
  let s = d /. { d +. p.z }
  #(cx + float.round(p.x *. s), cy - float.round(p.y *. s))
}

// ── Grids ─────────────────────────────────────────────────────────────────────

/// The strips of a grid in draw order: first every ring, then every
/// cross-section, each as one strip. Rings joined by a twisted seam are one strip
/// that runs round both: for a Möbius strip that is its single edge, drawn as one
/// unbroken loop.
pub fn grid_strips(grid: Grid) -> List(Strip) {
  list.append(ring_strips(grid), cross_sections(grid))
}

/// Like grid_strips, but every other cross-section is drawn backward:
/// cross-section 0 runs from its last step to its first, cross-section 1 from
/// first to last, and so on. This is for a grid whose cross-sections all start at
/// one point and end at another, like a sphere's meridians running pole to pole.
/// Drawn this way each meridian starts where the last one ended, with no leap
/// back to the first pole before each one. The first one starts at the pole
/// beside where the last ring ends.
pub fn zigzag_strips(grid: Grid) -> List(Strip) {
  let zigzag =
    list.index_map(cross_sections(grid), fn(section, i) {
      case i % 2 {
        0 -> list.reverse(section)
        _ -> section
      }
    })
  list.append(ring_strips(grid), zigzag)
}

// Every ring as a strip, in the order ring_groups gives. A closed ring returns to
// its first point. A twisted group runs along each of its rings in turn, crossing
// the seam from one to the next, and back across it to where it began.
fn ring_strips(grid: Grid) -> List(Strip) {
  let Grid(nu, nv, u_seam, _, point) = grid
  let row = fn(j) { list.map(steps(nu), point(_, j)) }
  list.map(ring_groups(nv, u_seam), fn(group) {
    let rows = list.flat_map(group, row)
    case u_seam, group {
      Open, _ | _, [] -> rows
      _, [first, ..] -> list.append(rows, [point(0, first)])
    }
  })
}

// Each cross-section as a strip, from step 0 of v to its last step, and back to
// step 0 if v is closed.
fn cross_sections(grid: Grid) -> List(Strip) {
  let Grid(nu, nv, _, v_closed, point) = grid
  list.map(steps(nu), fn(i) {
    let section = list.map(steps(nv), point(i, _))
    case v_closed {
      True -> list.append(section, [point(i, 0)])
      False -> section
    }
  })
}

// The rings in draw order, grouped into the ones drawn as one strip: [0], [1],
// [2], ..., except that a twisted seam's partner ring joins its ring's group,
// [j, across(j)], and is not drawn again.
fn ring_groups(nv: Int, u_seam: Seam) -> List(List(Int)) {
  case u_seam {
    Twisted(across) ->
      list.fold(steps(nv), [], fn(groups, j) {
        case list.any(groups, list.contains(_, j)) {
          True -> groups
          False ->
            case across(j) == j {
              True -> [[j], ..groups]
              False -> [[j, across(j)], ..groups]
            }
        }
      })
      |> list.reverse
    _ -> list.map(steps(nv), fn(j) { [j] })
  }
}

// ── The surfaces ──────────────────────────────────────────────────────────────
//
// Each takes (cx, cy, size, spin, tilt) and returns its placed strokes (the
// pentomino, its segments). The line counts are kept to a few hundred, so a scene
// with every surface stays far below the evaluator's step and path limits.

/// A torus lying flat like a ring on a table. Its tube is 0.4 of its large
/// radius. 12 rings of 16 lines, then 16 cross-sections of 12 lines: 384 lines
/// in 28 strokes.
pub fn torus_strokes(
  cx: Int,
  cy: Int,
  size: Int,
  spin: Int,
  tilt: Int,
) -> List(Stroke) {
  let nu = 16
  let nv = 12
  let tube = 0.4
  Grid(nu, nv, Closed, True, fn(i, j) {
    let u = tau *. fraction(i, nu)
    let v = tau *. fraction(j, nv)
    let r = 1.0 +. tube *. cos(v)
    Vec3(r *. cos(u), tube *. sin(v), r *. sin(u))
  })
  |> grid_strips
  |> place_strips(cx, cy, size, spin, tilt)
}

/// A Möbius strip lying flat: a band whose width (0.9 of its center circle's
/// radius) makes a half twist on the way round. The band's two sides (rows 0 and
/// 4) are one edge, drawn first as a single loop of 80 lines. Rows 1 and 3 make a
/// second loop, and row 2 (the center circle) a third. Then 40 cross-sections of 4
/// lines: 360 lines in 43 strokes.
pub fn mobius_strokes(
  cx: Int,
  cy: Int,
  size: Int,
  spin: Int,
  tilt: Int,
) -> List(Stroke) {
  let nu = 40
  let nv = 5
  let half_width = 0.45
  Grid(nu, nv, Twisted(fn(j) { nv - 1 - j }), False, fn(i, j) {
    let u = tau *. fraction(i, nu)
    let s = half_width *. { 2.0 *. fraction(j, nv - 1) -. 1.0 }
    let r = 1.0 +. s *. cos(u /. 2.0)
    Vec3(r *. cos(u), s *. sin(u /. 2.0), r *. sin(u))
  })
  |> grid_strips
  |> place_strips(cx, cy, size, spin, tilt)
}

/// A hyperboloid of one sheet standing upright: x² + z² - (y / 1.3)² = 1 for
/// |y| <= 1.3. It is a ruled surface. Through every point run two straight lines
/// that lie wholly on it, so it is drawn as 7 circular rings (24 lines each),
/// then 24 straight rulings of one family, then 24 of the other: 216 lines in 55
/// strokes.
pub fn hyperboloid_strokes(
  cx: Int,
  cy: Int,
  size: Int,
  spin: Int,
  tilt: Int,
) -> List(Stroke) {
  let n = 24
  let rows = 7
  let height = 1.3
  let ring_point = fn(i, k) {
    let t = 2.0 *. fraction(k, rows - 1) -. 1.0
    let u = tau *. fraction(i, n)
    let r = sqrt(1.0 +. t *. t)
    Vec3(r *. cos(u), height *. t, r *. sin(u))
  }
  // Each ring returns to its first point.
  let rings =
    list.map(steps(rows), fn(k) {
      list.map(steps(n + 1), fn(i) { ring_point(i % n, k) })
    })
  // The ruling through the waist point at angle u, in direction ±(-sin u, 1, cos u),
  // runs from t = -1 to t = 1: (cos u - t·sign·sin u, height·t, sin u + t·sign·cos u).
  let ruling = fn(sign, i) {
    let u = tau *. fraction(i, n)
    let at = fn(t) {
      Vec3(
        cos(u) -. t *. sign *. sin(u),
        height *. t,
        sin(u) +. t *. sign *. cos(u),
      )
    }
    [at(-1.0), at(1.0)]
  }
  list.flatten([
    rings,
    list.map(steps(n), ruling(1.0, _)),
    list.map(steps(n), ruling(-1.0, _)),
  ])
  |> place_strips(cx, cy, size, spin, tilt)
}

/// A Klein bottle in its classic bottle shape, lying on its side. This is the
/// standard bottle-shaped immersion in 3D (the one usually pictured). Its neck
/// passes through its side, because a true Klein bottle cannot sit in 3D without
/// crossing itself. u in [0, π) runs along the bottle and v around its tube. At
/// u = π the tube meets u = 0 reversed (v ↦ π - v), which is the twisted seam.
/// 10 rings of 24 lines, then 24 cross-sections of 10 lines: 480 lines. The seam
/// pairs the rings, so each pair is one loop of 48 lines: 29 strokes in all.
pub fn klein_strokes(
  cx: Int,
  cy: Int,
  size: Int,
  spin: Int,
  tilt: Int,
) -> List(Stroke) {
  let nu = 24
  let nv = 10
  Grid(nu, nv, Twisted(fn(j) { { nv / 2 - j + nv } % nv }), True, fn(i, j) {
    let u = pi *. fraction(i, nu)
    let v = tau *. fraction(j, nv)
    // The bottle's outline lies in the formula's x-y plane, so lay that plane
    // flat on the turntable. The view then always looks down on the outline
    // rather than spinning it edge-on.
    let #(x, y, z) = klein_bottle(u, v)
    Vec3(x, z, y)
  })
  |> grid_strips
  |> place_strips(cx, cy, size, spin, tilt)
}

// The bottle-shaped Klein bottle, as an (x, y, z) triple whose outline lies in the
// x-y plane, with z across the tube.
fn klein_bottle(u: Float, v: Float) -> #(Float, Float, Float) {
  let c = cos(u)
  let s = sin(u)
  let cv = cos(v)
  let c2 = c *. c
  let c3 = c2 *. c
  let c4 = c2 *. c2
  let c5 = c4 *. c
  let c6 = c4 *. c2
  let c7 = c6 *. c
  let x =
    -2.0
    /. 15.0
    *. c
    *. {
      3.0
      *. cv
      -. 30.0
      *. s
      +. 90.0
      *. c4
      *. s
      -. 60.0
      *. c6
      *. s
      +. 5.0
      *. c
      *. cv
      *. s
    }
  let y =
    -1.0
    /. 15.0
    *. s
    *. {
      3.0
      *. cv
      -. 3.0
      *. c2
      *. cv
      -. 48.0
      *. c4
      *. cv
      +. 48.0
      *. c6
      *. cv
      -. 60.0
      *. s
      +. 5.0
      *. c
      *. cv
      *. s
      -. 5.0
      *. c3
      *. cv
      *. s
      -. 80.0
      *. c5
      *. cv
      *. s
      +. 80.0
      *. c7
      *. cv
      *. s
    }
  let z = 2.0 /. 15.0 *. { 3.0 +. 5.0 *. c *. s } *. sin(v)
  #(x, y, z)
}

/// A Gömböc-inspired body. A real Gömböc has one stable and one unstable
/// resting point, and it is only known numerically, so this is a visual stand-in.
/// It is a sphere whose upper half narrows into a ridge running along x and whose
/// lower half narrows into a ridge running along z, so the two ridges cross at
/// right angles like the Gömböc's. 11 rings of 16 lines (the poles' rings vanish),
/// then 16 meridians of 12 lines: 368 lines in 27 strokes. The meridians all run
/// between the same two poles, so they are drawn alternately up and down
/// (zigzag_strips), each starting where the last one ended. If
/// they all ran top to bottom, the pen would leap the body's full height back to
/// the top before each one, and the draw-in would stutter.
pub fn gomboc_strokes(
  cx: Int,
  cy: Int,
  size: Int,
  spin: Int,
  tilt: Int,
) -> List(Stroke) {
  let nu = 16
  let nv = 13
  let pinch = 0.8
  Grid(nu, nv, Closed, False, fn(i, j) {
    let phi = tau *. fraction(i, nu)
    let theta = pi *. fraction(j, nv - 1)
    let h = cos(theta)
    let r = sin(theta)
    let #(fx, fz) = case h >. 0.0 {
      True -> #(1.0, 1.0 -. pinch *. h)
      False -> #(1.0 +. pinch *. h, 1.0)
    }
    Vec3(r *. cos(phi) *. fx, 0.85 *. h, r *. sin(phi) *. fz)
  })
  |> zigzag_strips
  |> place_strips(cx, cy, size, spin, tilt)
}

/// The F pentomino as a solid of five unit cubes lying flat. These are the cube
/// edges with shared ones drawn once: first the bottom face's, then the top's,
/// then the vertical edges.
pub fn pentomino_segments(
  cx: Int,
  cy: Int,
  size: Int,
  spin: Int,
  tilt: Int,
) -> List(Segment) {
  // The F's cells as (x, z) squares:  . X X
  //                                   X X .
  //                                   . X .
  let cells = [#(1, 0), #(2, 0), #(0, 1), #(1, 1), #(1, 2)]
  let edges =
    list.flat_map(cells, fn(cell) {
      let #(x, z) = cell
      let corner = fn(dx, dy, dz) { #(x + dx, dy, z + dz) }
      [
        // Bottom square, top square, then the four uprights.
        #(corner(0, 0, 0), corner(1, 0, 0)),
        #(corner(1, 0, 0), corner(1, 0, 1)),
        #(corner(0, 0, 1), corner(1, 0, 1)),
        #(corner(0, 0, 0), corner(0, 0, 1)),
        #(corner(0, 1, 0), corner(1, 1, 0)),
        #(corner(1, 1, 0), corner(1, 1, 1)),
        #(corner(0, 1, 1), corner(1, 1, 1)),
        #(corner(0, 1, 0), corner(0, 1, 1)),
        #(corner(0, 0, 0), corner(0, 1, 0)),
        #(corner(1, 0, 0), corner(1, 1, 0)),
        #(corner(0, 0, 1), corner(0, 1, 1)),
        #(corner(1, 0, 1), corner(1, 1, 1)),
      ]
    })
    |> list.unique
  let layer = fn(edge: #(#(Int, Int, Int), #(Int, Int, Int))) {
    edge.0.1 + edge.1.1
  }
  let to_vec = fn(p: #(Int, Int, Int)) {
    Vec3(int.to_float(p.0), int.to_float(p.1), int.to_float(p.2))
  }
  // Bottom edges have layer 0, top edges 2, and uprights 1.
  list.flatten([
    list.filter(edges, fn(e) { layer(e) == 0 }),
    list.filter(edges, fn(e) { layer(e) == 2 }),
    list.filter(edges, fn(e) { layer(e) == 1 }),
  ])
  |> list.map(fn(e) { #(to_vec(e.0), to_vec(e.1)) })
  |> place(cx, cy, size, spin, tilt)
}

// ── Helpers ───────────────────────────────────────────────────────────────────

fn radians(degrees: Float) -> Float {
  degrees *. pi /. 180.0
}

// i / n as a float.
fn fraction(i: Int, n: Int) -> Float {
  int.to_float(i) /. int.to_float(n)
}

fn sqrt(x: Float) -> Float {
  case float.square_root(x) {
    Ok(root) -> root
    Error(Nil) -> 0.0
  }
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

fn length(a: Vec3) -> Float {
  sqrt(a.x *. a.x +. a.y *. a.y +. a.z *. a.z)
}

fn componentwise(a: Vec3, b: Vec3, f: fn(Float, Float) -> Float) -> Vec3 {
  Vec3(f(a.x, b.x), f(a.y, b.y), f(a.z, b.z))
}

// The grid steps 0, 1, ..., n - 1.
fn steps(n: Int) -> List(Int) {
  int.range(from: n - 1, to: -1, with: [], run: fn(acc, i) { [i, ..acc] })
}
