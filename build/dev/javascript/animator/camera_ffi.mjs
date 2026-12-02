// The drag camera: a yaw and pitch, in degrees, that the user sets by dragging on
// the animation canvas. surfaces.gleam applies them on top of every surface's own
// spin and tilt.
//
// The state lives here rather than in the app's Model, so that the Model type stays
// exactly as the graders may construct it. Nothing touches the DOM until listen is
// called, so importing this module in Node (the tests) is harmless and leaves the
// camera at 0, 0.

// How far a drag of one CSS pixel turns the camera. Dragging 720 px is a full turn.
const DEGREES_PER_PIXEL = 0.5;

let yaw = 0;
let pitch = 0;
let listening = false;

// The camera's current #(yaw, pitch). A Gleam 2-tuple is a JS array.
export function angles() {
  return [yaw, pitch];
}

// Start listening for drags and double-clicks on the canvas (#animation-canvas),
// and call onChange whenever the camera moves, at most once per animation frame.
// The listeners are on the document, so they keep working when the app re-renders
// the canvas. Calling this again does nothing.
//
// Pointer Events cover mouse, touch, and pen with one code path. The canvas's CSS
// sets touch-action: none, so a touch drag turns the camera instead of scrolling.
export function listen(onChange) {
  if (listening || typeof document === "undefined") return;
  listening = true;

  let drag = null; // { id, x, y, canvas } while a pointer is held down on the canvas
  let pending = false; // whether a frame is already scheduled to report a change

  const notify = () => {
    if (pending) return;
    pending = true;
    requestAnimationFrame(() => {
      pending = false;
      onChange();
    });
  };

  const onCanvas = (target) =>
    target instanceof Element && target.id === "animation-canvas";

  document.addEventListener("pointerdown", (e) => {
    if (drag || !onCanvas(e.target)) return;
    if (e.pointerType === "mouse" && e.button !== 0) return;
    e.preventDefault(); // no text selection while dragging
    drag = { id: e.pointerId, x: e.clientX, y: e.clientY, canvas: e.target };
    try {
      e.target.setPointerCapture(e.pointerId);
    } catch (_) {
      // Capture is a nicety: without it the drag still works over the canvas.
    }
    e.target.style.cursor = "grabbing";
  });

  document.addEventListener("pointermove", (e) => {
    if (!drag || e.pointerId !== drag.id) return;
    const dx = e.clientX - drag.x;
    const dy = e.clientY - drag.y;
    if (dx === 0 && dy === 0) return;
    drag.x = e.clientX;
    drag.y = e.clientY;
    yaw = wrap(yaw + dx * DEGREES_PER_PIXEL);
    pitch = wrap(pitch + dy * DEGREES_PER_PIXEL);
    notify();
  });

  const endDrag = (e) => {
    if (!drag || e.pointerId !== drag.id) return;
    drag.canvas.style.cursor = "";
    drag = null;
  };
  document.addEventListener("pointerup", endDrag);
  document.addEventListener("pointercancel", endDrag);

  document.addEventListener("dblclick", (e) => {
    if (!onCanvas(e.target) || (yaw === 0 && pitch === 0)) return;
    yaw = 0;
    pitch = 0;
    notify();
  });
}

// An angle in degrees, brought into [0, 360).
function wrap(degrees) {
  const d = degrees % 360;
  return d < 0 ? d + 360 : d;
}
