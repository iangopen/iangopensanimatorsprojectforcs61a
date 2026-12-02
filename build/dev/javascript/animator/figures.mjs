//# sourceMappingURL=figures.mjs.map
import * as $float from "../gleam_stdlib/gleam/float.mjs";
import * as $int from "../gleam_stdlib/gleam/int.mjs";
import * as $list from "../gleam_stdlib/gleam/list.mjs";
import {
  Ok,
  toList,
  Empty as $Empty,
  List$Empty$const as $List$Empty$const,
  prepend as listPrepend,
  remainderInt,
  divideFloat,
} from "./gleam.mjs";
import * as $surfaces from "./surfaces.mjs";
import { Vec3 } from "./surfaces.mjs";
import { sin, cos } from "./surfaces_ffi.mjs";

const tau = 6.283185307179586;

const pi = 3.141592653589793;

function scale(a, k) {
  return new Vec3(a.x * k, a.y * k, a.z * k);
}

function add(a, b) {
  return new Vec3(a.x + b.x, a.y + b.y, a.z + b.z);
}

function fraction(i, n) {
  return divideFloat($int.to_float(i), $int.to_float(n));
}

function upto(n) {
  return $int.range(
    n,
    -1,
    $List$Empty$const,
    (acc, i) => { return listPrepend(i, acc); },
  );
}

/**
 * A closed loop of n segments around center, in the plane of the vectors a and
 * b: the point at angle t is center + a·cos t + b·sin t. With a and b
 * perpendicular this is an ellipse whose semi-axes are a and b.
 */
export function ring(center, a, b, n) {
  return $list.map(
    upto(n),
    (i) => {
      let t = tau * fraction(remainderInt(i, n), n);
      return add(center, add(scale(a, cos(t)), scale(b, sin(t))));
    },
  );
}

function sub(a, b) {
  return new Vec3(a.x - b.x, a.y - b.y, a.z - b.z);
}

/**
 * An ellipsoid at center whose semi-axes are the vectors ax, ay (its "up"), and
 * az. It is drawn as rings rings around ay, bottom to top, then meridians
 * loops, each running over both poles (so 2 × meridians meridian lines).
 */
export function ellipsoid(center, ax, ay, az, rings, meridians) {
  let latitudes = $list.map(
    upto(rings - 1),
    (k) => {
      let theta = pi * fraction(k + 1, rings + 1);
      return ring(
        sub(center, scale(ay, cos(theta))),
        scale(ax, sin(theta)),
        scale(az, sin(theta)),
        24,
      );
    },
  );
  let loops = $list.map(
    upto(meridians - 1),
    (i) => {
      let phi = pi * fraction(i, meridians);
      let side = add(scale(ax, cos(phi)), scale(az, sin(phi)));
      return ring(center, scale(ay, -1.0), side, 24);
    },
  );
  return $list.append(latitudes, loops);
}

/**
 * An ellipsoid with semi-axes along x, y and z.
 */
export function ovoid(center, rx, ry, rz, rings, meridians) {
  return ellipsoid(
    center,
    new Vec3(rx, 0.0, 0.0),
    new Vec3(0.0, ry, 0.0),
    new Vec3(0.0, 0.0, rz),
    rings,
    meridians,
  );
}

function cross(a, b) {
  return new Vec3(
    (a.y * b.z) - (a.z * b.y),
    (a.z * b.x) - (a.x * b.z),
    (a.x * b.y) - (a.y * b.x),
  );
}

function dot(a, b) {
  return ((a.x * b.x) + (a.y * b.y)) + (a.z * b.z);
}

function normalize(a) {
  let _block;
  let $ = $float.square_root(dot(a, a));
  if ($ instanceof Ok) {
    let l = $[0];
    _block = l;
  } else {
    _block = 0.0;
  }
  let l = _block;
  let $1 = l === 0.0;
  if ($1) {
    return a;
  } else {
    return scale(a, divideFloat(1.0, l));
  }
}

function across(d) {
  let d$1 = normalize(d);
  let _block;
  let $ = $float.absolute_value(d$1.y) > 0.9;
  if ($) {
    _block = new Vec3(1.0, 0.0, 0.0);
  } else {
    _block = new Vec3(0.0, 1.0, 0.0);
  }
  let helper = _block;
  let u = normalize(cross(d$1, helper));
  return [u, cross(d$1, u)];
}

/**
 * A tapered cylinder (a cone when one radius is 0) from a to b, with radius ra
 * at a and rb at b: its ring at a, then lines straight side lines from a to b,
 * then its ring at b. A ring of radius 0 is left out.
 */
