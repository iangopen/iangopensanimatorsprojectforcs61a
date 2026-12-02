//# sourceMappingURL=app.mjs.map
import * as $float from "../gleam_stdlib/gleam/float.mjs";
import * as $int from "../gleam_stdlib/gleam/int.mjs";
import * as $list from "../gleam_stdlib/gleam/list.mjs";
import * as $result from "../gleam_stdlib/gleam/result.mjs";
import * as $lustre from "../lustre/lustre.mjs";
import * as $attr from "../lustre/lustre/attribute.mjs";
import * as $effect from "../lustre/lustre/effect.mjs";
import * as $element from "../lustre/lustre/element.mjs";
import * as $html from "../lustre/lustre/element/html.mjs";
import * as $event from "../lustre/lustre/event.mjs";
import * as $builtins from "./builtins.mjs";
import * as $camera from "./camera.mjs";
import * as $data from "./data.mjs";
import * as $drawing from "./drawing.mjs";
import * as $editor from "./editor.mjs";
import * as $errors from "./errors.mjs";
import * as $examples from "./examples.mjs";
import {
  Ok,
  List$Empty$const as $List$Empty$const,
  prepend as listPrepend,
  CustomType as $CustomType,
  makeError,
  isEqual,
} from "./gleam.mjs";
import * as $parser from "./parser.mjs";
import * as $render from "./render.mjs";
import * as $shape from "./shape.mjs";

const FILEPATH = "src/app.gleam";

export class Model extends $CustomType {
  constructor(source, code_open, drawings, selected, paths, shape_slider, speed, error) {
    super();
    this.source = source;
    this.code_open = code_open;
    this.drawings = drawings;
    this.selected = selected;
    this.paths = paths;
    this.shape_slider = shape_slider;
    this.speed = speed;
    this.error = error;
  }
}
export const Model$Model = (source, code_open, drawings, selected, paths, shape_slider, speed, error) =>
  new Model(source,
  code_open,
  drawings,
  selected,
  paths,
  shape_slider,
  speed,
  error);
export const Model$isModel = (value) => value instanceof Model;
export const Model$Model$source = (value) => value.source;
export const Model$Model$0 = (value) => value.source;
export const Model$Model$code_open = (value) => value.code_open;
export const Model$Model$1 = (value) => value.code_open;
export const Model$Model$drawings = (value) => value.drawings;
export const Model$Model$2 = (value) => value.drawings;
export const Model$Model$selected = (value) => value.selected;
export const Model$Model$3 = (value) => value.selected;
export const Model$Model$paths = (value) => value.paths;
export const Model$Model$4 = (value) => value.paths;
export const Model$Model$shape_slider = (value) => value.shape_slider;
export const Model$Model$5 = (value) => value.shape_slider;
export const Model$Model$speed = (value) => value.speed;
export const Model$Model$6 = (value) => value.speed;
export const Model$Model$error = (value) => value.error;
export const Model$Model$7 = (value) => value.error;

export class SetCode extends $CustomType {
  constructor($0) {
    super();
    this[0] = $0;
  }
}
export const Msg$SetCode = ($0) => new SetCode($0);
export const Msg$isSetCode = (value) => value instanceof SetCode;
export const Msg$SetCode$0 = (value) => value[0];

export class SetShape extends $CustomType {
  constructor($0) {
    super();
    this[0] = $0;
  }
}
export const Msg$SetShape = ($0) => new SetShape($0);
export const Msg$isSetShape = (value) => value instanceof SetShape;
export const Msg$SetShape$0 = (value) => value[0];

export class SetSpeed extends $CustomType {
  constructor($0) {
    super();
    this[0] = $0;
  }
}
export const Msg$SetSpeed = ($0) => new SetSpeed($0);
export const Msg$isSetSpeed = (value) => value instanceof SetSpeed;
export const Msg$SetSpeed$0 = (value) => value[0];

export class Replay extends $CustomType {}
export const Msg$Replay$const = new Replay();
export const Msg$Replay = () => Msg$Replay$const;
export const Msg$isReplay = (value) => value instanceof Replay;

export class SelectDrawing extends $CustomType {
  constructor($0) {
    super();
    this[0] = $0;
  }
}
export const Msg$SelectDrawing = ($0) => new SelectDrawing($0);
export const Msg$isSelectDrawing = (value) => value instanceof SelectDrawing;
export const Msg$SelectDrawing$0 = (value) => value[0];

export class ToggleCode extends $CustomType {}
export const Msg$ToggleCode$const = new ToggleCode();
export const Msg$ToggleCode = () => Msg$ToggleCode$const;
export const Msg$isToggleCode = (value) => value instanceof ToggleCode;

export class CameraMoved extends $CustomType {}
export const Msg$CameraMoved$const = new CameraMoved();
export const Msg$CameraMoved = () => Msg$CameraMoved$const;
export const Msg$isCameraMoved = (value) => value instanceof CameraMoved;

