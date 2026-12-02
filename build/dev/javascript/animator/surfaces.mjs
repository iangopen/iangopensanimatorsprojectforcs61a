//# sourceMappingURL=surfaces.mjs.map
import * as $float from "../gleam_stdlib/gleam/float.mjs";
import * as $int from "../gleam_stdlib/gleam/int.mjs";
import * as $list from "../gleam_stdlib/gleam/list.mjs";
import * as $camera from "./camera.mjs";
import {
  Ok,
  Error,
  toList,
  Empty as $Empty,
  List$Empty$const as $List$Empty$const,
  prepend as listPrepend,
  CustomType as $CustomType,
  remainderInt,
  divideFloat,
  isEqual,
} from "./gleam.mjs";
import { sin, cos } from "./surfaces_ffi.mjs";

export class Vec3 extends $CustomType {
  constructor(x, y, z) {
    super();
    this.x = x;
    this.y = y;
    this.z = z;
  }
}
export const Vec3$Vec3 = (x, y, z) => new Vec3(x, y, z);
export const Vec3$isVec3 = (value) => value instanceof Vec3;
export const Vec3$Vec3$x = (value) => value.x;
export const Vec3$Vec3$0 = (value) => value.x;
export const Vec3$Vec3$y = (value) => value.y;
export const Vec3$Vec3$1 = (value) => value.y;
export const Vec3$Vec3$z = (value) => value.z;
export const Vec3$Vec3$2 = (value) => value.z;

export class Stroke extends $CustomType {
  constructor(points, length) {
    super();
    this.points = points;
    this.length = length;
  }
}
export const Stroke$Stroke = (points, length) => new Stroke(points, length);
export const Stroke$isStroke = (value) => value instanceof Stroke;
export const Stroke$Stroke$points = (value) => value.points;
export const Stroke$Stroke$0 = (value) => value.points;
export const Stroke$Stroke$length = (value) => value.length;
export const Stroke$Stroke$1 = (value) => value.length;

/**
 * The last step is not joined back to the first.
 */
export class Open extends $CustomType {}
export const Seam$Open$const = new Open();
export const Seam$Open = () => Seam$Open$const;
export const Seam$isOpen = (value) => value instanceof Open;

/**
 * Step nu - 1 joins step 0 along the same row j.
 */
export class Closed extends $CustomType {}
export const Seam$Closed$const = new Closed();
export const Seam$Closed = () => Seam$Closed$const;
export const Seam$isClosed = (value) => value instanceof Closed;

/**
 * Step nu - 1 of row j joins step 0 of row across(j). This is the half-twist
 * of a Möbius strip or the reversed tube of a Klein bottle. across must undo
 * itself: across(across(j)) == j.
 */
export class Twisted extends $CustomType {
  constructor(across) {
    super();
    this.across = across;
  }
}
export const Seam$Twisted = (across) => new Twisted(across);
export const Seam$isTwisted = (value) => value instanceof Twisted;
export const Seam$Twisted$across = (value) => value.across;
export const Seam$Twisted$0 = (value) => value.across;

export class Grid extends $CustomType {
  constructor(nu, nv, u_seam, v_closed, point) {
    super();
    this.nu = nu;
    this.nv = nv;
    this.u_seam = u_seam;
    this.v_closed = v_closed;
    this.point = point;
  }
}
export const Grid$Grid = (nu, nv, u_seam, v_closed, point) =>
  new Grid(nu, nv, u_seam, v_closed, point);
export const Grid$isGrid = (value) => value instanceof Grid;
export const Grid$Grid$nu = (value) => value.nu;
export const Grid$Grid$0 = (value) => value.nu;
export const Grid$Grid$nv = (value) => value.nv;
export const Grid$Grid$1 = (value) => value.nv;
export const Grid$Grid$u_seam = (value) => value.u_seam;
export const Grid$Grid$2 = (value) => value.u_seam;
export const Grid$Grid$v_closed = (value) => value.v_closed;
export const Grid$Grid$3 = (value) => value.v_closed;
export const Grid$Grid$point = (value) => value.point;
export const Grid$Grid$4 = (value) => value.point;

export const camera_distance = 4.0;

const pi = 3.141592653589793;

const tau = 6.283185307179586;

function sub(a, b) {
  return new Vec3(a.x - b.x, a.y - b.y, a.z - b.z);
}

