// The browser features behind data.gleam.

import { Result$Ok, Result$Error } from "./gleam.mjs";

// The page's localStorage, or null where there isn't a working one.
//
// Node (which runs `gleam test`) puts its own localStorage getter on globalThis.
// Merely reading it prints a "--localstorage-file was provided without a valid
// path" warning when Node was started with that flag but no path, and the object
// it returns has no methods anyway. So under Node, look at the property's
// descriptor (which doesn't run the getter) and skip Node's built-in getter.
// Browsers define localStorage on Window.prototype, not on globalThis itself,
// so they are unaffected.
function storage() {
  try {
    const own = Object.getOwnPropertyDescriptor(globalThis, "localStorage");
    const isNode = typeof process !== "undefined" && process.versions?.node;
    if (isNode && (!own || own.get)) return null;
    const s = globalThis.localStorage;
    return s && typeof s.getItem === "function" && typeof s.setItem === "function" ? s : null;
  } catch {
    return null;
  }
}

// localStorage can throw: when the browser blocks it for this site, or (on a
// write) when the site is out of space.
export function storageGet(key) {
  try {
    const s = storage();
    if (s === null) return Result$Error(undefined);
    const value = s.getItem(key);
    return value === null ? Result$Error(undefined) : Result$Ok(value);
  } catch {
    return Result$Error(undefined);
  }
}

export function storageSet(key, value) {
  try {
    const s = storage();
    if (s === null) return; // No storage here (e.g. tests): nothing to save to.
    s.setItem(key, value);
  } catch (error) {
    console.error(`Couldn't save: ${error.message}`);
  }
}

// Ask the user to name a new drawing; "" (empty string) means they cancelled.
export function promptDrawingName() {
  const name = window.prompt("Name for the new drawing:");
  return name === null ? "" : name;
}
