//// The drag camera: a yaw and pitch, in degrees, that the user sets by dragging on
//// the animation canvas (double-clicking resets both to 0). surfaces.place
//// applies the camera on top of every surface's own spin and tilt. Plain Line
//// paths don't go through surfaces, so the camera doesn't affect them.
////
//// The state is held in camera_ffi.mjs rather than in the app's Model, so the
//// Model type stays unchanged. It starts at 0, 0, and it isn't saved: a reload
//// resets it.

/// The camera's current #(yaw, pitch), in degrees.
@external(javascript, "./camera_ffi.mjs", "angles")
pub fn angles() -> #(Float, Float)

/// Start listening for drags and double-clicks on the animation canvas. Call
/// on_change whenever the camera moves, at most once per animation frame. Only
/// the first call does anything.
@external(javascript, "./camera_ffi.mjs", "listen")
pub fn listen(on_change: fn() -> Nil) -> Nil