export function limb(a, b, ra, rb, lines) {
  let $ = across(sub(b, a));
  let u = $[0];
  let w = $[1];
  let circle = (c, r) => { return ring(c, scale(u, r), scale(w, r), 12); };
  let sides = $list.map(
    upto(lines - 1),
    (i) => {
      let t = tau * fraction(i, lines);
      let d = add(scale(u, cos(t)), scale(w, sin(t)));
      return listPrepend(
        add(a, scale(d, ra)),
        listPrepend(add(b, scale(d, rb)), $List$Empty$const),
      );
    },
  );
  return $list.flatten(
    listPrepend(
      (() => {
        let $1 = ra > 0.0;
        if ($1) {
          return listPrepend(circle(a, ra), $List$Empty$const);
        } else {
          return $List$Empty$const;
        }
      })(),
      listPrepend(
        sides,
        listPrepend(
          (() => {
            let $1 = rb > 0.0;
            if ($1) {
              return listPrepend(circle(b, rb), $List$Empty$const);
            } else {
              return $List$Empty$const;
            }
          })(),
          $List$Empty$const,
        ),
      ),
    ),
  );
}

/**
 * A six-sided block from its four bottom corners and four top corners, each in
 * order around the face: the bottom loop, the four uprights, then the top loop.
 * Unequal faces make a tapered block, a wedge, or a frustum.
 */
export function block(bottom, top) {
  let close = (face) => {
    if (face instanceof $Empty) {
      return face;
    } else {
      let first = face.head;
      return $list.append(face, listPrepend(first, $List$Empty$const));
    }
  };
  return $list.flatten(
    listPrepend(
      listPrepend(close(bottom), $List$Empty$const),
      listPrepend(
        $list.map(
          $list.zip(bottom, top),
          (pair) => {
            return listPrepend(pair[0], listPrepend(pair[1], $List$Empty$const));
          },
        ),
        listPrepend(
          listPrepend(close(top), $List$Empty$const),
          $List$Empty$const,
        ),
      ),
    ),
  );
}

/**
 * A box at center whose half-extents are the vectors ex, ey (its "up"), and ez.
 */
export function cuboid(center, ex, ey, ez) {
  let corner = (sx, sy, sz) => {
    return add(center, add(scale(ex, sx), add(scale(ey, sy), scale(ez, sz))));
  };
  return block(
    listPrepend(
      corner(-1.0, -1.0, -1.0),
      listPrepend(
        corner(1.0, -1.0, -1.0),
        listPrepend(
          corner(1.0, -1.0, 1.0),
          listPrepend(corner(-1.0, -1.0, 1.0), $List$Empty$const),
        ),
      ),
    ),
    listPrepend(
      corner(-1.0, 1.0, -1.0),
      listPrepend(
        corner(1.0, 1.0, -1.0),
        listPrepend(
          corner(1.0, 1.0, 1.0),
          listPrepend(corner(-1.0, 1.0, 1.0), $List$Empty$const),
        ),
      ),
    ),
  );
}

/**
 * An axis-aligned box at center with half-extents hx, hy, hz.
 */
export function box(center, hx, hy, hz) {
  return cuboid(
    center,
    new Vec3(hx, 0.0, 0.0),
    new Vec3(0.0, hy, 0.0),
    new Vec3(0.0, 0.0, hz),
  );
}

/**
 * A swept path: the points of f(t) for n + 1 evenly spaced t from 0 to 1, as
 * one strip.
 */
export function path(n, f) {
  return $list.map(upto(n), (i) => { return f(fraction(i, n)); });
}

/**
 * The Tower of Babel: 7 stacked tiers, each a little narrower than the one
 * below, drawn base up (bottom ring, 8 uprights, top ring), then a ramp winding
 * 3.5 times round the outside from the ground to the top as one long stroke.
 * 71 strokes.
 */
export function babel_strokes(cx, cy, size, spin, tilt) {
  let tiers = 7;
  let height = 0.34;
  let radius = (k) => { return 1.0 - (0.11 * $int.to_float(k)); };
  let tier = (k) => {
    let y = height * $int.to_float(k);
    return limb(
      new Vec3(0.0, y, 0.0),
      new Vec3(0.0, y + height, 0.0),
      radius(k),
      radius(k) * 0.93,
      8,
    );
  };
  let total = height * $int.to_float(tiers);
  let ramp = path(
    160,
    (t) => {
      let y = total * t;
      let k = $int.min($float.truncate(divideFloat(y, height)), tiers - 1);
      let inside = height * $int.to_float(k);
      let r = (radius(k) * (1.0 - (divideFloat((0.07 * (y - inside)), height)))) + 0.06;
      let a = (tau * 3.5) * t;
      return new Vec3(r * cos(a), y, r * sin(a));
    },
  );
  let _pipe = $list.append(
    $list.flat_map(upto(tiers - 1), tier),
    listPrepend(ramp, $List$Empty$const),
  );
  return $surfaces.place_strips(_pipe, cx, cy, size, spin, tilt);
}

function square(y, h) {
  return listPrepend(
    new Vec3(0.0 - h, y, 0.0 - h),
    listPrepend(
      new Vec3(h, y, 0.0 - h),
      listPrepend(
        new Vec3(h, y, h),
        listPrepend(new Vec3(0.0 - h, y, h), $List$Empty$const),
      ),
    ),
  );
}