const default_code = "fn draw(shape_slider: Int) -> List(Path) {\n  [Path(Line(Point(0, 0), Point(100, 100)), 0, 10, 2)]\n}\n";

/**
 * Default stroke colour for every path.
 * 
 * @ignore
 */
const path_color = "#cfe3ff";

/**
 * The drop-down value that means "create a new drawing". Drawing names are
 * generated as "drawing N" or come from examples, so they never collide.
 * 
 * @ignore
 */
const new_option = "__new__";

/**
 * Your app's public address, once you've deployed it in Problem 13, such as
 * "https://your-username.github.io/animator/".
 */
export const public_url = "https://iangopen.github.io/iangopensanimatorsprojectforcs61a/";

/**
 * Set to True if you would like your app's URL included in the course gallery.
 */
export const include_app_in_gallery = true;

/**
 * A link to your video from Problem 14, which anyone with the link can watch.
 */
export const video_url = "https://drive.google.com/file/d/1RLQI9gI781LYVSWOxeSRtsD-mKELaqja/view?usp=sharing";

/**
 * Set to True if you would like your video included in the course gallery.
 */
export const include_video_in_gallery = false;

/**
 * Start the drag camera's listeners on the canvas. Each move of the camera
 * dispatches CameraMoved, at most once per animation frame.
 * 
 * @ignore
 */
function listen_to_camera() {
  return $effect.from(
    (dispatch) => {
      return $camera.listen(() => { return dispatch(Msg$CameraMoved$const); });
    },
  );
}

/**
 * Put source in a fresh editor and evaluate it (mounting alone doesn't
 * report the text, so dispatch SetCode to animate it).
 * 
 * @ignore
 */
function show_source(source) {
  return $effect.batch(
    listPrepend(
      $editor.mount(source, (var0) => { return new SetCode(var0); }),
      listPrepend(
        $effect.from((dispatch) => { return dispatch(new SetCode(source)); }),
        $List$Empty$const,
      ),
    ),
  );
}

export function init(_) {
  let $ = $data.restore($examples.all, "drawing 1", default_code);
  let drawings = $[0];
  let selected = $[1];
  let $1 = $list.key_find(drawings, selected);
  let source;
  if ($1 instanceof Ok) {
    source = $1[0];
  } else {
    throw makeError(
      "let_assert",
      FILEPATH,
      "app",
      85,
      "init",
      "Pattern match failed, no pattern matched the value.",
      {
        value: $1,
        start: 2950,
        end: 3007,
        pattern_start: 2961,
        pattern_end: 2971
      }
    )
  }
  return [
    new Model("", true, drawings, selected, $List$Empty$const, 10, 1.0, ""),
    $effect.batch(
      listPrepend(
        show_source(source),
        listPrepend(listen_to_camera(), $List$Empty$const),
      ),
    ),
  ];
}

function run_source(shape_slider, source) {
  let $ = $parser.parse_program(source, $builtins.global_frame());
  if ($ instanceof Ok) {
    let program = $[0];
    let _pipe = $drawing.try_draw(shape_slider, program);
    return $result.map_error(_pipe, $errors.error_message);
  } else {
    return $;
  }
}

/**
 * Hand the paths to the canvas animator, optionally restarting the clock.
 * 
 * @ignore
 */
function animate(paths, restart) {
  return $effect.from(
    (_) => {
      let _pipe = paths;
      let _pipe$1 = $list.map(
        _pipe,
        (_capture) => { return $render.render_path(_capture, path_color); },
      );
      $render.set_drawing(_pipe$1);
      if (restart) {
        return $render.reset_clock();
      } else {
        return undefined;
      }
    },
  );
}

function parse_number(text, fallback) {
  let $ = $float.parse(text);
  let $1 = $int.parse(text);
  if ($ instanceof Ok) {
    let f = $[0];
    return f;
  } else if ($1 instanceof Ok) {
    let n = $1[0];
    return $int.to_float(n);
  } else {
    return fallback;
  }
}

function rerun(model) {
  let $ = run_source(model.shape_slider, model.source);
  if ($ instanceof Ok) {
    let paths = $[0];
    return [
      new Model(
        model.source,
        model.code_open,
        model.drawings,
        model.selected,
        paths,
        model.shape_slider,
        model.speed,
        "",
      ),
      animate(paths, !isEqual(paths, model.paths)),
    ];
  } else {
    let msg = $[0];
    return [
      new Model(
        model.source,
        model.code_open,
        model.drawings,
        model.selected,
        model.paths,
        model.shape_slider,
        model.speed,
        msg,
      ),
      $effect.none(),
    ];
  }
}

/**
 * The first "drawing N" name, counting up from n, not already in use.
 * 
 * @ignore
 */