function sqrt(x) {
  let $ = $float.square_root(x);
  if ($ instanceof Ok) {
    let root = $[0];
    return root;
  } else {
    return 0.0;
  }
}

function length(a) {
  return sqrt(((a.x * a.x) + (a.y * a.y)) + (a.z * a.z));
}

function strip_length(strip) {
  if (strip instanceof $Empty) {
    return 0.0;
  } else {
    let first = strip.head;
    let rest = strip.tail;
    return $list.fold(
      rest,
      [first, 0.0],
      (acc, p) => { return [p, acc[1] + length(sub(p, acc[0]))]; },
    )[1];
  }
}

function distinct_runs(points) {
  let _pipe = $list.fold(
    points,
    $List$Empty$const,
    (kept, p) => {
      if (kept instanceof $Empty) {
        return listPrepend(p, kept);
      } else {
        let last = kept.head;
        if (isEqual(last, p)) {
          return kept;
        } else {
          return listPrepend(p, kept);
        }
      }
    },
  );
  return $list.reverse(_pipe);
}

/**
 * Perspective-project p onto the canvas around (cx, cy), flipping y so up is up.
 * The camera sits camera_distance extents in front of the origin. Every placed
 * point is within extent of the origin, so it is in front of the camera and the
 * divisor stays positive.
 */
export function project(p, extent, cx, cy) {
  let d = camera_distance * extent;
  let s = divideFloat(d, (d + p.z));
  return [cx + $float.round(p.x * s), cy - $float.round(p.y * s)];
}

function radians(degrees) {
  return ((degrees * pi)) / 180.0;
}

/**
 * Turn p by the drag camera, in screen space, after the code's own rotation.
 * Yaw turns it about the screen's vertical axis, so dragging right carries the
 * near side to the right. Pitch then turns it about the screen's horizontal axis,
 * so dragging down carries the near side down and tips the top toward the
 * viewer. At 0, 0 (the camera's resting state) p is returned unchanged.
 */
export function orbit(p, yaw, pitch) {
  let $ = (yaw === 0.0) && (pitch === 0.0);
  if ($) {
    return p;
  } else {
    let a = radians(yaw);
    let p$1 = new Vec3(
      (p.x * cos(a)) - (p.z * sin(a)),
      p.y,
      (p.z * cos(a)) + (p.x * sin(a)),
    );
    let e = radians(pitch);
    return new Vec3(
      p$1.x,
      (p$1.y * cos(e)) + (p$1.z * sin(e)),
      (p$1.z * cos(e)) - (p$1.y * sin(e)),
    );
  }
}

/**
 * Turn p by spin degrees about the vertical (y) axis, like a turntable. Then
 * tip it by tilt degrees about the horizontal (x) axis. A positive tilt tips the
 * top toward the viewer.
 *
 * At tilt 0 a surface is seen from exactly the side, so a flat one such as the
 * torus or the Möbius strip shows edge-on as a thin band. Perspective keeps it
 * from becoming a single line. Tilt 90 looks straight down on it, and a negative
 * tilt looks up at it from below.
 */
export function rotate(p, spin, tilt) {
  let a = radians(spin);
  let p$1 = new Vec3(
    (p.x * cos(a)) + (p.z * sin(a)),
    p.y,
    (p.z * cos(a)) - (p.x * sin(a)),
  );
  let e = radians(tilt);
  return new Vec3(
    p$1.x,
    (p$1.y * cos(e)) + (p$1.z * sin(e)),
    (p$1.z * cos(e)) - (p$1.y * sin(e)),
  );
}

function scale(a, k) {
  return new Vec3(a.x * k, a.y * k, a.z * k);
}

/**
 * Like place_strips, but around a fixed model-space middle and radius rather
 * than the strips' own bounding box: middle lands on (cx, cy), and a point
 * radius from middle lands size away. A figure whose points move from call to
 * call (the tesseract turning in 4D) uses this so it doesn't rescale itself,
 * and one that must line up with the camera exactly (the Penrose triangle) uses
 * it to know where the camera sits in model space: on the -z axis through
 * middle, camera_distance * radius from it.
 */