function rotate_z(p, degrees) {
  let a = ((degrees * pi)) / 180.0;
  return new Vec3(
    (p.x * cos(a)) - (p.y * sin(a)),
    (p.x * sin(a)) + (p.y * cos(a)),
    p.z,
  );
}

/**
 * The Statue of Liberty on her pedestal: a base slab and tapered pedestal, a
 * flared robe, torso, head, a crown band with 7 spikes, the raised right arm
 * holding the torch and its flame, then the left arm and the tablet it holds.
 * 73 strokes.
 */
export function liberty_strokes(cx, cy, size, spin, tilt) {
  let head = new Vec3(0.0, 3.36, 0.0);
  let crown = $list.map(
    upto(6),
    (i) => {
      let a = (((-72.0 + (24.0 * $int.to_float(i))) * pi)) / 180.0;
      let d = new Vec3(sin(a), cos(a), 0.15);
      let from = add(head, new Vec3(0.16 * sin(a), 0.1 + (0.08 * cos(a)), 0.0));
      return listPrepend(
        from,
        listPrepend(add(from, scale(d, 0.34)), $List$Empty$const),
      );
    },
  );
  let shoulder_r = new Vec3(-0.26, 3.02, 0.0);
  let hand_r = new Vec3(-0.4, 3.98, 0.04);
  let torch_top = new Vec3(-0.42, 4.2, 0.04);
  let cup_top = new Vec3(-0.43, 4.3, 0.04);
  let shoulder_l = new Vec3(0.26, 3.02, 0.0);
  let elbow_l = new Vec3(0.38, 2.62, -0.02);
  let hand_l = new Vec3(0.24, 2.78, -0.2);
  let up = rotate_z(new Vec3(0.0, 0.28, 0.0), 14.0);
  let wide = rotate_z(new Vec3(0.15, 0.0, 0.0), 14.0);
  let _pipe = $list.flatten(
    toList([
      box(new Vec3(0.0, 0.25, 0.0), 0.75, 0.25, 0.75),
      block(square(0.5, 0.55), square(1.4, 0.45)),
      limb(new Vec3(0.0, 1.4, 0.0), new Vec3(0.0, 2.62, 0.0), 0.42, 0.26, 8),
      ovoid(new Vec3(0.0, 2.86, 0.0), 0.3, 0.34, 0.22, 2, 3),
      ovoid(head, 0.15, 0.19, 0.16, 2, 3),
      listPrepend(
        ring(
          add(head, new Vec3(0.0, 0.1, 0.0)),
          new Vec3(0.17, 0.0, 0.0),
          new Vec3(0.0, 0.0, 0.17),
          16,
        ),
        $List$Empty$const,
      ),
      crown,
      limb(shoulder_r, hand_r, 0.08, 0.06, 3),
      limb(hand_r, torch_top, 0.04, 0.05, 2),
      limb(torch_top, cup_top, 0.07, 0.11, 4),
      ellipsoid(
        add(cup_top, new Vec3(0.0, 0.13, 0.0)),
        new Vec3(0.07, 0.0, 0.0),
        new Vec3(0.0, 0.13, 0.0),
        new Vec3(0.0, 0.0, 0.07),
        2,
        2,
      ),
      limb(shoulder_l, elbow_l, 0.07, 0.06, 2),
      limb(elbow_l, hand_l, 0.06, 0.05, 2),
      cuboid(new Vec3(0.34, 2.68, -0.2), wide, up, new Vec3(0.0, 0.0, 0.04)),
    ]),
  );
  return $surfaces.place_strips(_pipe, cx, cy, size, spin, tilt);
}

/**
 * A tesseract (4D hypercube): its 16 vertices (±1, ±1, ±1, ±1) turned by spin
 * degrees in the x-w plane, then seen in perspective from a 4D eye on the w axis,
 * which makes the cell nearer it the outer cube and the farther one the inner
 * cube. Turning in x-w swaps them, so as spin grows the inner cube swells
 * through the outer one and turns the hypercube inside out. Tilt and the drag
 * camera then turn the 3D shadow as usual. The w = -1 cell draws first (bottom
 * loop, uprights, top loop), then the w = +1 cell, then the 8 edges joining
 * them: 20 strokes holding all 32 edges.
 */
