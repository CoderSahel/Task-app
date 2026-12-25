"use strict";

const $ = (id) => document.getElementById(id);
const STORE = "task-app-demo";

function load() {
  try { return JSON.parse(localStorage.getItem(STORE)) ?? {}; } catch { return {}; }
}
function save(store) {
  try { localStorage.setItem(STORE, JSON.stringify(store)); } catch { /* Works until the page closes. */ }
}

const demo = createStore(load(), save);
let running = false;
let again = false;

function button(text, label, action) {
  const element = document.createElement("button");
  element.type = "button";
  element.className = "small";
  element.textContent = text;
  element.setAttribute("aria-label", label);
  element.addEventListener("click", action);
  return element;
}

function item(task, onPhone) {
  const row = document.createElement("li");
  row.style.background = `#${task.hexColor}`;
  const title = document.createElement("strong");
  title.textContent = task.title;
  row.append(title);
  const state = document.createElement("span");
  if (onPhone) {
    state.textContent = task.synced ? "Synced" : "Not synced yet";
    const actions = document.createElement("div");
    actions.append(
      button("Rename", `Rename ${task.title}`, () => {
        const title = prompt("New title", task.title)?.trim();
        if (title) { demo.rename(task.id, title.slice(0, 200)); sync(); }
      }),
      button("Delete", `Delete ${task.title}`, () => {
        demo.remove(task.id);
        $("title").focus();
        sync();
      }),
    );
    row.append(state, actions);
  } else {
    state.textContent = `Last changed ${new Date(task.updatedAt).toLocaleString()}`;
    row.append(state);
  }
  return row;
}

function fill(list, tasks, onPhone, empty) {
  list.replaceChildren(...tasks.map((task) => item(task, onPhone)));
  if (!tasks.length) {
    const row = document.createElement("li");
    row.className = "empty";
    row.textContent = empty;
    list.append(row);
  }
}

function show(message) {
  if (message) $("status").textContent = message;
  const { store } = demo;
  fill($("phone"), store.tasks.filter((task) => !task.deleted), true, "No tasks yet.");
  fill($("server"), store.server ?? [], false,
    store.server ? "The server has no tasks for you." : "Add a task to connect to the server.");
  $("account").hidden = !store.token;
  if (store.token) {
    $("email").textContent = store.account.email;
    $("password").textContent = store.account.password;
  }
}

async function sync() {
  if ($("offline").checked) {
    const count = demo.waiting();
    show(count
      ? `Offline. Changes waiting in this browser: ${count}.`
      : "Offline. Changes will wait in this browser.");
    return;
  }
  if (running) { again = true; show(); return; }
  running = true;
  $("again").disabled = true;
  show("Talking to the server…");
  const slow = setTimeout(() => show("The free server is waking up. This can take a minute or two."), 4000);
  let message;
  try {
    do {
      again = false;
      await demo.sync();
    } while (again && !$("offline").checked);
    message = `Synced with the live server at ${new Date().toLocaleTimeString()}.`;
  } catch (error) {
    message = error instanceof ServerError
      ? `Not synced. The server answered: ${error.message}`
      : "Can't reach the server. Changes are saved in this browser.";
  }
  clearTimeout(slow);
  running = false;
  $("again").disabled = false;
  show(message);
  if (again || $("offline").checked) sync();
}

$("add").addEventListener("submit", (event) => {
  event.preventDefault();
  const title = $("title").value.trim();
  if (!title) return;
  demo.add(title, new FormData(event.target).get("color"));
  $("title").value = "";
  $("title").focus();
  sync();
});
$("offline").addEventListener("change", sync);
$("again").addEventListener("click", sync);
window.addEventListener("online", () => { if (demo.store.account) sync(); });

show("Add a task to start. It is saved here first, then sent to the live server.");
if (demo.store.account) sync();