export function place_strips_about(
  strips,
  middle,
  radius,
  cx,
  cy,
  size,
  spin,
  tilt
) {
  let $ = (size <= 0) || (radius <= 0.0);
  if ($) {
    return $List$Empty$const;
  } else {
    let extent = $int.to_float(size);
    let k = divideFloat(extent, radius);
    let $1 = $camera.angles();
    let yaw = $1[0];
    let pitch = $1[1];
    let at = (p) => {
      let _pipe = scale(sub(p, middle), k);
      let _pipe$1 = rotate(_pipe, $int.to_float(spin), $int.to_float(tilt));
      let _pipe$2 = orbit(_pipe$1, yaw, pitch);
      return project(_pipe$2, extent, cx, cy);
    };
    return $list.filter_map(
      strips,
      (strip) => {
        let $2 = distinct_runs($list.map(strip, at));
        if ($2 instanceof $Empty) {
          return new Error(undefined);
        } else if ($2.tail instanceof $Empty) {
          return new Error(undefined);
        } else {
          let placed = $2;
          return new Ok(new Stroke(placed, k * strip_length(strip)));
        }
      },
    );
  }
}

function add(a, b) {
  return new Vec3(a.x + b.x, a.y + b.y, a.z + b.z);
}

function componentwise(a, b, f) {
  return new Vec3(f(a.x, b.x), f(a.y, b.y), f(a.z, b.z));
}

/**
 * The canvas strokes of the model strips, centred on (cx, cy), scaled so the
 * farthest point is size from the center, rotated by spin and tilt degrees (see
 * rotate), and then turned by the drag camera (see orbit). A size of zero or
 * less draws nothing. A point that rounds to the same canvas point as the one
 * before it is dropped, and a stroke left with fewer than two points is dropped,
 * because it would draw nothing.
 */
export function place_strips(strips, cx, cy, size, spin, tilt) {
  let points = $list.flatten(strips);
  let $ = size <= 0;
  if ($) {
    return $List$Empty$const;
  } else if (points instanceof $Empty) {
    return $List$Empty$const;
  } else {
    let first = points.head;
    let low = $list.fold(
      points,
      first,
      (m, p) => { return componentwise(m, p, $float.min); },
    );
    let high = $list.fold(
      points,
      first,
      (m, p) => { return componentwise(m, p, $float.max); },
    );
    let middle = scale(add(low, high), 0.5);
    let radius = $list.fold(
      points,
      0.0,
      (r, p) => { return $float.max(r, length(sub(p, middle))); },
    );
    return place_strips_about(strips, middle, radius, cx, cy, size, spin, tilt);
  }
}

/**
 * The canvas segments of the model edges, placed as place_strips places them.
 * A segment whose two ends round to the same canvas point is dropped.
 */
export function place(edges, cx, cy, size, spin, tilt) {
  let _pipe = $list.map(
    edges,
    (edge) => {
      return listPrepend(edge[0], listPrepend(edge[1], $List$Empty$const));
    },
  );
  let _pipe$1 = place_strips(_pipe, cx, cy, size, spin, tilt);
  return $list.filter_map(
    _pipe$1,
    (stroke) => {
      let $ = stroke.points;
      if ($ instanceof $Empty) {
        return new Error(undefined);
      } else {
        let $1 = $.tail;
        if ($1 instanceof $Empty) {
          return new Error(undefined);
        } else if ($1.tail instanceof $Empty) {
          let a = $.head;
          let b = $1.head;
          return new Ok([a, b]);
        } else {
          return new Error(undefined);
        }
      }
    },
  );
}

function steps(n) {
  return $int.range(
    n - 1,
    -1,
    $List$Empty$const,
    (acc, i) => { return listPrepend(i, acc); },
  );
}

function cross_sections(grid) {
  let nu = grid.nu;
  let nv = grid.nv;
  let v_closed = grid.v_closed;
  let point = grid.point;
  return $list.map(
    steps(nu),
    (i) => {
      let section = $list.map(
        steps(nv),
        (_capture) => { return point(i, _capture); },
      );
      if (v_closed) {
        return $list.append(
          section,
          listPrepend(point(i, 0), $List$Empty$const),
        );
      } else {
        return section;
      }
    },
  );
}

