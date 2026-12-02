//// The library of saved drawings. A drawing is a name and the source of its draw
//// function.

import gleam/dynamic/decode
import gleam/json
import gleam/list

// ── The library ───────────────────────────────────────────────────────────────

/// localStorage key holding the JSON list of drawing names, in menu order.
/// Each drawing's code is stored under its own name. Generated names look like
/// "drawing 3", so they can't collide with this key.
pub const names_key = "animator:drawing-names"

/// Load the library: saved drawings first, in their saved order, then any
/// default not saved yet. A drawing's saved code always wins; its default is
/// used only when nothing is saved under its name. Anything that came from a
/// default is written back, so afterwards every drawing's code is stored.
/// Saved code is never overwritten here.
pub fn load_library(
  defaults: List(#(String, String)),
) -> List(#(String, String)) {
  let saved_names = case storage_get(names_key) {
    Ok(text) ->
      json.parse(text, decode.list(decode.string))
      |> result_or([])
    Error(_) -> []
  }
  let names =
    list.append(
      saved_names,
      list.filter_map(defaults, fn(d) {
        case list.contains(saved_names, d.0) {
          True -> Error(Nil)
          False -> Ok(d.0)
        }
      }),
    )
    |> list.unique
  let drawings =
    list.filter_map(names, fn(name) {
      case storage_get(name) {
        Ok(code) -> Ok(#(name, code))
        Error(_) ->
          case list.key_find(defaults, name) {
            Ok(code) -> {
              save_code(name, code)
              Ok(#(name, code))
            }
            // A listed name whose code is gone and has no default: drop it.
            Error(_) -> Error(Nil)
          }
      }
    })
  save_names(drawings)
  drawings
}

/// localStorage key holding the name of the drawing that was last open.
pub const selected_key = "animator:selected-drawing"

/// Load the library (see load_library), falling back to a single drawing
/// called fallback_name with fallback_code if it would otherwise be empty, and
/// pick the drawing to open: the one open last time, if it still exists,
/// otherwise the first. Returns #(library, open drawing's name).
pub fn restore(
  defaults: List(#(String, String)),
  fallback_name: String,
  fallback_code: String,
) -> #(List(#(String, String)), String) {
  let library = case load_library(defaults) {
    [] -> add_drawing([], fallback_name, fallback_code)
    library -> library
  }
  let assert [#(first, _), ..] = library
  let selected = case storage_get(selected_key) {
    Ok(name) ->
      case list.key_find(library, name) {
        Ok(_) -> name
        Error(_) -> first
      }
    Error(_) -> first
  }
  save_selected(selected)
  #(library, selected)
}

/// Save one drawing's code, exactly as given, under its name.
pub fn save_code(name: String, code: String) -> Nil {
  storage_set(name, code)
}

/// Remember which drawing is open, so a reload reopens it.
pub fn save_selected(name: String) -> Nil {
  storage_set(selected_key, name)
}

/// Add a drawing to the end of the library and store its code and the new
/// name list. Returns the new library.
pub fn add_drawing(
  library: List(#(String, String)),
  name: String,
  code: String,
) -> List(#(String, String)) {
  let library = list.append(library, [#(name, code)])
  save_code(name, code)
  save_names(library)
  library
}

/// Save the drawing names, in menu order.
pub fn save_names(drawings: List(#(String, String))) -> Nil {
  storage_set(
    names_key,
    json.array(list.map(drawings, fn(d) { d.0 }), json.string) |> json.to_string,
  )
}

fn result_or(r: Result(a, e), default: a) -> a {
  case r {
    Ok(v) -> v
    Error(_) -> default
  }
}

// ── localStorage (data_ffi.mjs) ───────────────────────────────────────────────

/// The string stored in localStorage under key, or an Error if there isn't one.
@external(javascript, "./data_ffi.mjs", "storageGet")
pub fn storage_get(key: String) -> Result(String, Nil)

/// Store value in localStorage under key, replacing anything already there. If that
/// isn't possible, this logs the reason to the browser console.
@external(javascript, "./data_ffi.mjs", "storageSet")
pub fn storage_set(key: String, value: String) -> Nil

// ── The new-drawing prompt (data_ffi.mjs) ─────────────────────────────────────

/// Prompt the user to name a new drawing; "" (empty string) means they
/// cancelled or left it blank.
@external(javascript, "./data_ffi.mjs", "promptDrawingName")
pub fn prompt_drawing_name() -> String
