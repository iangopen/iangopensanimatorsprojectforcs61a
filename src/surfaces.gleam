//// The 3D math behind the wireframe surface built-ins (see extension.txt).
////
//// Every surface is built the same way:
////
//// 1. Its shape produces a list of 3D edges in its own model space, with y up.
////    Most shapes are a parametric Grid that maps grid steps (i, j) to 3D points
////    (grid_edges joins neighbouring points); the hyperboloid and pentomino list
////    their edges directly.
//// 2. place centres those edges on the origin and scales them so that the
////    farthest point is size away, so size means the same thing for every surface:
////    its outer radius on the canvas.
//// 3. Each point is rotated by the code's spin and tilt (rotate), then by the
////    user's drag camera (orbit), then perspective-projected (project), rounded
////    to the canvas's integer coordinates, and offset by the surface's center.
////
//// The draw language only has integers, so all of this runs in Gleam with floats;
//// builtins.gleam turns the resulting segments into ordinary Path values.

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
/// the line along u at a fixed j, and a cross-section is the line along v at a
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
const camera_distance = 4.0

@external(javascript, "./surfaces_ffi.mjs", "sin")
fn sin(x: Float) -> Float

@external(javascript, "./surfaces_ffi.mjs", "cos")
fn cos(x: Float) -> Float

/// The canvas segments of the model edges, centred on (cx, cy), scaled so the
/// farthest point is size from the center, rotated by spin and tilt degrees (see
/// rotate), and then turned by the drag camera (see orbit). A size of zero or
/// less draws nothing. A segment whose two ends round to the same
/// canvas point is dropped, because it would draw nothing.
pub fn place(
  edges: List(Edge),
  cx: Int,
  cy: Int,
  size: Int,
  spin: Int,
  tilt: Int,
) -> List(Segment) {
  let points = list.flat_map(edges, fn(edge) { [edge.0, edge.1] })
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
      case radius == 0.0 {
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
          list.filter_map(edges, fn(edge) {
            let a = at(edge.0)
            let b = at(edge.1)
            case a == b {
              True -> Error(Nil)
              False -> Ok(#(a, b))
            }
          })
        }
      }
    }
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

/// The edges of a grid in draw order: first every ring, then every cross-section.
/// The rings joined by a twisted seam are drawn one after the other. For a Möbius
/// strip this draws its single edge as one unbroken loop.
pub fn grid_edges(grid: Grid) -> List(Edge) {
  list.append(ring_edges(grid), list.flatten(cross_sections(grid)))
}