export function tesseract_strokes(cx, cy, size, spin, tilt) {
  let a = (($int.to_float(spin) * pi)) / 180.0;
  let eye = 3.0;
  let vertex = (x, y, z, w) => {
    let x2 = (x * cos(a)) - (w * sin(a));
    let w2 = (x * sin(a)) + (w * cos(a));
    return scale(new Vec3(x2, y, z), divideFloat(eye, (eye - w2)));
  };
  let cell = (w) => {
    return block(
      listPrepend(
        vertex(-1.0, -1.0, -1.0, w),
        listPrepend(
          vertex(1.0, -1.0, -1.0, w),
          listPrepend(
            vertex(1.0, -1.0, 1.0, w),
            listPrepend(vertex(-1.0, -1.0, 1.0, w), $List$Empty$const),
          ),
        ),
      ),
      listPrepend(
        vertex(-1.0, 1.0, -1.0, w),
        listPrepend(
          vertex(1.0, 1.0, -1.0, w),
          listPrepend(
            vertex(1.0, 1.0, 1.0, w),
            listPrepend(vertex(-1.0, 1.0, 1.0, w), $List$Empty$const),
          ),
        ),
      ),
    );
  };
  let joins = $list.flat_map(
    listPrepend(-1.0, listPrepend(1.0, $List$Empty$const)),
    (x) => {
      return $list.flat_map(
        listPrepend(-1.0, listPrepend(1.0, $List$Empty$const)),
        (y) => {
          return $list.map(
            listPrepend(-1.0, listPrepend(1.0, $List$Empty$const)),
            (z) => {
              return listPrepend(
                vertex(x, y, z, -1.0),
                listPrepend(vertex(x, y, z, 1.0), $List$Empty$const),
              );
            },
          );
        },
      );
    },
  );
  let _pipe = $list.flatten(
    listPrepend(
      cell(-1.0),
      listPrepend(cell(1.0), listPrepend(joins, $List$Empty$const)),
    ),
  );
  return $surfaces.place_strips_about(
    _pipe,
    new Vec3(0.0, 0.0, 0.0),
    2.7,
    cx,
    cy,
    size,
    0,
    tilt,
  );
}

/**
 * A DNA double helix, 2.5 turns standing upright: its two backbones, each one
 * stroke from bottom to top, offset round the axis by 150° (so the grooves
 * between them are unequal, as in real DNA), then 25 base-pair rungs from the
 * bottom up. 27 strokes.
 */
export function dna_strokes(cx, cy, size, spin, tilt) {
  let turns = 2.5;
  let height = 7.0;
  let at = (t, phase) => {
    let a = ((tau * turns) * t) + phase;
    return new Vec3(cos(a), height * (t - 0.5), sin(a));
  };
  let offset = ((150.0 * pi)) / 180.0;
  let rungs = 25;
  let _pipe = $list.flatten(
    listPrepend(
      listPrepend(
        path(90, (_capture) => { return at(_capture, 0.0); }),
        listPrepend(
          path(90, (_capture) => { return at(_capture, offset); }),
          $List$Empty$const,
        ),
      ),
      listPrepend(
        $list.map(
          upto(rungs - 1),
          (i) => {
            let t = divideFloat(($int.to_float(i) + 0.5), $int.to_float(rungs));
            return listPrepend(
              at(t, 0.0),
              listPrepend(at(t, offset), $List$Empty$const),
            );
          },
        ),
        $List$Empty$const,
      ),
    ),
  );
  return $surfaces.place_strips(_pipe, cx, cy, size, spin, tilt);
}

function count_true(loop$flags, loop$n) {
  while (true) {
    let flags = loop$flags;
    let n = loop$n;
    if (flags instanceof $Empty) {
      return n;
    } else if (flags.head) {
      let rest = flags.tail;
      loop$flags = rest;
      loop$n = n + 1;
    } else {
      return n;
    }
  }
}

function runs(loop$flags, loop$i, loop$acc) {
  while (true) {
    let flags = loop$flags;
    let i = loop$i;
    let acc = loop$acc;
    if (flags instanceof $Empty) {
      return $list.reverse(acc);
    } else if (flags.head) {
      let length = count_true(flags, 0);
      loop$flags = $list.drop(flags, length);
      loop$i = i + length;
      loop$acc = listPrepend([i, i + length], acc);
    } else {
      let rest = flags.tail;
      loop$flags = rest;
      loop$i = i + 1;
      loop$acc = acc;
    }
  }
}

function pick(which, low, high) {
  if (which === 0) {
    return low;
  } else {
    return high;
  }
}

