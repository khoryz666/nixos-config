// keys: the keyboard on the Keys page.
//
// INTENT
// - For the curious. Nobody has to learn this page, so it opens on one key and
//   answers one question at a time.
// - niri/config.kdl decides what a key does. When a bind changes there, change
//   DOES here. bin/ and the desktop never read this file.
// - MOST must match the list in keys.html and ESSENTIAL in
//   noctalia/plugins/desk/keys.luau.
"use strict";

// key: [what else is held with Win, what it does], most used first
const DOES = {
  Win: [["", "Open anything"]], T: [["", "Terminal"]], E: [["", "Files"]], X: [["", "Settings"]],
  S: [["", "Save the system"], ["Shift", "Save from a terminal, with the full diff"]],
  A: [["", "Control centre"]], B: [["", "Bluetooth"]], D: [["", "Focus mode"]], N: [["", "Notices"]], "/": [["", "Search every key"]],
  Q: [["", "Close the window"]], O: [["", "See everything"]],
  R: [["", "Change the width"], ["Shift", "Change the width, the other way"]],
  F: [["", "Fill the width of the screen"], ["Shift", "Fullscreen"]],
  V: [["", "Float the window"], ["Ctrl", "Clipboard"]],
  C: [["", "Center the window"], ["Shift", "Copy a colour from the screen"]], M: [["", "Fill the screen, edge to edge"]], W: [["", "Show a stack as tabs"]],
  Left: [["", "Window on the left"], ["Ctrl", "Move the window left"]],
  Right: [["", "Window on the right"], ["Ctrl", "Move the window right"]],
  Up: [["", "Window above, in a stack"], ["Ctrl", "Move the window up"]],
  Down: [["", "Window below, in a stack"], ["Ctrl", "Move the window down"]],
  H: [["", "Window on the left"]], J: [["", "Window below, in a stack"]], K: [["", "Window above, in a stack"]],
  L: [["Alt", "Lock"], ["", "Window on the right"]],
  U: [["", "Next space"], ["Ctrl", "Move the window to the next space"]],
  I: [["", "Previous space"], ["Ctrl", "Move the window to the previous space"]],
  ",": [["", "Stack the next window under this one"]], ".": [["", "Take the window out of the stack"]],
  "[": [["", "Stack to the left, or take out"]], "]": [["", "Stack to the right, or take out"]],
  "-": [["", "Narrower"]], "=": [["", "Wider"]],
};
for (let n = 1; n <= 9; n++) DOES[n] = [["", `Go to space ${n}`], ["Ctrl", `Move the window to space ${n}`]];

const MOST = "Win T E X N Left Right R Q 1 O S B V L /".split(" ");

// [key, width]. A plain string is a key of width 1.
const ROWS = [
  [["Esc", 1.4], ..."1234567890-=", ["Back", 1.6]],
  [["Tab", 1.5], ..."QWERTYUIOP[]", ["\\", 1.5]],
  [["Caps", 1.8], ..."ASDFGHJKL;'", ["Enter", 2.2]],
  [["Shift", 2.4], ..."ZXCVBNM,./", ["Shift", 2.6]],
  ["Fn", ["Ctrl", 1.2], ["Win", 1.2], ["Alt", 1.2], ["", 5], ["Alt", 1.1], ["Ctrl", 1.1], ["Left", 1.05], ["Up", 1.05], ["Down", 1.05], ["Right", 1.05]],
];

const board = document.querySelector(".board");
const does = document.querySelector(".does");

function show(key) {
  for (const el of board.querySelectorAll("button")) el.classList.toggle("at", el.textContent === key);
  does.replaceChildren(...DOES[key].map(([held, text]) => {
    const line = document.createElement("div");
    const caps = document.createElement("span");
    for (const name of new Set(["Win", held, key].filter(Boolean))) {
      const cap = document.createElement("kbd");
      cap.textContent = name;
      caps.append(cap);
    }
    line.append(caps, text);
    return line;
  }));
}

for (const keys of ROWS) {
  const line = document.createElement("div");
  for (const [key, width] of keys.map((k) => (Array.isArray(k) ? k : [k, 1]))) {
    const button = document.createElement("button");
    button.textContent = key;
    button.style.flex = `${width} 1 0`;
    if (DOES[key]) {
      button.className = MOST.includes(key) ? "has most" : "has";
      button.onclick = () => show(key);
    } else {
      button.disabled = true;
      if (key === "") button.ariaLabel = "Space";
    }
    line.append(button);
  }
  board.append(line);
}

document.addEventListener("keydown", (event) => {
  if (event.ctrlKey || event.altKey || event.metaKey) return;
  const key = event.key.startsWith("Arrow") ? event.key.slice(5) : event.key.toUpperCase();
  // Up and Down keep scrolling the page. Their keys can still be clicked.
  if (!DOES[key] || key === "Up" || key === "Down") return;
  event.preventDefault();
  show(key);
});

show("Win");