function fresh_name(loop$drawings, loop$n) {
  while (true) {
    let drawings = loop$drawings;
    let n = loop$n;
    let name = "drawing " + $int.to_string(n);
    let $ = $list.key_find(drawings, name);
    if ($ instanceof Ok) {
      loop$drawings = drawings;
      loop$n = n + 1;
    } else {
      return name;
    }
  }
}

/**
 * Replace the source stored under name.
 * 
 * @ignore
 */
function set_source(drawings, name, source) {
  return $list.map(
    drawings,
    (d) => {
      let $ = d[0] === name;
      if ($) {
        return [name, source];
      } else {
        return d;
      }
    },
  );
}

export function update(model, msg) {
  if (msg instanceof SetCode) {
    let text = msg[0];
    $data.save_code(model.selected, text);
    return rerun(
      new Model(
        text,
        model.code_open,
        set_source(model.drawings, model.selected, text),
        model.selected,
        model.paths,
        model.shape_slider,
        model.speed,
        model.error,
      ),
    );
  } else if (msg instanceof SetShape) {
    let text = msg[0];
    let $ = $int.parse(text);
    if ($ instanceof Ok) {
      let n = $[0];
      return rerun(
        new Model(
          model.source,
          model.code_open,
          model.drawings,
          model.selected,
          model.paths,
          n,
          model.speed,
          model.error,
        ),
      );
    } else {
      return [model, $effect.none()];
    }
  } else if (msg instanceof SetSpeed) {
    let text = msg[0];
    let speed = parse_number(text, model.speed);
    return [
      new Model(
        model.source,
        model.code_open,
        model.drawings,
        model.selected,
        model.paths,
        model.shape_slider,
        speed,
        model.error,
      ),
      $effect.from((_) => { return $render.set_speed(speed); }),
    ];
  } else if (msg instanceof Replay) {
    return [model, $effect.from((_) => { return $render.reset_clock(); })];
  } else if (msg instanceof SelectDrawing) {
    let choice = msg[0];
    if (choice === "__new__") {
      let name = fresh_name(model.drawings, 1);
      let drawings = $data.add_drawing(model.drawings, name, default_code);
      $data.save_selected(name);
      return [
        new Model(
          model.source,
          model.code_open,
          drawings,
          name,
          model.paths,
          model.shape_slider,
          model.speed,
          model.error,
        ),
        show_source(default_code),
      ];
    } else {
      let name$1 = msg[0];
      let $ = $list.key_find(model.drawings, name$1);
      if ($ instanceof Ok) {
        let source = $[0];
        $data.save_selected(name$1);
        return [
          new Model(
            model.source,
            model.code_open,
            model.drawings,
            name$1,
            model.paths,
            model.shape_slider,
            model.speed,
            model.error,
          ),
          show_source(source),
        ];
      } else {
        return [model, $effect.none()];
      }
    }
  } else if (msg instanceof ToggleCode) {
    return [
      new Model(
        model.source,
        !model.code_open,
        model.drawings,
        model.selected,
        model.paths,
        model.shape_slider,
        model.speed,
        model.error,
      ),
      $effect.none(),
    ];
  } else {
    let $ = run_source(model.shape_slider, model.source);
    if ($ instanceof Ok) {
      let paths = $[0];
      if (!isEqual(paths, model.paths)) {
        return [
          new Model(
            model.source,
            model.code_open,
            model.drawings,
            model.selected,
            paths,
            model.shape_slider,
            model.speed,
            model.error,
          ),
          animate(paths, false),
        ];
      } else {
        return [model, $effect.none()];
      }
    } else {
      return [model, $effect.none()];
    }
  }
}

function view_error(model) {
  let $ = model.error;
  if ($ === "") {
    return $element.none();
  } else {
    let msg = $;
    return $html.pre(
      listPrepend($attr.class$("output error-overlay"), $List$Empty$const),
      listPrepend($html.text(msg), $List$Empty$const),
    );
  }
}

function view_drawing_select(model) {
  let options = $list.map(
    model.drawings,
    (d) => {
      return $html.option(
        listPrepend(
          $attr.value(d[0]),
          listPrepend(
            $attr.selected(d[0] === model.selected),
            $List$Empty$const,
          ),
        ),
        d[0],
      );
    },
  );
  return $html.select(
    listPrepend(
      $attr.class$("drawing-select"),
      listPrepend(
        $attr.attribute("data-test-id", "drawing-select"),
        listPrepend(
          $event.on_change((var0) => { return new SelectDrawing(var0); }),
          $List$Empty$const,
        ),
      ),
    ),
    $list.append(
      options,
      listPrepend(
        $html.option(
          listPrepend($attr.value(new_option), $List$Empty$const),
          "+ new drawing",
        ),
        $List$Empty$const,
      ),
    ),
  );
}