function visible_edges(boxes) {
  let tiny = 0.001;
  let occupied = (p) => {
    return $list.any(
      boxes,
      (b) => {
        let lo = b[0];
        let hi = b[1];
        return (((((p.x > lo.x) && (p.x < hi.x)) && (p.y > lo.y)) && (p.y < hi.y)) && (p.z > lo.z)) && (p.z < hi.z);
      },
    );
  };
  let hidden = (p) => {
    return $list.any(
      boxes,
      (b) => {
        let lo = b[0];
        let hi = b[1];
        let enter = $float.max(p.x - hi.x, $float.max(p.y - hi.y, p.z - hi.z)) + tiny;
        let leave = $float.min(p.x - lo.x, $float.min(p.y - lo.y, p.z - lo.z)) - tiny;
        return leave > $float.max(enter, tiny);
      },
    );
  };
  let on_edge = (b, p, axis) => {
    let lo = b[0];
    let hi = b[1];
    let at = (v, l, h) => {
      return ($float.absolute_value(v - l) < tiny) || ($float.absolute_value(
        v - h,
      ) < tiny);
    };
    let within = (v, l, h) => { return (v > (l - tiny)) && (v < (h + tiny)); };
    if (axis === 0) {
      return (within(p.x, lo.x, hi.x) && at(p.y, lo.y, hi.y)) && at(
        p.z,
        lo.z,
        hi.z,
      );
    } else if (axis === 1) {
      return (within(p.y, lo.y, hi.y) && at(p.x, lo.x, hi.x)) && at(
        p.z,
        lo.z,
        hi.z,
      );
    } else {
      return (within(p.z, lo.z, hi.z) && at(p.x, lo.x, hi.x)) && at(
        p.y,
        lo.y,
        hi.y,
      );
    }
  };
  let around = (p, axis) => {
    let _block;
    if (axis === 0) {
      _block = [new Vec3(0.0, tiny, 0.0), new Vec3(0.0, 0.0, tiny)];
    } else if (axis === 1) {
      _block = [new Vec3(tiny, 0.0, 0.0), new Vec3(0.0, 0.0, tiny)];
    } else {
      _block = [new Vec3(tiny, 0.0, 0.0), new Vec3(0.0, tiny, 0.0)];
    }
    let $ = _block;
    let a = $[0];
    let b = $[1];
    return listPrepend(
      add(p, add(a, b)),
      listPrepend(
        add(p, sub(a, b)),
        listPrepend(
          sub(p, add(a, b)),
          listPrepend(sub(p, sub(a, b)), $List$Empty$const),
        ),
      ),
    );
  };
  let crease = (p, axis) => {
    let filled = $list.map(around(p, axis), occupied);
    if (filled instanceof $Empty) {
      return false;
    } else if (filled.head) {
      let $ = filled.tail;
      if ($ instanceof $Empty) {
        return false;
      } else if ($.head) {
        let $1 = $.tail;
        if ($1 instanceof $Empty) {
          return false;
        } else if ($1.head) {
          let $2 = $1.tail;
          if ($2 instanceof $Empty) {
            return false;
          } else if (!$2.head && $2.tail instanceof $Empty) {
            return true;
          } else {
            return false;
          }
        } else {
          let $2 = $1.tail;
          if ($2 instanceof $Empty) {
            return false;
          } else if ($2.head && $2.tail instanceof $Empty) {
            return true;
          } else {
            return false;
          }
        }
      } else {
        let $1 = $.tail;
        if ($1 instanceof $Empty) {
          return false;
        } else if ($1.head) {
          let $2 = $1.tail;
          if ($2 instanceof $Empty) {
            return false;
          } else if ($2.head) {
            if ($2.tail instanceof $Empty) {
              return true;
            } else {
              return false;
            }
          } else if ($2.tail instanceof $Empty) {
            return true;
          } else {
            return false;
          }
        } else {
          let $2 = $1.tail;
          if ($2 instanceof $Empty) {
            return false;
          } else if (!$2.head && $2.tail instanceof $Empty) {
            return true;
          } else {
            return false;
          }
        }
      }
    } else {
      let $ = filled.tail;
      if ($ instanceof $Empty) {
        return false;
      } else if ($.head) {
        let $1 = $.tail;
        if ($1 instanceof $Empty) {
          return false;
        } else if ($1.head) {
          let $2 = $1.tail;
          if ($2 instanceof $Empty) {
            return false;
          } else if ($2.head && $2.tail instanceof $Empty) {
            return true;
          } else {
            return false;
          }
        } else {
          let $2 = $1.tail;
          if ($2 instanceof $Empty) {
            return false;
          } else if ($2.head) {
            if ($2.tail instanceof $Empty) {
              return true;
            } else {
              return false;
            }
          } else if ($2.tail instanceof $Empty) {
            return true;
          } else {
            return false;
          }
        }
      } else {
        let $1 = $.tail;
        if ($1 instanceof $Empty) {
          return false;
        } else if ($1.head) {
          let $2 = $1.tail;
          if ($2 instanceof $Empty) {
            return false;
          } else if (!$2.head && $2.tail instanceof $Empty) {
            return true;
          } else {
            return false;
          }
        } else {
          let $2 = $1.tail;
          if ($2 instanceof $Empty) {
            return false;
          } else if ($2.head && $2.tail instanceof $Empty) {
            return true;
          } else {
            return false;
          }
        }
      }
    }
  };
  let _pipe = $list.index_map(
    boxes,
    (b, k) => { return [b, $list.take(boxes, k)]; },
  );
  return $list.flat_map(
    _pipe,
    (pair) => {
      let lo;
      let hi;
      let earlier;
      earlier = pair[1];
      lo = pair[0][0];
      hi = pair[0][1];
      return $list.flat_map(
        listPrepend(0, listPrepend(1, listPrepend(2, $List$Empty$const))),
        (axis) => {
          return $list.flat_map(
            listPrepend(
              [0, 0],
              listPrepend(
                [1, 0],
                listPrepend([0, 1], listPrepend([1, 1], $List$Empty$const)),
              ),
            ),
            (sides) => {
              let s = sides[0];
              let t = sides[1];
              let point = (along) => {
                if (axis === 0) {
                  return new Vec3(
                    along,
                    pick(s, lo.y, hi.y),
                    pick(t, lo.z, hi.z),
                  );
                } else if (axis === 1) {
                  return new Vec3(
                    pick(s, lo.x, hi.x),
                    along,
                    pick(t, lo.z, hi.z),
                  );
                } else {
                  return new Vec3(
                    pick(s, lo.x, hi.x),
                    pick(t, lo.y, hi.y),
                    along,
                  );
                }
              };
              let _block;
              if (axis === 0) {
                _block = [lo.x, hi.x];
              } else if (axis === 1) {
                _block = [lo.y, hi.y];
              } else {
                _block = [lo.z, hi.z];
              }
              let $ = _block;
              let from = $[0];
              let to = $[1];
              let n = $float.round((to - from) * 64.0);
              let at = (i) => { return from + ((to - from) * fraction(i, n)); };
              let kept = $list.map(
                upto(n - 1),
                (i) => {
                  let mid = point((at(i) + at(i + 1)) / 2.0);
                  return (crease(mid, axis) && !hidden(mid)) && !$list.any(
                    earlier,
                    (_capture) => { return on_edge(_capture, mid, axis); },
                  );
                },
              );
              let _pipe$1 = runs(kept, 0, $List$Empty$const);
              return $list.map(
                _pipe$1,
                (run) => {
                  return listPrepend(
                    point(at(run[0])),
                    listPrepend(point(at(run[1])), $List$Empty$const),
                  );
                },
              );
            },
          );
        },
      );
    },
  );
}

