//// Animator -- an application for program-generated drawings.

import builtins
import camera
import data
import drawing
import editor
import errors
import examples
import gleam/float
import gleam/int
import gleam/list
import gleam/result
import lustre
import lustre/attribute as attr
import lustre/effect.{type Effect}
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import parser
import render
import shape.{type Path}

/// Your app's public address, once you've deployed it in Problem 13, such as
/// "https://your-username.github.io/animator/".
pub const public_url = "https://iangopen.github.io/iangopensanimatorsprojectforcs61a/"

/// Set to True if you would like your app's URL included in the course gallery.
pub const include_app_in_gallery = True

/// A link to your video from Problem 14, which anyone with the link can watch.
pub const video_url = "https://drive.google.com/file/d/1RLQI9gI781LYVSWOxeSRtsD-mKELaqja/view?usp=sharing"

/// Set to True if you would like your video included in the course gallery.
pub const include_video_in_gallery = False

const default_code =
  "fn draw(shape_slider: Int) -> List(Path) {\n  [Path(Line(Point(0, 0), Point(100, 100)), 0, 10, 2)]\n}\n"

// ── Model ──────────────────────────────────────────────────────────────────────

pub type Model {
  Model(
    // The code in the editor.
    source: String,
    // Whether the code editor is shown.
    code_open: Bool,
    // Every drawing in the library, as #(name, source), in menu order.
    drawings: List(#(String, String)),
    // The name of the drawing shown in the editor.
    selected: String,
    // The paths currently being animated (from the last successful run).
    paths: List(Path),
    // The value passed to draw(shape_slider).
    shape_slider: Int,
    // Animation speed, as a multiple of normal speed.
    speed: Float,
    // The error from the last run, if it failed; empty when it succeeded.
    error: String,
  )
}

pub type Msg {
  SetCode(String)
  SetShape(String)
  SetSpeed(String)
  Replay
  // The drawing drop-down: a drawing's name, or new_option to create one.
  SelectDrawing(String)

  // Layout controls
  ToggleCode

  // The drag camera moved (see camera.gleam): redraw with it, keeping the clock.
  CameraMoved
}

// ── Init ───────────────────────────────────────────────────────────────────────

pub fn init(_flags: Nil) -> #(Model, Effect(Msg)) {
  // Saved code comes first; an example's default fills in only what isn't
  // saved. The drawing that was open last time opens again.
  let #(drawings, selected) =
    data.restore(examples.all, "drawing 1", default_code)
  let assert Ok(source) = list.key_find(drawings, selected)
  #(
    Model(
      source: "",
      code_open: True,
      drawings: drawings,
      selected: selected,
      paths: [],
      shape_slider: 10,
      speed: 1.0,
      error: "",
    ),
    // Effects that happen automatically at the start go here.
    effect.batch([show_source(source), listen_to_camera()]),
  )
}

// Parse and evaluate a draw function at the given shape-slider value, returning
// the rendered paths on success, or a human-readable message on failure.
fn run_source(shape_slider: Int, source: String) -> Result(List(Path), String) {
  case parser.parse_program(source, builtins.global_frame()) {
    Error(msg) -> Error(msg)
    Ok(program) ->
      drawing.try_draw(shape_slider, program)
      // Convert Error(EvalError) to Error(String) with a useful error message.
      |> result.map_error(errors.error_message)
  }
}

// ── Update ─────────────────────────────────────────────────────────────────────