function ring_groups(nv, u_seam) {
  if (u_seam instanceof Twisted) {
    let across = u_seam.across;
    let _pipe = $list.fold(
      steps(nv),
      $List$Empty$const,
      (groups, j) => {
        let $ = $list.any(
          groups,
          (_capture) => { return $list.contains(_capture, j); },
        );
        if ($) {
          return groups;
        } else {
          let $1 = across(j) === j;
          if ($1) {
            return listPrepend(listPrepend(j, $List$Empty$const), groups);
          } else {
            return listPrepend(
              listPrepend(j, listPrepend(across(j), $List$Empty$const)),
              groups,
            );
          }
        }
      },
    );
    return $list.reverse(_pipe);
  } else {
    return $list.map(
      steps(nv),
      (j) => { return listPrepend(j, $List$Empty$const); },
    );
  }
}

function ring_strips(grid) {
  let nu = grid.nu;
  let nv = grid.nv;
  let u_seam = grid.u_seam;
  let point = grid.point;
  let row = (j) => {
    return $list.map(steps(nu), (_capture) => { return point(_capture, j); });
  };
  return $list.map(
    ring_groups(nv, u_seam),
    (group) => {
      let rows = $list.flat_map(group, row);
      if (u_seam instanceof Open) {
        return rows;
      } else if (group instanceof $Empty) {
        return rows;
      } else {
        let first = group.head;
        return $list.append(
          rows,
          listPrepend(point(0, first), $List$Empty$const),
        );
      }
    },
  );
}

/**
 * The strips of a grid in draw order: first every ring, then every
 * cross-section, each as one strip. Rings joined by a twisted seam are one strip
 * that runs round both: for a Möbius strip that is its single edge, drawn as one
 * unbroken loop.
 */
export function grid_strips(grid) {
  return $list.append(ring_strips(grid), cross_sections(grid));
}

/**
 * Like grid_strips, but every other cross-section is drawn backward:
 * cross-section 0 runs from its last step to its first, cross-section 1 from
 * first to last, and so on. This is for a grid whose cross-sections all start at
 * one point and end at another, like a sphere's meridians running pole to pole.
 * Drawn this way each meridian starts where the last one ended, with no leap
 * back to the first pole before each one. The first one starts at the pole
 * beside where the last ring ends.
 */
export function zigzag_strips(grid) {
  let zigzag = $list.index_map(
    cross_sections(grid),
    (section, i) => {
      let $ = i % 2;
      if ($ === 0) {
        return $list.reverse(section);
      } else {
        return section;
      }
    },
  );
  return $list.append(ring_strips(grid), zigzag);
}

function fraction(i, n) {
  return divideFloat($int.to_float(i), $int.to_float(n));
}

/**
 * A torus lying flat like a ring on a table. Its tube is 0.4 of its large
 * radius. 12 rings of 16 lines, then 16 cross-sections of 12 lines: 384 lines
 * in 28 strokes.
 */
export function torus_strokes(cx, cy, size, spin, tilt) {
  let nu = 16;
  let nv = 12;
  let tube = 0.4;
  let _pipe = new Grid(
    nu,
    nv,
    Seam$Closed$const,
    true,
    (i, j) => {
      let u = tau * fraction(i, nu);
      let v = tau * fraction(j, nv);
      let r = 1.0 + (tube * cos(v));
      return new Vec3(r * cos(u), tube * sin(v), r * sin(u));
    },
  );
  let _pipe$1 = grid_strips(_pipe);
  return place_strips(_pipe$1, cx, cy, size, spin, tilt);
}

/**
 * A Möbius strip lying flat: a band whose width (0.9 of its center circle's
 * radius) makes a half twist on the way round. The band's two sides (rows 0 and
 * 4) are one edge, drawn first as a single loop of 80 lines. Rows 1 and 3 make a
 * second loop, and row 2 (the center circle) a third. Then 40 cross-sections of 4
 * lines: 360 lines in 43 strokes.
 */
export function mobius_strokes(cx, cy, size, spin, tilt) {
  let nu = 40;
  let nv = 5;
  let half_width = 0.45;
  let _pipe = new Grid(
    nu,
    nv,
    new Twisted((j) => { return (nv - 1) - j; }),
    false,
    (i, j) => {
      let u = tau * fraction(i, nu);
      let s = half_width * ((2.0 * fraction(j, nv - 1)) - 1.0);
      let r = 1.0 + (s * cos(u / 2.0));
      return new Vec3(r * cos(u), s * sin(u / 2.0), r * sin(u));
    },
  );
  let _pipe$1 = grid_strips(_pipe);
  return place_strips(_pipe$1, cx, cy, size, spin, tilt);
}

