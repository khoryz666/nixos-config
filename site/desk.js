// desk: the small desktop on the home page.
//
// INTENT
// - It lets a visitor try the laptop: press a key, see what it opens.
// - The line of keys under the screen is this page's own control. The laptop has
//   no such line, so it stands apart from the screen. Every key it shows works,
//   and no key works that it does not show.
// - niri/config.kdl decides the Win keys. When one changes there, change LINE
//   here. A few keys are left out to keep the demo short.
// - Browsers and the visitor's own desktop take the Win key, so letters work alone
//   here, and Win itself is clicked. The page says so under the demo.
// - What each screen looks like is in index.html, under data-screen. This file only
//   decides which one is shown, which row is lit, and what the line says.
"use strict";

const LINE = {
  desk: [["Win", "Open"], ["T", "Terminal"], ["E", "Files"], ["X", "Settings"], ["S", "Save"], ["/", "Keys"]],
  term: [["Win", "Open"], ["Q", "Close"], ["/", "Keys"]],
  files: [["Up Down", "Move"], ["Win", "Open"], ["Q", "Close"], ["/", "Keys"]],
  open: [["Up Down", "Move"], ["Enter", "Choose"], ["Esc", "Close"]],
  settings: [["Up Down", "Move"], ["Esc", "Close"]],
  save: [["Tab", "Next"], ["Enter", "Choose"], ["Esc", "Close"]],
  keys: [["Esc", "Close"]],
};
// Where a key leads. Q and Esc always lead back to the desktop.
const GO = { Win: "open", T: "term", E: "files", X: "settings", S: "save", "/": "keys", Q: "desk", Esc: "desk" };
const NAMES = { ArrowUp: "Up", ArrowDown: "Down", Escape: "Esc" };

const screen = document.querySelector(".screen");
const line = document.querySelector(".dock > div");
const state = document.querySelector(".state");
let at = "desk"; // the screen shown, a key of LINE
let row = 0; // the lit row on it

const rows = () => [...screen.querySelectorAll(`[data-screen="${at}"] :is(.row, .choice)`)];

function draw(pressed) {
  for (const el of screen.querySelectorAll("[data-screen]")) el.hidden = el.dataset.screen !== at;
  rows().forEach((el, n) => el.classList.toggle("lit", n === row));
  // Sand coloured keys are the ones held with Win on the laptop: single letters
  // and Win itself, on any screen that offers Win.
  const win = LINE[at].some(([keys]) => keys === "Win");
  line.replaceChildren(...LINE[at].map(([keys, does]) => {
    const button = document.createElement("button");
    for (const key of keys.split(" ")) {
      const cap = document.createElement("kbd");
      cap.className = "big" + (win && (key.length === 1 || key === "Win") ? " win" : "") + (key === pressed ? " hit" : "");
      cap.textContent = key;
      button.append(cap);
    }
    const label = document.createElement("span");
    label.textContent = does;
    button.append(label);
    // A tap on "Up Down" means Down.
    button.onclick = () => press(keys.split(" ").pop());
    return button;
  }));
}

// Does what the key does. False when the line does not show it.
function press(key) {
  if (!LINE[at].some(([keys]) => keys.split(" ").includes(key))) return false;
  const count = rows().length;
  if (key === "Down" || key === "Tab") row = (row + 1) % count;
  else if (key === "Up") row = (row + count - 1) % count;
  else if (key === "Enter") {
    if (at === "save") {
      const saved = row === 0; // the other choice is Try until restart
      state.classList.toggle("saved", saved);
      state.textContent = saved ? "Saved" : "1 unsaved";
    }
    at = rows()[row].dataset.to || "desk";
    row = 0;
  } else {
    at = GO[key];
    row = 0;
  }
  draw(key);
  setTimeout(() => line.querySelector(".hit")?.classList.remove("hit"), 160);
  line.focus({ preventScroll: true }); // the pressed button was just replaced
  screen.scrollIntoView({ block: "nearest" });
  return true;
}

document.addEventListener("keydown", (event) => {
  if (event.ctrlKey || event.altKey || event.metaKey) return;
  if (event.shiftKey && event.key === "Tab") return; // always a way out
  // Leave the rest of the page alone: links open with Enter, and nothing is taken
  // once the demo has scrolled away.
  if (event.target.closest("a")) return;
  const box = screen.getBoundingClientRect();
  if (box.bottom < 0 || box.top > innerHeight) return;
  const key = NAMES[event.key] || (event.key.length === 1 ? event.key.toUpperCase() : event.key);
  if (press(key)) event.preventDefault();
});

draw();