pub fn update(model: Model, msg: Msg) -> #(Model, Effect(Msg)) {
  case msg {
    ToggleCode -> #(Model(..model, code_open: !model.code_open), effect.none())

    // After each keystroke in the editor, evaluate user code and report errors.
    SetCode(text) -> {
      // Save the exact text first, synchronously, so it is stored even when
      // the code doesn't parse or evaluation is slow or fails.
      data.save_code(model.selected, text)
      rerun(
        Model(
          ..model,
          source: text,
          drawings: set_source(model.drawings, model.selected, text),
        ),
      )
    }

    SelectDrawing(choice) if choice == new_option -> {
      let name = fresh_name(model.drawings, 1)
      // Stores the new drawing's code and the name list right away.
      let drawings = data.add_drawing(model.drawings, name, default_code)
      data.save_selected(name)
      #(
        Model(..model, drawings: drawings, selected: name),
        show_source(default_code),
      )
    }

    SelectDrawing(name) ->
      case list.key_find(model.drawings, name) {
        Ok(source) -> {
          data.save_selected(name)
          #(Model(..model, selected: name), show_source(source))
        }
        Error(_) -> #(model, effect.none())
      }

    SetShape(text) ->
      case int.parse(text) {
        Ok(n) -> rerun(Model(..model, shape_slider: n))
        Error(_) -> #(model, effect.none())
      }

    SetSpeed(text) -> {
      let speed = parse_number(text, model.speed)
      #(
        Model(..model, speed: speed),
        effect.from(fn(_) { render.set_speed(speed) }),
      )
    }

    Replay -> #(model, effect.from(fn(_) { render.reset_clock() }))

    // Re-evaluate with the camera's new angles. The clock is never reset, so
    // the lines that have already drawn in stay drawn and the shape turns
    // smoothly under the mouse. A drawing with no surfaces doesn't change, so
    // nothing is redrawn. An error leaves everything as it was.
    CameraMoved ->
      case run_source(model.shape_slider, model.source) {
        Ok(paths) if paths != model.paths -> #(
          Model(..model, paths: paths),
          animate(paths, False),
        )
        _ -> #(model, effect.none())
      }
  }
}

/// Start the drag camera's listeners on the canvas. Each move of the camera
/// dispatches CameraMoved, at most once per animation frame.
fn listen_to_camera() -> Effect(Msg) {
  effect.from(fn(dispatch) { camera.listen(fn() { dispatch(CameraMoved) }) })
}

/// The drop-down value that means "create a new drawing". Drawing names are
/// generated as "drawing N" or come from examples, so they never collide.
const new_option = "__new__"

/// Put source in a fresh editor and evaluate it (mounting alone doesn't
/// report the text, so dispatch SetCode to animate it).
fn show_source(source: String) -> Effect(Msg) {
  effect.batch([
    editor.mount(source, SetCode),
    effect.from(fn(dispatch) { dispatch(SetCode(source)) }),
  ])
}

/// Replace the source stored under name.
fn set_source(
  drawings: List(#(String, String)),
  name: String,
  source: String,
) -> List(#(String, String)) {
  list.map(drawings, fn(d) {
    case d.0 == name {
      True -> #(name, source)
      False -> d
    }
  })
}

/// The first "drawing N" name, counting up from n, not already in use.
fn fresh_name(drawings: List(#(String, String)), n: Int) -> String {
  let name = "drawing " <> int.to_string(n)
  case list.key_find(drawings, name) {
    Ok(_) -> fresh_name(drawings, n + 1)
    Error(_) -> name
  }
}

// Range inputs report "1" or "1.5"; accept either.
fn parse_number(text: String, fallback: Float) -> Float {
  case float.parse(text), int.parse(text) {
    Ok(f), _ -> f
    _, Ok(n) -> int.to_float(n)
    _, _ -> fallback
  }
}

// Evaluate the current source at the current shape-slider value.
fn rerun(model: Model) -> #(Model, Effect(Msg)) {
  case run_source(model.shape_slider, model.source) {
    // Parsed and evaluated: animate the new drawing. Replay it from the
    // start only when the paths actually changed, so edits that don't
    // affect the drawing (whitespace, comments) don't restart it.
    Ok(paths) -> #(
      Model(..model, paths: paths, error: ""),
      animate(paths, paths != model.paths),
    )
    // Broken (parse or evaluation): keep the last good drawing and show
    // the error over it.
    Error(msg) -> #(Model(..model, error: msg), effect.none())
  }
}

/// Default stroke colour for every path.
const path_color = "#cfe3ff"

