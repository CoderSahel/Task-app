"use strict";

const $ = (id) => document.getElementById(id);
const demo = createDemo();

const MESSAGES = {
  [SYNCED]: "Synced. The phone and the server have the same list.",
  [OFFLINE]: "Can't reach the server. Changes are saved on this phone.",
  [FAILED]: "Not synced. The server had a problem. Changes are saved on this phone.",
  [EXPIRED]: "Your login has expired. The app goes back to the login page and keeps your changes.",
};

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
  row.style.background = task.color;
  const title = document.createElement("strong");
  title.textContent = task.title;
  row.append(title);
  if (onPhone) {
    const state = document.createElement("span");
    state.textContent = task.synced ? "Synced" : "Not synced yet";
    const actions = document.createElement("div");
    actions.append(
      button("Rename", `Rename ${task.title}`, () => {
        const title = prompt("New title", task.title)?.trim();
        if (title) change(() => demo.rename(task.id, title.slice(0, 200)));
      }),
      button("Delete", `Delete ${task.title}`, () => {
        change(() => demo.remove(task.id));
        $("title").focus();
      }),
    );
    row.append(state, actions);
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

function sync() {
  const result = demo.sync();
  const deletes = demo.waitingDeletes();
  $("status").textContent = MESSAGES[result] + (deletes ? ` Deletes waiting: ${deletes}.` : "");
  $("again").textContent = result === EXPIRED ? "Log in again" : "Sync now";
  fill($("phone"), demo.phoneTasks(), true, "No tasks yet.");
  fill($("server"), demo.serverTasks(), false, "Nothing here yet.");
}

function change(action) {
  action();
  sync();
}

$("add").addEventListener("submit", (event) => {
  event.preventDefault();
  const title = $("title").value.trim();
  if (!title) return;
  change(() => demo.add(title, new FormData(event.target).get("color")));
  $("title").value = "";
  $("title").focus();
});

// The app also syncs by itself when a connection comes back.
$("connection").addEventListener("change", (event) => {
  demo.setConnection(event.target.value);
  sync();
});

$("again").addEventListener("click", () => {
  if ($("connection").value === EXPIRED) {
    $("connection").value = "online";
    demo.setConnection("online");
  }
  sync();
});

demo.setConnection($("connection").value);
sync();
