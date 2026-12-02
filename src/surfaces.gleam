//// The 3D math behind the wireframe surface built-ins (see extension.txt).
////
//// A surface is a formula that maps a grid of (i, j) parameter steps to 3D points.
//// Each point is rotated, perspective-projected to 2D, rounded to the canvas's
//// integer coordinates, and offset by the surface's center. Neighbouring grid
//// points are joined into segments: first every ring (along i), then every
//// cross-section (along j), which is the order they draw in.
////
//// The draw language only has integers, so all of this runs in Gleam with floats;
//// builtins.gleam turns the segments into ordinary Path values.

import gleam/float
import gleam/int
import gleam/list

/// A point in 3D: x to the right, y down the canvas, z away from the viewer.
pub type Vec3 {
  Vec3(x: Float, y: Float, z: Float)
}

/// A projected 2D canvas point, in the canvas's integer units.
pub type Point2 =
  #(Int, Int)

/// A wireframe line from one projected point to another.
pub type Segment =
  #(Point2, Point2)

const pi = 3.141592653589793

// How many grid steps a torus has around its large circle (rings have this many
// segments) and around its tube (cross-sections have this many segments).
const torus_ring_steps = 16

const torus_tube_steps = 12

// The tube's radius as a fraction of the torus's size (its large radius).
const torus_tube_ratio = 0.4

// A fixed tilt about the y axis, in degrees, applied after the angle's rotation
// about the x axis, so that no angle shows the surface exactly edge-on.
const tilt_degrees = 25.0

// How far the camera sits from the surface's center, as a multiple of the
// surface's extent (its farthest point from the center). Larger is flatter.
const camera_distance = 4.0

@external(javascript, "./surfaces_ffi.mjs", "sin")
fn sin(x: Float) -> Float

@external(javascript, "./surfaces_ffi.mjs", "cos")
fn cos(x: Float) -> Float

/// The wireframe of a torus centred on (cx, cy) whose large radius is size,
/// rotated by angle degrees. In draw order: the 12 rings (16 segments each),
/// then the 16 cross-sections (12 segments each), 384 segments in all. A size of zero or less has no wireframe.
pub fn torus_segments(
  cx: Int,
  cy: Int,
  size: Int,
  angle: Int,
) -> List(Segment) {
  case size <= 0 {
    True -> []
    False -> {
      let big = int.to_float(size)
      let tube = big *. torus_tube_ratio
      let point = fn(i, j) {
        let u = 2.0 *. pi *. int.to_float(i) /. int.to_float(torus_ring_steps)
        let v = 2.0 *. pi *. int.to_float(j) /. int.to_float(torus_tube_steps)
        let r = big +. tube *. cos(v)
        Vec3(r *. cos(u), r *. sin(u), tube *. sin(v))
      }
      wireframe(
        point,
        torus_ring_steps,
        torus_tube_steps,
        big +. tube,
        cx,
        cy,
        angle,
      )
    }
  }
}

/// The segments joining a closed grid of nu by nv points, where point(i, j) is the
/// 3D point at grid step (i, j) and both directions wrap around. The points are
/// rotated by angle degrees and projected around (cx, cy); extent is the largest
/// distance of any point from the origin, which places the camera.
pub fn wireframe(
  point: fn(Int, Int) -> Vec3,
  nu: Int,
  nv: Int,
  extent: Float,
  cx: Int,
  cy: Int,
  angle: Int,
) -> List(Segment) {
  let at = fn(i, j) {
    point(i, j) |> rotate(int.to_float(angle)) |> project(extent, cx, cy)
  }
  let rings =
    list.flat_map(steps(nv), fn(j) {
      list.map(steps(nu), fn(i) { #(at(i, j), at({ i + 1 } % nu, j)) })
    })
  let cross_sections =
    list.flat_map(steps(nu), fn(i) {
      list.map(steps(nv), fn(j) { #(at(i, j), at(i, { j + 1 } % nv)) })
    })
  list.append(rings, cross_sections)
}

/// Rotate p by degrees about the x axis, then by the fixed tilt about the y axis.
pub fn rotate(p: Vec3, degrees: Float) -> Vec3 {
  let a = radians(degrees)
  let p =
    Vec3(p.x, p.y *. cos(a) -. p.z *. sin(a), p.y *. sin(a) +. p.z *. cos(a))
  let b = radians(tilt_degrees)
  Vec3(p.x *. cos(b) +. p.z *. sin(b), p.y, p.z *. cos(b) -. p.x *. sin(b))
}

/// Perspective-project p onto the canvas around (cx, cy). The camera sits
/// camera_distance extents in front of the origin, so every point of the surface
/// (|z| <= extent) is in front of it and the divisor stays positive.
pub fn project(p: Vec3, extent: Float, cx: Int, cy: Int) -> Point2 {
  let d = camera_distance *. extent
  let scale = d /. { d +. p.z }
  #(cx + float.round(p.x *. scale), cy + float.round(p.y *. scale))
}

fn radians(degrees: Float) -> Float {
  degrees *. pi /. 180.0
}

// The grid steps 0, 1, ..., n - 1.
fn steps(n: Int) -> List(Int) {
  int.range(from: n - 1, to: -1, with: [], run: fn(acc, i) { [i, ..acc] })
}
