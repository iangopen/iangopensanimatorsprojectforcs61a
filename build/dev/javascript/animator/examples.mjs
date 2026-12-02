//# sourceMappingURL=examples.mjs.map
import { toList } from "./gleam.mjs";

export const all = /* @__PURE__ */ toList([
  [
    "fan",
    "fn draw(shape_slider: Int) -> List(Path) {\n  fan(30, Point(-200, -200))\n}\n\nfn fan(n: Int, start: Point) -> List(Path) {\n  case n > 0 {\n    True -> [Path(Line(start, Point(n * 10, 200)), 0, 30, 3), ..fan(n - 1, start)]\n    False -> []\n  }\n}\n",
  ],
  [
    "square_spiral",
    "fn draw(shape_slider: Int) -> List(Path) {\n  let turns = 20 + shape_slider / 4\n  spiral(Point(0, 0), Point(1, 0), 0, turns)\n}\n\nfn spiral(p: Point, d: Point, i: Int, n: Int) -> List(Path) {\n  case i == n {\n    True -> []\n    False -> {\n      let len = { i / 2 + 1 } * 24\n      let q = Point(p.x + d.x * len, p.y + d.y * len)\n      [\n        Path(Line(p, q), i * 3, i * 3 + 3, 3),\n        ..spiral(q, Point(0 - d.y, d.x), i + 1, n)\n      ]\n    }\n  }\n}\n",
  ],
  [
    "string_art",
    "fn draw(shape_slider: Int) -> List(Path) {\n  let n = 8 + shape_slider / 10\n  list.flatten([\n    quadrant(1, 1, n, 0),\n    quadrant(-1, 1, n, n + 1),\n    quadrant(-1, -1, n, { n + 1 } * 2),\n    quadrant(1, -1, n, { n + 1 } * 3),\n  ])\n}\n\nfn quadrant(sx: Int, sy: Int, n: Int, base: Int) -> List(Path) {\n  strings(0, sx, sy, n, base)\n}\n\nfn strings(i: Int, sx: Int, sy: Int, n: Int, base: Int) -> List(Path) {\n  case i > n {\n    True -> []\n    False -> {\n      let a = Point(sx * 420 * i / n, 0)\n      let b = Point(0, sy * 420 * { n - i } / n)\n      let t = { base + i } * 2\n      [Path(Line(a, b), t, t + 8, 2), ..strings(i + 1, sx, sy, n, base)]\n    }\n  }\n}\n",
  ],
  [
    "tree",
    "fn draw(shape_slider: Int) -> List(Path) {\n  let depth = 4 + shape_slider / 20\n  branch(Point(0, 420), Point(0, -220), 0, depth)\n}\n\nfn branch(p: Point, d: Point, level: Int, depth: Int) -> List(Path) {\n  case level == depth {\n    True -> []\n    False -> {\n      let q = Point(p.x + d.x, p.y + d.y)\n      let left = Point({ d.x - d.y } / 2, { d.y + d.x } / 2)\n      let right = Point({ d.x + d.y } / 2, { d.y - d.x } / 2)\n      [\n        Path(Line(p, q), level * 4, level * 4 + 4, depth - level),\n        ..list.append(\n          branch(q, left, level + 1, depth),\n          branch(q, right, level + 1, depth),\n        )\n      ]\n    }\n  }\n}\n",
  ],
  [
    "torus",
    "fn draw(shape_slider: Int) -> List(Path) {\n  let spin = shape_slider * 4\n  let tilt = 30 + shape_slider * 2\n  torus(Point(0, 0), 300, spin, tilt, 0, 40)\n}\n",
  ],
  [
    "mobius",
    "fn draw(shape_slider: Int) -> List(Path) {\n  let spin = shape_slider * 4\n  let tilt = 30 + shape_slider * 2\n  mobius(Point(0, 0), 300, spin, tilt, 0, 40)\n}\n",
  ],
  [
    "hyperboloid",
    "fn draw(shape_slider: Int) -> List(Path) {\n  let spin = shape_slider * 4\n  let tilt = 30 + shape_slider * 2\n  hyperboloid(Point(0, 0), 300, spin, tilt, 0, 40)\n}\n",
  ],
  [
    "klein",
    "fn draw(shape_slider: Int) -> List(Path) {\n  let spin = shape_slider * 4\n  let tilt = 30 + shape_slider * 2\n  klein(Point(0, 0), 320, spin, tilt, 0, 40)\n}\n",
  ],
  [
    "gomboc",
    "fn draw(shape_slider: Int) -> List(Path) {\n  let spin = shape_slider * 4\n  let tilt = 30 + shape_slider * 2\n  gomboc(Point(0, 0), 300, spin, tilt, 0, 40)\n}\n",
  ],
  [
    "pentomino",
    "fn draw(shape_slider: Int) -> List(Path) {\n  let spin = shape_slider * 4\n  let tilt = 30 + shape_slider * 2\n  pentomino(Point(0, 0), 300, spin, tilt, 0, 40)\n}\n",
  ],
  [
    "babel",
    "fn draw(shape_slider: Int) -> List(Path) {\n  let spin = shape_slider * 4\n  babel(Point(0, 0), 380, spin, 20, 0, 40)\n}\n",
  ],
  [
    "liberty",
    "fn draw(shape_slider: Int) -> List(Path) {\n  let spin = shape_slider * 4\n  liberty(Point(0, 0), 420, spin, 5, 0, 40)\n}\n",
  ],
  [
    "tesseract",
    "fn draw(shape_slider: Int) -> List(Path) {\n  // spin turns the hypercube in 4D; slide to turn it inside out.\n  let spin = shape_slider * 4\n  tesseract(Point(0, 0), 380, spin, 25, 0, 40)\n}\n",
  ],
  [
    "dna",
    "fn draw(shape_slider: Int) -> List(Path) {\n  let spin = shape_slider * 4\n  dna(Point(0, 0), 420, spin, 15, 0, 40)\n}\n",
  ],
  [
    "penrose",
    "fn draw(shape_slider: Int) -> List(Path) {\n  // At the slider's starting value (10) the view is spin 0, tilt 0, where\n  // the impossible triangle closes. Slide either way to pull it apart.\n  let spin = { shape_slider - 10 } * 3\n  penrose(Point(0, 0), 380, spin, 0, 0, 40)\n}\n",
  ],
  [
    "moai",
    "fn draw(shape_slider: Int) -> List(Path) {\n  let spin = shape_slider * 4\n  moai(Point(0, 0), 400, spin, 10, 0, 40)\n}\n",
  ],
  [
    "campanile",
    "fn draw(shape_slider: Int) -> List(Path) {\n  let spin = shape_slider * 4\n  campanile(Point(0, 0), 440, spin, 10, 0, 40)\n}\n",
  ],
  [
    "grizzly",
    "fn draw(shape_slider: Int) -> List(Path) {\n  let spin = shape_slider * 4\n  grizzly(Point(0, 0), 320, spin, 10, 0, 40)\n}\n",
  ],
]);