/// Hand the paths to the canvas animator, optionally restarting the clock.
fn animate(paths: List(Path), restart: Bool) -> Effect(Msg) {
  effect.from(fn(_dispatch) {
    paths
    |> list.map(render.render_path(_, path_color))
    |> render.set_drawing
    case restart {
      True -> render.reset_clock()
      False -> Nil
    }
  })
}

// ── View ──────────────────────────────────────────────────────────────────
//
// Two side-by-side panes: the code editor on the left and its rendered output on
// the right. The code column can be hidden to expand the right pane.

pub fn view(model: Model) -> Element(Msg) {
  let app_class = case model.code_open {
    True -> "app"
    False -> "app code-hidden"
  }
  // The code column still exists even when hidden (CSS collapses it) so the
  // mounted CodeMirror editor keeps its state across show/hide.
  html.div([attr.class(app_class)], [
    html.div([attr.class("code-col")], [
      editor.view_panel(ToggleCode),
    ]),
    view_anim(model),
  ])
}

fn view_anim(model: Model) -> Element(Msg) {
  html.div([attr.class("canvas-area")], [
    view_reveal_code(model),
    view_controls(model),
    html.canvas([attr.id("animation-canvas"), attr.class("canvas")]),
    html.p([attr.class("canvas-hint")], [
      html.text("Drag to rotate, double-click to reset"),
    ]),
    view_error(model),
  ])
}

// Sliders for the shape value and animation speed, plus a replay button.
fn view_controls(model: Model) -> Element(Msg) {
  html.div([attr.class("controls")], [
    view_drawing_select(model),
    html.label([attr.class("control")], [
      html.span([], [html.text("shape " <> int.to_string(model.shape_slider))]),
      html.input([
        attr.type_("range"),
        attr.min("0"),
        attr.max("100"),
        attr.step("1"),
        attr.value(int.to_string(model.shape_slider)),
        event.on_input(SetShape),
        attr.attribute("data-test-id", "shape-slider"),
      ]),
    ]),
    html.label([attr.class("control")], [
      html.span([], [html.text("speed " <> float.to_string(model.speed) <> "×")]),
      html.input([
        attr.type_("range"),
        attr.min("-2"),
        attr.max("4"),
        attr.step("0.25"),
        attr.value(float.to_string(model.speed)),
        event.on_input(SetSpeed),
        attr.attribute("data-test-id", "speed-slider"),
      ]),
    ]),
    html.button(
      [
        attr.class("icon-btn"),
        attr.attribute("title", "Replay"),
        event.on_click(Replay),
      ],
      [
        html.text("↺"),
      ],
    ),
  ])
}

// The drop-down of saved drawings, ending with an option to create a new one.
fn view_drawing_select(model: Model) -> Element(Msg) {
  let options =
    list.map(model.drawings, fn(d) {
      html.option([attr.value(d.0), attr.selected(d.0 == model.selected)], d.0)
    })
  html.select(
    [
      attr.class("drawing-select"),
      attr.attribute("data-test-id", "drawing-select"),
      event.on_change(SelectDrawing),
    ],
    list.append(options, [
      html.option([attr.value(new_option)], "+ new drawing"),
    ]),
  )
}

// The last error, overlaid on the canvas; nothing when the code ran cleanly.
fn view_error(model: Model) -> Element(Msg) {
  case model.error {
    "" -> element.none()
    msg -> html.pre([attr.class("output error-overlay")], [html.text(msg)])
  }
}

// The button that brings the code column back, overlaid on the top-left of the
// right pane. Nothing is rendered while the column is already showing (its own
// header holds the button that hides it).
fn view_reveal_code(model: Model) -> Element(Msg) {
  case model.code_open {
    True -> element.none()
    False ->
      html.button(
        [
          attr.class("icon-btn reveal-code"),
          attr.attribute("title", "Show code"),
          event.on_click(ToggleCode),
        ],
        [html.text("⟩")],
      )
  }
}

// ── Main ───────────────────────────────────────────────────────────────────────

pub fn main() -> Nil {
  let app = lustre.application(init, update, view)
  let assert Ok(_) = lustre.start(app, "#app", Nil)
  Nil
}
