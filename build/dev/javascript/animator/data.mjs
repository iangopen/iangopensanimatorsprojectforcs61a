//# sourceMappingURL=data.mjs.map
import * as $json from "../gleam_json/gleam/json.mjs";
import * as $decode from "../gleam_stdlib/gleam/dynamic/decode.mjs";
import * as $list from "../gleam_stdlib/gleam/list.mjs";
import {
  storageSet as storage_set,
  storageGet as storage_get,
  promptDrawingName as prompt_drawing_name,
} from "./data_ffi.mjs";
import {
  Ok,
  Error,
  Empty as $Empty,
  List$Empty$const as $List$Empty$const,
  prepend as listPrepend,
  makeError,
} from "./gleam.mjs";

export { prompt_drawing_name, storage_get, storage_set };

const FILEPATH = "src/data.gleam";

/**
 * localStorage key holding the JSON list of drawing names, in menu order.
 * Each drawing's code is stored under its own name. Generated names look like
 * "drawing 3", so they can't collide with this key.
 */
export const names_key = "animator:drawing-names";

/**
 * localStorage key holding the name of the drawing that was last open.
 */
export const selected_key = "animator:selected-drawing";

/**
 * Save the drawing names, in menu order.
 */
export function save_names(drawings) {
  return storage_set(
    names_key,
    (() => {
      let _pipe = $json.array(
        $list.map(drawings, (d) => { return d[0]; }),
        $json.string,
      );
      return $json.to_string(_pipe);
    })(),
  );
}

/**
 * Save one drawing's code, exactly as given, under its name.
 */
export function save_code(name, code) {
  return storage_set(name, code);
}

function result_or(r, default$) {
  if (r instanceof Ok) {
    let v = r[0];
    return v;
  } else {
    return default$;
  }
}

/**
 * Load the library: saved drawings first, in their saved order, then any
 * default not saved yet. A drawing's saved code always wins; its default is
 * used only when nothing is saved under its name. Anything that came from a
 * default is written back, so afterwards every drawing's code is stored.
 * Saved code is never overwritten here.
 */
export function load_library(defaults) {
  let _block;
  let $ = storage_get(names_key);
  if ($ instanceof Ok) {
    let text = $[0];
    let _pipe = $json.parse(text, $decode.list($decode.string));
    _block = result_or(_pipe, $List$Empty$const);
  } else {
    _block = $List$Empty$const;
  }
  let saved_names = _block;
  let _block$1;
  let _pipe = $list.append(
    saved_names,
    $list.filter_map(
      defaults,
      (d) => {
        let $1 = $list.contains(saved_names, d[0]);
        if ($1) {
          return new Error(undefined);
        } else {
          return new Ok(d[0]);
        }
      },
    ),
  );
  _block$1 = $list.unique(_pipe);
  let names = _block$1;
  let drawings = $list.filter_map(
    names,
    (name) => {
      let $1 = storage_get(name);
      if ($1 instanceof Ok) {
        let code = $1[0];
        return new Ok([name, code]);
      } else {
        let $2 = $list.key_find(defaults, name);
        if ($2 instanceof Ok) {
          let code = $2[0];
          save_code(name, code);
          return new Ok([name, code]);
        } else {
          return new Error(undefined);
        }
      }
    },
  );
  save_names(drawings);
  return drawings;
}

/**
 * Remember which drawing is open, so a reload reopens it.
 */
export function save_selected(name) {
  return storage_set(selected_key, name);
}

/**
 * Add a drawing to the end of the library and store its code and the new
 * name list. Returns the new library.
 */
export function add_drawing(library, name, code) {
  let library$1 = $list.append(
    library,
    listPrepend([name, code], $List$Empty$const),
  );
  save_code(name, code);
  save_names(library$1);
  return library$1;
}

/**
 * Load the library (see load_library), falling back to a single drawing
 * called fallback_name with fallback_code if it would otherwise be empty, and
 * pick the drawing to open: the one open last time, if it still exists,
 * otherwise the first. Returns #(library, open drawing's name).
 */
export function restore(defaults, fallback_name, fallback_code) {
  let _block;
  let $ = load_library(defaults);
  if ($ instanceof $Empty) {
    _block = add_drawing($List$Empty$const, fallback_name, fallback_code);
  } else {
    _block = $;
  }
  let library = _block;
  let first;
  if (library instanceof $Empty) {
    throw makeError(
      "let_assert",
      FILEPATH,
      "data",
      75,
      "restore",
      "Pattern match failed, no pattern matched the value.",
      {
        value: library,
        start: 2645,
        end: 2683,
        pattern_start: 2656,
        pattern_end: 2673
      }
    )
  } else {
    first = library.head[0];
  }
  let _block$1;
  let $1 = storage_get(selected_key);
  if ($1 instanceof Ok) {
    let name = $1[0];
    let $2 = $list.key_find(library, name);
    if ($2 instanceof Ok) {
      _block$1 = name;
    } else {
      _block$1 = first;
    }
  } else {
    _block$1 = first;
  }
  let selected = _block$1;
  save_selected(selected);
  return [library, selected];
}