/**
 * The Penrose triangle, as the real sculptures make it: three square beams that
 * meet only from one viewpoint. The beams run along x, then y, then z through a
 * grid of unit cubes, so the last beam's end cube lies straight behind the first
 * beam's start cube along the (1, 1, 1) diagonal. That diagonal is turned to
 * point away from the viewer, so at spin 0, tilt 0 with the camera at rest the
 * ends overlap and the triangle looks closed; any turn pulls them apart.
 *
 * Perspective would make the far end look smaller than the near one, so every
 * point is first pushed out along its sight line by D / (D - z), where D is the
 * camera's distance. That map keeps straight lines straight, and the camera's
 * projection exactly undoes it, so the default view is the exact (orthographic)
 * drawing: the two ends land on the same pixels. Only the edges seen from that
 * view are drawn (visible_edges), as on the sculptures, since a wireframe with
 * every edge shows through the joints and spoils the illusion. 19 strokes.
 */
export function penrose_strokes(cx, cy, size, spin, tilt) {
  let n = 4.0;
  let m = n + 1.0;
  let beams = listPrepend(
    [new Vec3(0.0, 0.0, 0.0), new Vec3(m, 1.0, 1.0)],
    listPrepend(
      [new Vec3(n, 1.0, 0.0), new Vec3(m, m, 1.0)],
      listPrepend([new Vec3(n, n, 1.0), new Vec3(m, m, m)], $List$Empty$const),
    ),
  );
  let r3 = 1.7320508075688772;
  let r6 = 2.449489742783178;
  let r2 = 1.4142135623730951;
  let e3 = new Vec3(
    divideFloat(1.0, r3),
    divideFloat(1.0, r3),
    divideFloat(1.0, r3),
  );
  let e2 = new Vec3(divideFloat(-1.0, r2), 0.0, divideFloat(1.0, r2));
  let e1 = new Vec3(
    divideFloat(-1.0, r6),
    divideFloat(2.0, r6),
    divideFloat(-1.0, r6),
  );
  let middle = new Vec3(m / 2.0, m / 2.0, m / 2.0);
  let to_view = (p) => {
    let q = sub(p, middle);
    return new Vec3(dot(q, e1), dot(q, e2), dot(q, e3));
  };
  let radius = 5.0;
  let d = $surfaces.camera_distance * radius;
  let undo_perspective = (p) => { return scale(p, divideFloat(d, (d - p.z))); };
  let edges = $list.map(
    visible_edges(beams),
    (_capture) => { return $list.map(_capture, to_view); },
  );
  let points = $list.flatten(edges);
  let extent = (get) => {
    let values = $list.map(points, get);
    if (values instanceof $Empty) {
      return 0.0;
    } else {
      let first = values.head;
      return ($list.fold(values, first, $float.min) + $list.fold(
        values,
        first,
        $float.max,
      )) / 2.0;
    }
  };
  let shift = new Vec3(
    extent((p) => { return p.x; }),
    extent((p) => { return p.y; }),
    0.0,
  );
  let _pipe = $list.map(
    edges,
    (_capture) => {
      return $list.map(
        _capture,
        (p) => { return undo_perspective(sub(p, shift)); },
      );
    },
  );
  return $surfaces.place_strips_about(
    _pipe,
    new Vec3(0.0, 0.0, 0.0),
    radius,
    cx,
    cy,
    size,
    spin,
    tilt,
  );
}

/**
 * A moai, an Easter Island head: a slab torso, then the tall head (a block that
 * widens slightly upward), the heavy brow ridge, the deep eye sockets beneath
 * it, the long wedge of the nose, the pursed lips and jutting chin, and the long
 * ears. 60 strokes.
 */