/// Like grid_edges, but every other cross-section is drawn backward: cross-section
/// 0 runs from its last step to its first, cross-section 1 from first to last,
/// and so on. This is for a grid whose cross-sections all start at one point and
/// end at another, like a sphere's meridians running pole to pole. Drawn this way
/// the meridians form one unbroken zigzag, with no leap back to the first pole
/// before each one. The first one starts at the pole beside where the last ring
/// ends.
pub fn zigzag_edges(grid: Grid) -> List(Edge) {
  let zigzag =
    list.index_map(cross_sections(grid), fn(section, i) {
      case i % 2 {
        0 -> list.reverse(list.map(section, fn(edge) { #(edge.1, edge.0) }))
        _ -> section
      }
    })
  list.append(ring_edges(grid), list.flatten(zigzag))
}

// Every ring's edges, in ring_order.
fn ring_edges(grid: Grid) -> List(Edge) {
  let Grid(nu, nv, u_seam, _, point) = grid
  list.flat_map(ring_order(nv, u_seam), fn(j) {
    list.filter_map(steps(nu), fn(i) {
      case i < nu - 1, u_seam {
        True, _ -> Ok(#(point(i, j), point(i + 1, j)))
        False, Open -> Error(Nil)
        False, Closed -> Ok(#(point(i, j), point(0, j)))
        False, Twisted(across) -> Ok(#(point(i, j), point(0, across(j))))
      }
    })
  })
}

// Each cross-section's edges, from step 0 of v to its last step.
fn cross_sections(grid: Grid) -> List(List(Edge)) {
  let Grid(nu, nv, _, v_closed, point) = grid
  list.map(steps(nu), fn(i) {
    list.filter_map(steps(nv), fn(j) {
      case j < nv - 1, v_closed {
        True, _ -> Ok(#(point(i, j), point(i, j + 1)))
        False, True -> Ok(#(point(i, j), point(i, 0)))
        False, False -> Error(Nil)
      }
    })
  })
}

// The order rings are drawn in: 0, 1, 2, ..., except that a twisted seam's
// partner ring is drawn straight after its ring.
fn ring_order(nv: Int, u_seam: Seam) -> List(Int) {
  case u_seam {
    Twisted(across) ->
      list.fold(steps(nv), [], fn(order, j) {
        case list.contains(order, j) {
          True -> order
          False ->
            case across(j) == j || list.contains(order, across(j)) {
              True -> [j, ..order]
              False -> [across(j), j, ..order]
            }
        }
      })
      |> list.reverse
    _ -> steps(nv)
  }
}

// ── The surfaces ──────────────────────────────────────────────────────────────
//
// Each takes (cx, cy, size, spin, tilt) and returns its placed segments. The line
// counts are kept to a few hundred, so a scene with every surface stays far below
// the evaluator's step and path limits.

/// A torus lying flat like a ring on a table. Its tube is 0.4 of its large
/// radius. 12 rings of 16 lines, then 16 cross-sections of 12 lines: 384 lines.
pub fn torus_segments(
  cx: Int,
  cy: Int,
  size: Int,
  spin: Int,
  tilt: Int,
) -> List(Segment) {
  let nu = 16
  let nv = 12
  let tube = 0.4
  Grid(nu, nv, Closed, True, fn(i, j) {
    let u = tau *. fraction(i, nu)
    let v = tau *. fraction(j, nv)
    let r = 1.0 +. tube *. cos(v)
    Vec3(r *. cos(u), tube *. sin(v), r *. sin(u))
  })
  |> grid_edges
  |> place(cx, cy, size, spin, tilt)
}

/// A Möbius strip lying flat: a band whose width (0.9 of its center circle's
/// radius) makes a half twist on the way round. The band's two sides (rows 0 and
/// 4) are one edge, drawn first as a single loop. 5 rows of 40 lines, then 40
/// cross-sections of 4 lines: 360 lines.
pub fn mobius_segments(
  cx: Int,
  cy: Int,
  size: Int,
  spin: Int,
  tilt: Int,
) -> List(Segment) {
  let nu = 40
  let nv = 5
  let half_width = 0.45
  Grid(nu, nv, Twisted(fn(j) { nv - 1 - j }), False, fn(i, j) {
    let u = tau *. fraction(i, nu)
    let s = half_width *. { 2.0 *. fraction(j, nv - 1) -. 1.0 }
    let r = 1.0 +. s *. cos(u /. 2.0)
    Vec3(r *. cos(u), s *. sin(u /. 2.0), r *. sin(u))
  })
  |> grid_edges
  |> place(cx, cy, size, spin, tilt)
}

/// A hyperboloid of one sheet standing upright: x² + z² - (y / 1.3)² = 1 for
/// |y| <= 1.3. It is a ruled surface. Through every point run two straight lines
/// that lie wholly on it, so it is drawn as 7 circular rings (24 lines each),
/// then 24 straight rulings of one family, then 24 of the other: 216 lines.
pub fn hyperboloid_segments(
  cx: Int,
  cy: Int,
  size: Int,
  spin: Int,
  tilt: Int,
) -> List(Segment) {
  let n = 24
  let rows = 7
  let height = 1.3
  let ring_point = fn(i, k) {
    let t = 2.0 *. fraction(k, rows - 1) -. 1.0
    let u = tau *. fraction(i, n)
    let r = sqrt(1.0 +. t *. t)
    Vec3(r *. cos(u), height *. t, r *. sin(u))
  }
  let rings =
    list.flat_map(steps(rows), fn(k) {
      list.map(steps(n), fn(i) {
        #(ring_point(i, k), ring_point({ i + 1 } % n, k))
      })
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
    #(at(-1.0), at(1.0))
  }
  list.flatten([
    rings,
    list.map(steps(n), ruling(1.0, _)),
    list.map(steps(n), ruling(-1.0, _)),
  ])
  |> place(cx, cy, size, spin, tilt)
}

/// A Klein bottle in its classic bottle shape, lying on its side. This is the
/// standard bottle-shaped immersion in 3D (the one usually pictured). Its neck
/// passes through its side, because a true Klein bottle cannot sit in 3D without
/// crossing itself. u in [0, π) runs along the bottle and v around its tube. At
/// u = π the tube meets u = 0 reversed (v ↦ π - v), which is the twisted seam.
/// 10 rings of 24 lines, then 24 cross-sections of 10 lines: 480 lines.
pub fn klein_segments(
  cx: Int,
  cy: Int,
  size: Int,
  spin: Int,
  tilt: Int,
) -> List(Segment) {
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
  |> grid_edges
  |> place(cx, cy, size, spin, tilt)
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
/// then 16 meridians of 12 lines: 368 lines. The meridians all run between the
/// same two poles, so they are drawn alternately up and down (zigzag_edges). If
/// they all ran top to bottom, the pen would leap the body's full height back to
/// the top before each one, and the draw-in would stutter.
pub fn gomboc_segments(
  cx: Int,
  cy: Int,
  size: Int,
  spin: Int,
  tilt: Int,
) -> List(Segment) {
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
  |> zigzag_edges
  |> place(cx, cy, size, spin, tilt)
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