/**
 * A hyperboloid of one sheet standing upright: x² + z² - (y / 1.3)² = 1 for
 * |y| <= 1.3. It is a ruled surface. Through every point run two straight lines
 * that lie wholly on it, so it is drawn as 7 circular rings (24 lines each),
 * then 24 straight rulings of one family, then 24 of the other: 216 lines in 55
 * strokes.
 */
export function hyperboloid_strokes(cx, cy, size, spin, tilt) {
  let n = 24;
  let rows = 7;
  let height = 1.3;
  let ring_point = (i, k) => {
    let t = (2.0 * fraction(k, rows - 1)) - 1.0;
    let u = tau * fraction(i, n);
    let r = sqrt(1.0 + (t * t));
    return new Vec3(r * cos(u), height * t, r * sin(u));
  };
  let rings = $list.map(
    steps(rows),
    (k) => {
      return $list.map(
        steps(n + 1),
        (i) => { return ring_point(remainderInt(i, n), k); },
      );
    },
  );
  let ruling = (sign, i) => {
    let u = tau * fraction(i, n);
    let at = (t) => {
      return new Vec3(
        cos(u) - ((t * sign) * sin(u)),
        height * t,
        sin(u) + ((t * sign) * cos(u)),
      );
    };
    return listPrepend(at(-1.0), listPrepend(at(1.0), $List$Empty$const));
  };
  let _pipe = $list.flatten(
    listPrepend(
      rings,
      listPrepend(
        $list.map(steps(n), (_capture) => { return ruling(1.0, _capture); }),
        listPrepend(
          $list.map(steps(n), (_capture) => { return ruling(-1.0, _capture); }),
          $List$Empty$const,
        ),
      ),
    ),
  );
  return place_strips(_pipe, cx, cy, size, spin, tilt);
}

function klein_bottle(u, v) {
  let c = cos(u);
  let s = sin(u);
  let cv = cos(v);
  let c2 = c * c;
  let c3 = c2 * c;
  let c4 = c2 * c2;
  let c5 = c4 * c;
  let c6 = c4 * c2;
  let c7 = c6 * c;
  let x = ((-2.0 / 15.0) * c) * (((((3.0 * cv) - (30.0 * s)) + ((90.0 * c4) * s)) - ((60.0 * c6) * s)) + (((5.0 * c) * cv) * s));
  let y = ((-1.0 / 15.0) * s) * (((((((((3.0 * cv) - ((3.0 * c2) * cv)) - ((48.0 * c4) * cv)) + ((48.0 * c6) * cv)) - (60.0 * s)) + (((5.0 * c) * cv) * s)) - (((5.0 * c3) * cv) * s)) - (((80.0 * c5) * cv) * s)) + (((80.0 * c7) * cv) * s));
  let z = ((2.0 / 15.0) * (3.0 + ((5.0 * c) * s))) * sin(v);
  return [x, y, z];
}

/**
 * A Klein bottle in its classic bottle shape, lying on its side. This is the
 * standard bottle-shaped immersion in 3D (the one usually pictured). Its neck
 * passes through its side, because a true Klein bottle cannot sit in 3D without
 * crossing itself. u in [0, π) runs along the bottle and v around its tube. At
 * u = π the tube meets u = 0 reversed (v ↦ π - v), which is the twisted seam.
 * 10 rings of 24 lines, then 24 cross-sections of 10 lines: 480 lines. The seam
 * pairs the rings, so each pair is one loop of 48 lines: 29 strokes in all.
 */
export function klein_strokes(cx, cy, size, spin, tilt) {
  let nu = 24;
  let nv = 10;
  let _pipe = new Grid(
    nu,
    nv,
    new Twisted(
      (j) => {
        return remainderInt((((globalThis.Math.trunc(nv / 2)) - j) + nv), nv);
      },
    ),
    true,
    (i, j) => {
      let u = pi * fraction(i, nu);
      let v = tau * fraction(j, nv);
      let $ = klein_bottle(u, v);
      let x = $[0];
      let y = $[1];
      let z = $[2];
      return new Vec3(x, z, y);
    },
  );
  let _pipe$1 = grid_strips(_pipe);
  return place_strips(_pipe$1, cx, cy, size, spin, tilt);
}

