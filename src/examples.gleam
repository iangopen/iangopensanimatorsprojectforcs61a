//// The drawings that a browser with no saved library starts with: each one's
//// name and source.

pub const all = [
  #(
    "fan",
    "fn draw(shape_slider: Int) -> List(Path) {
  fan(30, Point(-200, -200))
}

fn fan(n: Int, start: Point) -> List(Path) {
  case n > 0 {
    True -> [Path(Line(start, Point(n * 10, 200)), 0, 30, 3), ..fan(n - 1, start)]
    False -> []
  }
}
",
  ),
  #(
    "square_spiral",
    "fn draw(shape_slider: Int) -> List(Path) {
  let turns = 20 + shape_slider / 4
  spiral(Point(0, 0), Point(1, 0), 0, turns)
}

fn spiral(p: Point, d: Point, i: Int, n: Int) -> List(Path) {
  case i == n {
    True -> []
    False -> {
      let len = { i / 2 + 1 } * 24
      let q = Point(p.x + d.x * len, p.y + d.y * len)
      [
        Path(Line(p, q), i * 3, i * 3 + 3, 3),
        ..spiral(q, Point(0 - d.y, d.x), i + 1, n)
      ]
    }
  }
}
",
  ),
  #(
    "string_art",
    "fn draw(shape_slider: Int) -> List(Path) {
  let n = 8 + shape_slider / 10
  list.flatten([
    quadrant(1, 1, n, 0),
    quadrant(-1, 1, n, n + 1),
    quadrant(-1, -1, n, { n + 1 } * 2),
    quadrant(1, -1, n, { n + 1 } * 3),
  ])
}

fn quadrant(sx: Int, sy: Int, n: Int, base: Int) -> List(Path) {
  strings(0, sx, sy, n, base)
}

fn strings(i: Int, sx: Int, sy: Int, n: Int, base: Int) -> List(Path) {
  case i > n {
    True -> []
    False -> {
      let a = Point(sx * 420 * i / n, 0)
      let b = Point(0, sy * 420 * { n - i } / n)
      let t = { base + i } * 2
      [Path(Line(a, b), t, t + 8, 2), ..strings(i + 1, sx, sy, n, base)]
    }
  }
}
",
  ),
  #(
    "tree",
    "fn draw(shape_slider: Int) -> List(Path) {
  let depth = 4 + shape_slider / 20
  branch(Point(0, 420), Point(0, -220), 0, depth)
}

fn branch(p: Point, d: Point, level: Int, depth: Int) -> List(Path) {
  case level == depth {
    True -> []
    False -> {
      let q = Point(p.x + d.x, p.y + d.y)
      let left = Point({ d.x - d.y } / 2, { d.y + d.x } / 2)
      let right = Point({ d.x + d.y } / 2, { d.y - d.x } / 2)
      [
        Path(Line(p, q), level * 4, level * 4 + 4, depth - level),
        ..list.append(
          branch(q, left, level + 1, depth),
          branch(q, right, level + 1, depth),
        )
      ]
    }
  }
}
",
  ),
  #(
    "torus",
    "fn draw(shape_slider: Int) -> List(Path) {
  let spin = shape_slider * 4
  let tilt = 30 + shape_slider * 2
  torus(Point(0, 0), 300, spin, tilt, 0, 40)
}
",
  ),
  #(
    "mobius",
    "fn draw(shape_slider: Int) -> List(Path) {
  let spin = shape_slider * 4
  let tilt = 30 + shape_slider * 2
  mobius(Point(0, 0), 300, spin, tilt, 0, 40)
}
",
  ),
  #(
    "hyperboloid",
    "fn draw(shape_slider: Int) -> List(Path) {
  let spin = shape_slider * 4
  let tilt = 30 + shape_slider * 2
  hyperboloid(Point(0, 0), 300, spin, tilt, 0, 40)
}
",
  ),
  #(
    "klein",
    "fn draw(shape_slider: Int) -> List(Path) {
  let spin = shape_slider * 4
  let tilt = 30 + shape_slider * 2
  klein(Point(0, 0), 320, spin, tilt, 0, 40)
}
",
  ),
  #(
    "gomboc",
    "fn draw(shape_slider: Int) -> List(Path) {
  let spin = shape_slider * 4
  let tilt = 30 + shape_slider * 2
  gomboc(Point(0, 0), 300, spin, tilt, 0, 40)
}
",
  ),
  #(
    "pentomino",
    "fn draw(shape_slider: Int) -> List(Path) {
  let spin = shape_slider * 4
  let tilt = 30 + shape_slider * 2
  pentomino(Point(0, 0), 300, spin, tilt, 0, 40)
}
",
  ),
  #(
    "babel",
    "fn draw(shape_slider: Int) -> List(Path) {
  let spin = shape_slider * 4
  babel(Point(0, 0), 380, spin, 20, 0, 40)
}
",
  ),
  #(
    "liberty",
    "fn draw(shape_slider: Int) -> List(Path) {
  let spin = shape_slider * 4
  liberty(Point(0, 0), 420, spin, 5, 0, 40)
}
",
  ),
  #(
    "tesseract",
    "fn draw(shape_slider: Int) -> List(Path) {
  // spin turns the hypercube in 4D; slide to turn it inside out.
  let spin = shape_slider * 4
  tesseract(Point(0, 0), 380, spin, 25, 0, 40)
}
",
  ),
  #(
    "dna",
    "fn draw(shape_slider: Int) -> List(Path) {
  let spin = shape_slider * 4
  dna(Point(0, 0), 420, spin, 15, 0, 40)
}
",
  ),
  #(
    "penrose",
    "fn draw(shape_slider: Int) -> List(Path) {
  // At the slider's starting value (10) the view is spin 0, tilt 0, where
  // the impossible triangle closes. Slide either way to pull it apart.
  let spin = { shape_slider - 10 } * 3
  penrose(Point(0, 0), 380, spin, 0, 0, 40)
}
",
  ),
  #(
    "moai",
    "fn draw(shape_slider: Int) -> List(Path) {
  let spin = shape_slider * 4
  moai(Point(0, 0), 400, spin, 10, 0, 40)
}
",
  ),
  #(
    "campanile",
    "fn draw(shape_slider: Int) -> List(Path) {
  let spin = shape_slider * 4
  campanile(Point(0, 0), 440, spin, 10, 0, 40)
}
",
  ),
  #(
    "grizzly",
    "fn draw(shape_slider: Int) -> List(Path) {
  let spin = shape_slider * 4
  grizzly(Point(0, 0), 320, spin, 10, 0, 40)
}
",
  ),
]