function view_controls(model) {
  return $html.div(
    listPrepend($attr.class$("controls"), $List$Empty$const),
    listPrepend(
      view_drawing_select(model),
      listPrepend(
        $html.label(
          listPrepend($attr.class$("control"), $List$Empty$const),
          listPrepend(
            $html.span(
              $List$Empty$const,
              listPrepend(
                $html.text("shape " + $int.to_string(model.shape_slider)),
                $List$Empty$const,
              ),
            ),
            listPrepend(
              $html.input(
                listPrepend(
                  $attr.type_("range"),
                  listPrepend(
                    $attr.min("0"),
                    listPrepend(
                      $attr.max("100"),
                      listPrepend(
                        $attr.step("1"),
                        listPrepend(
                          $attr.value($int.to_string(model.shape_slider)),
                          listPrepend(
                            $event.on_input(
                              (var0) => { return new SetShape(var0); },
                            ),
                            listPrepend(
                              $attr.attribute("data-test-id", "shape-slider"),
                              $List$Empty$const,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              $List$Empty$const,
            ),
          ),
        ),
        listPrepend(
          $html.label(
            listPrepend($attr.class$("control"), $List$Empty$const),
            listPrepend(
              $html.span(
                $List$Empty$const,
                listPrepend(
                  $html.text(("speed " + $float.to_string(model.speed)) + "×"),
                  $List$Empty$const,
                ),
              ),
              listPrepend(
                $html.input(
                  listPrepend(
                    $attr.type_("range"),
                    listPrepend(
                      $attr.min("-2"),
                      listPrepend(
                        $attr.max("4"),
                        listPrepend(
                          $attr.step("0.25"),
                          listPrepend(
                            $attr.value($float.to_string(model.speed)),
                            listPrepend(
                              $event.on_input(
                                (var0) => { return new SetSpeed(var0); },
                              ),
                              listPrepend(
                                $attr.attribute("data-test-id", "speed-slider"),
                                $List$Empty$const,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                $List$Empty$const,
              ),
            ),
          ),
          listPrepend(
            $html.button(
              listPrepend(
                $attr.class$("icon-btn"),
                listPrepend(
                  $attr.attribute("title", "Replay"),
                  listPrepend(
                    $event.on_click(Msg$Replay$const),
                    $List$Empty$const,
                  ),
                ),
              ),
              listPrepend($html.text("↺"), $List$Empty$const),
            ),
            $List$Empty$const,
          ),
        ),
      ),
    ),
  );
}

function view_reveal_code(model) {
  let $ = model.code_open;
  if ($) {
    return $element.none();
  } else {
    return $html.button(
      listPrepend(
        $attr.class$("icon-btn reveal-code"),
        listPrepend(
          $attr.attribute("title", "Show code"),
          listPrepend($event.on_click(Msg$ToggleCode$const), $List$Empty$const),
        ),
      ),
      listPrepend($html.text("⟩"), $List$Empty$const),
    );
  }
}

function view_anim(model) {
  return $html.div(
    listPrepend($attr.class$("canvas-area"), $List$Empty$const),
    listPrepend(
      view_reveal_code(model),
      listPrepend(
        view_controls(model),
        listPrepend(
          $html.canvas(
            listPrepend(
              $attr.id("animation-canvas"),
              listPrepend($attr.class$("canvas"), $List$Empty$const),
            ),
          ),
          listPrepend(
            $html.p(
              listPrepend($attr.class$("canvas-hint"), $List$Empty$const),
              listPrepend(
                $html.text("Drag to rotate, double-click to reset"),
                $List$Empty$const,
              ),
            ),
            listPrepend(view_error(model), $List$Empty$const),
          ),
        ),
      ),
    ),
  );
}

export function view(model) {
  let _block;
  let $ = model.code_open;
  if ($) {
    _block = "app";
  } else {
    _block = "app code-hidden";
  }
  let app_class = _block;
  return $html.div(
    listPrepend($attr.class$(app_class), $List$Empty$const),
    listPrepend(
      $html.div(
        listPrepend($attr.class$("code-col"), $List$Empty$const),
        listPrepend($editor.view_panel(Msg$ToggleCode$const), $List$Empty$const),
      ),
      listPrepend(view_anim(model), $List$Empty$const),
    ),
  );
}

export function main() {
  let app = $lustre.application(init, update, view);
  let $ = $lustre.start(app, "#app", undefined);
  if (!($ instanceof Ok)) {
    throw makeError(
      "let_assert",
      FILEPATH,
      "app",
      389,
      "main",
      "Pattern match failed, no pattern matched the value.",
      {
        value: $,
        start: 12943,
        end: 12992,
        pattern_start: 12954,
        pattern_end: 12959
      }
    )
  }
  return undefined;
}