export function moai_strokes(cx, cy, size, spin, tilt) {
  let face = -0.46;
  let _pipe = $list.flatten(
    listPrepend(
      box(new Vec3(0.0, 0.5, 0.05), 0.78, 0.5, 0.38),
      listPrepend(
        block(
          listPrepend(
            new Vec3(-0.5, 1.0, face),
            listPrepend(
              new Vec3(0.5, 1.0, face),
              listPrepend(
                new Vec3(0.5, 1.0, 0.42),
                listPrepend(new Vec3(-0.5, 1.0, 0.42), $List$Empty$const),
              ),
            ),
          ),
          listPrepend(
            new Vec3(-0.56, 3.0, face),
            listPrepend(
              new Vec3(0.56, 3.0, face),
              listPrepend(
                new Vec3(0.56, 3.0, 0.42),
                listPrepend(new Vec3(-0.56, 3.0, 0.42), $List$Empty$const),
              ),
            ),
          ),
        ),
        listPrepend(
          box(new Vec3(0.0, 2.42, face - 0.1), 0.56, 0.09, 0.12),
          listPrepend(
            box(new Vec3(-0.25, 2.2, face + 0.02), 0.15, 0.09, 0.07),
            listPrepend(
              box(new Vec3(0.25, 2.2, face + 0.02), 0.15, 0.09, 0.07),
              listPrepend(
                block(
                  listPrepend(
                    new Vec3(-0.17, 1.6, face),
                    listPrepend(
                      new Vec3(0.17, 1.6, face),
                      listPrepend(
                        new Vec3(0.17, 1.6, -0.8),
                        listPrepend(
                          new Vec3(-0.17, 1.6, -0.8),
                          $List$Empty$const,
                        ),
                      ),
                    ),
                  ),
                  listPrepend(
                    new Vec3(-0.06, 2.3, face),
                    listPrepend(
                      new Vec3(0.06, 2.3, face),
                      listPrepend(
                        new Vec3(0.06, 2.3, -0.58),
                        listPrepend(
                          new Vec3(-0.06, 2.3, -0.58),
                          $List$Empty$const,
                        ),
                      ),
                    ),
                  ),
                ),
                listPrepend(
                  box(new Vec3(0.0, 1.4, face - 0.06), 0.22, 0.05, 0.06),
                  listPrepend(
                    box(new Vec3(0.0, 1.14, face - 0.07), 0.32, 0.12, 0.07),
                    listPrepend(
                      box(new Vec3(-0.57, 2.0, 0.02), 0.05, 0.48, 0.13),
                      listPrepend(
                        box(new Vec3(0.57, 2.0, 0.02), 0.05, 0.48, 0.13),
                        $List$Empty$const,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return $surfaces.place_strips(_pipe, cx, cy, size, spin, tilt);
}

function solid(bottom, top) {
  if (bottom instanceof $Empty) {
    return block(bottom, top);
  } else if (top instanceof $Empty) {
    return block(bottom, top);
  } else {
    let $ = bottom.tail;
    if ($ instanceof $Empty) {
      return block(bottom, top);
    } else {
      let $1 = top.tail;
      if ($1 instanceof $Empty) {
        return block(bottom, top);
      } else {
        let $2 = $.tail;
        if ($2 instanceof $Empty) {
          return block(bottom, top);
        } else {
          let $3 = $1.tail;
          if ($3 instanceof $Empty) {
            return block(bottom, top);
          } else {
            let $4 = $2.tail;
            if ($4 instanceof $Empty) {
              return block(bottom, top);
            } else {
              let $5 = $3.tail;
              if ($5 instanceof $Empty) {
                return block(bottom, top);
              } else if ($4.tail instanceof $Empty && $5.tail instanceof $Empty) {
                let b0 = bottom.head;
                let t0 = top.head;
                let b1 = $.head;
                let t1 = $1.head;
                let b2 = $2.head;
                let t2 = $3.head;
                let b3 = $4.head;
                let t3 = $5.head;
                return listPrepend(
                  listPrepend(
                    b0,
                    listPrepend(
                      b1,
                      listPrepend(
                        b2,
                        listPrepend(
                          b3,
                          listPrepend(
                            b0,
                            listPrepend(
                              t0,
                              listPrepend(
                                t1,
                                listPrepend(
                                  t2,
                                  listPrepend(
                                    t3,
                                    listPrepend(t0, $List$Empty$const),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  listPrepend(
                    listPrepend(
                      t1,
                      listPrepend(
                        b1,
                        listPrepend(
                          b2,
                          listPrepend(
                            t2,
                            listPrepend(t3, listPrepend(b3, $List$Empty$const)),
                          ),
                        ),
                      ),
                    ),
                    $List$Empty$const,
                  ),
                );
              } else {
                return block(bottom, top);
              }
            }
          }
        }
      }
    }
  }
}

function arch(bottom, across, r, tall) {
  let up = new Vec3(0.0, 1.0, 0.0);
  let spring = add(bottom, scale(up, tall));
  let curve = path(
    12,
    (t) => {
      let a = pi * (1.0 - t);
      return add(spring, add(scale(across, r * cos(a)), scale(up, r * sin(a))));
    },
  );
  return $list.flatten(
    listPrepend(
      listPrepend(add(bottom, scale(across, 0.0 - r)), $List$Empty$const),
      listPrepend(
        curve,
        listPrepend(
          listPrepend(
            add(bottom, scale(across, r)),
            listPrepend(add(bottom, scale(across, 0.0 - r)), $List$Empty$const),
          ),
          $List$Empty$const,
        ),
      ),
    ),
  );
}

/**
 * The Campanile (Sather Tower), drawn base up: a slightly wider base, the tall
 * square shaft, a clock face on each side near its top, the clock band, a
 * balcony ledge, the belfry with two open arched windows on each side, its
 * cornice, then the pointed pyramidal spire and the lantern at its tip.
 * 29 strokes.
 */
export function campanile_strokes(cx, cy, size, spin, tilt) {
  let half = 0.5;
  let x = new Vec3(1.0, 0.0, 0.0);
  let z = new Vec3(0.0, 0.0, 1.0);
  let sides = listPrepend(
    [scale(z, -1.0), x],
    listPrepend(
      [x, z],
      listPrepend(
        [z, scale(x, -1.0)],
        listPrepend([scale(x, -1.0), scale(z, -1.0)], $List$Empty$const),
      ),
    ),
  );
  let clocks = $list.map(
    sides,
    (side) => {
      let out = side[0];
      return ring(
        add(new Vec3(0.0, 5.55, 0.0), scale(out, half + 0.01)),
        scale(side[1], 0.27),
        new Vec3(0.0, 0.27, 0.0),
        20,
      );
    },
  );
  let windows = $list.flat_map(
    sides,
    (side) => {
      let out = side[0];
      let along = side[1];
      return $list.map(
        listPrepend(-0.2, listPrepend(0.2, $List$Empty$const)),
        (offset) => {
          return arch(
            add(
              new Vec3(0.0, 6.4, 0.0),
              add(scale(out, half), scale(along, offset)),
            ),
            along,
            0.12,
            0.55,
          );
        },
      );
    },
  );
  let tier = (y0, y1, h0, h1) => {
    return solid(square(y0, h0), square(y1, h1));
  };
  let _pipe = $list.flatten(
    toList([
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
      listPrepend(
        listPrepend(
          new Vec3(0.0, 9.54, 0.0),
          listPrepend(new Vec3(0.0, 9.8, 0.0), $List$Empty$const),
        ),
        $List$Empty$const,
      ),
    ]),
  );
  return $surfaces.place_strips(_pipe, cx, cy, size, spin, tilt);
}

/**
 * A grizzly bear on all fours, side on at spin 0 (it faces -x): four thick,
 * short legs with their broad paws first, then the long body sloping down to
 * the rump, the high shoulder hump that grizzlies have, the heavy head slung
 * below the hump with its tapering muzzle and nose, the rounded ears, and the
 * small tail. Each leg has four side lines, so it shows its thickness from the
 * side as well as the front. 68 strokes.
 */
export function grizzly_strokes(cx, cy, size, spin, tilt) {
  let leg = (x, z, top) => {
    return $list.append(
      limb(new Vec3(x, top, z), new Vec3(x, 0.12, z), 0.27, 0.22, 4),
      ovoid(new Vec3(x - 0.08, 0.07, z), 0.24, 0.07, 0.19, 1, 2),
    );
  };
  let ear = (z) => {
    return ovoid(new Vec3(-1.02, 1.46, z), 0.1, 0.1, 0.05, 1, 2);
  };
  let _pipe = $list.flatten(
    toList([
      leg(-0.6, -0.3, 0.85),
      leg(-0.6, 0.3, 0.85),
      leg(0.6, -0.3, 0.8),
      leg(0.6, 0.3, 0.8),
      ellipsoid(
        new Vec3(0.05, 0.98, 0.0),
        new Vec3(1.0, -0.08, 0.0),
        new Vec3(0.04, 0.5, 0.0),
        new Vec3(0.0, 0.0, 0.52),
        3,
        3,
      ),
      ovoid(new Vec3(-0.5, 1.4, 0.0), 0.46, 0.36, 0.42, 2, 3),
      ovoid(new Vec3(-1.12, 1.18, 0.0), 0.33, 0.28, 0.28, 2, 3),
      ovoid(new Vec3(-1.42, 1.06, 0.0), 0.22, 0.14, 0.15, 2, 2),
      ovoid(new Vec3(-1.63, 1.08, 0.0), 0.05, 0.05, 0.07, 1, 2),
      ear(-0.19),
      ear(0.19),
      ovoid(new Vec3(1.04, 1.0, 0.0), 0.09, 0.08, 0.08, 1, 2),
    ]),
  );
  return $surfaces.place_strips(_pipe, cx, cy, size, spin, tilt);
}