/**
 * A Gömböc-inspired body. A real Gömböc has one stable and one unstable
 * resting point, and it is only known numerically, so this is a visual stand-in.
 * It is a sphere whose upper half narrows into a ridge running along x and whose
 * lower half narrows into a ridge running along z, so the two ridges cross at
 * right angles like the Gömböc's. 11 rings of 16 lines (the poles' rings vanish),
 * then 16 meridians of 12 lines: 368 lines in 27 strokes. The meridians all run
 * between the same two poles, so they are drawn alternately up and down
 * (zigzag_strips), each starting where the last one ended. If
 * they all ran top to bottom, the pen would leap the body's full height back to
 * the top before each one, and the draw-in would stutter.
 */
export function gomboc_strokes(cx, cy, size, spin, tilt) {
  let nu = 16;
  let nv = 13;
  let pinch = 0.8;
  let _pipe = new Grid(
    nu,
    nv,
    Seam$Closed$const,
    false,
    (i, j) => {
      let phi = tau * fraction(i, nu);
      let theta = pi * fraction(j, nv - 1);
      let h = cos(theta);
      let r = sin(theta);
      let _block;
      let $1 = h > 0.0;
      if ($1) {
        _block = [1.0, 1.0 - (pinch * h)];
      } else {
        _block = [1.0 + (pinch * h), 1.0];
      }
      let $ = _block;
      let fx = $[0];
      let fz = $[1];
      return new Vec3((r * cos(phi)) * fx, 0.85 * h, (r * sin(phi)) * fz);
    },
  );
  let _pipe$1 = zigzag_strips(_pipe);
  return place_strips(_pipe$1, cx, cy, size, spin, tilt);
}

/**
 * The F pentomino as a solid of five unit cubes lying flat. These are the cube
 * edges with shared ones drawn once: first the bottom face's, then the top's,
 * then the vertical edges.
 */
export function pentomino_segments(cx, cy, size, spin, tilt) {
  let cells = listPrepend(
    [1, 0],
    listPrepend(
      [2, 0],
      listPrepend(
        [0, 1],
        listPrepend([1, 1], listPrepend([1, 2], $List$Empty$const)),
      ),
    ),
  );
  let _block;
  let _pipe = $list.flat_map(
    cells,
    (cell) => {
      let x = cell[0];
      let z = cell[1];
      let corner = (dx, dy, dz) => { return [x + dx, dy, z + dz]; };
      return toList([
        [corner(0, 0, 0), corner(1, 0, 0)],
        [corner(1, 0, 0), corner(1, 0, 1)],
        [corner(0, 0, 1), corner(1, 0, 1)],
        [corner(0, 0, 0), corner(0, 0, 1)],
        [corner(0, 1, 0), corner(1, 1, 0)],
        [corner(1, 1, 0), corner(1, 1, 1)],
        [corner(0, 1, 1), corner(1, 1, 1)],
        [corner(0, 1, 0), corner(0, 1, 1)],
        [corner(0, 0, 0), corner(0, 1, 0)],
        [corner(1, 0, 0), corner(1, 1, 0)],
        [corner(0, 0, 1), corner(0, 1, 1)],
        [corner(1, 0, 1), corner(1, 1, 1)],
      ]);
    },
  );
  _block = $list.unique(_pipe);
  let edges = _block;
  let layer = (edge) => { return edge[0][1] + edge[1][1]; };
  let to_vec = (p) => {
    return new Vec3(
      $int.to_float(p[0]),
      $int.to_float(p[1]),
      $int.to_float(p[2]),
    );
  };
  let _pipe$1 = $list.flatten(
    listPrepend(
      $list.filter(edges, (e) => { return layer(e) === 0; }),
      listPrepend(
        $list.filter(edges, (e) => { return layer(e) === 2; }),
        listPrepend(
          $list.filter(edges, (e) => { return layer(e) === 1; }),
          $List$Empty$const,
        ),
      ),
    ),
  );
  let _pipe$2 = $list.map(
    _pipe$1,
    (e) => { return [to_vec(e[0]), to_vec(e[1])]; },
  );
  return place(_pipe$2, cx, cy, size, spin, tilt);
}
