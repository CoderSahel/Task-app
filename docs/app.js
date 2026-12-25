// Every button here calls the live server. The list shown is always the server's answer.
"use strict";

const API = "https://task-app-api-sahel.onrender.com";
const STORE = "task-app-demo";
const $ = (id) => document.getElementById(id);

let login = {};
try { login = JSON.parse(localStorage.getItem(STORE)) ?? {}; } catch { /* Start with a new account. */ }
login = { account: login.account, token: login.token };

function keep() {
  try { localStorage.setItem(STORE, JSON.stringify(login)); } catch { /* Lasts until the page closes. */ }
}

class ServerError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

async function request(method, path, body, token) {
  const headers = {};
  if (body) headers["Content-Type"] = "application/json";
  if (token) headers["x-auth-token"] = token;
  const response = await fetch(API + path, { method, headers, body: body && JSON.stringify(body) });
  const data = await response.json().catch(() => null);
  if (!response.ok) throw new ServerError(response.status, data?.error ?? `Error ${response.status}`);
  return data;
}

// The visitor gets a test account, so no personal details are needed.
async function logIn() {
  login.account ??= {
    name: "Website visitor",
    email: `visitor-${crypto.randomUUID()}@example.com`,
    password: crypto.randomUUID(),
  };
  const { email, password } = login.account;
  const send = () => request("POST", "/auth/login", { email, password });
  try {
    login.token = (await send()).token;
  } catch (error) {
    if (error.status !== 400) throw error;
    // New visitor, or the demo server was wiped.
    await request("POST", "/auth/signup", login.account);
    login.token = (await send()).token;
  }
  keep();
}

async function call(method, path, body) {
  if (!login.token) await logIn();
  try {
    return await request(method, path, body, login.token);
  } catch (error) {
    if (error.status !== 401) throw error;
    await logIn();
    return request(method, path, body, login.token);
  }
}

function button(text, label, action) {
  const element = document.createElement("button");
  element.type = "button";
  element.className = "small";
  element.textContent = text;
  element.setAttribute("aria-label", label);
  element.addEventListener("click", action);
  return element;
}

function show(tasks) {
  $("tasks").replaceChildren(...tasks.map((task) => {
    const row = document.createElement("li");
    row.style.background = `#${task.hexColor}`;
    const title = document.createElement("strong");
    title.textContent = task.title;
    const time = document.createElement("span");
    time.textContent = `Saved ${new Date(task.updatedAt).toLocaleString()}`;
    const actions = document.createElement("div");
    actions.append(
      button("Rename", `Rename ${task.title}`, () => {
        const title = prompt("New title", task.title)?.trim();
        if (!title) return;
        const { id, description, hexColor, dueAt, createdAt } = task;
        run("Renamed on the server.", () => call("POST", "/tasks/sync", [{
          id, title: title.slice(0, 200), description, hexColor, dueAt, createdAt,
          updatedAt: new Date().toISOString(),
        }]));
      }),
      button("Delete", `Delete ${task.title}`, () =>
        run("Deleted from the server.", () => call("DELETE", "/tasks", { taskId: task.id }))),
    );
    row.append(title, time, actions);
    return row;
  }));
  if (!tasks.length) {
    const row = document.createElement("li");
    row.className = "empty";
    row.textContent = "No tasks on the server yet.";
    $("tasks").append(row);
  }
  $("account").hidden = false;
  $("email").textContent = login.account.email;
  $("password").textContent = login.account.password;
}

async function run(done, action) {
  $("controls").disabled = true;
  $("status").textContent = "Talking to the server…";
  const slow = setTimeout(() => {
    $("status").textContent = "The free server is waking up. This can take a minute or two.";
  }, 4000);
  let worked = false;
  try {
    await action?.();
    show(await call("GET", "/tasks"));
    $("status").textContent = done;
    worked = true;
  } catch (error) {
    $("status").textContent = error instanceof ServerError
      ? `The server answered: ${error.message}`
      : "Can't reach the server. Please try again.";
  }
  clearTimeout(slow);
  $("controls").disabled = false;
  $("title").focus({ preventScroll: true });
  return worked;
}

$("add").addEventListener("submit", async (event) => {
  event.preventDefault();
  const title = $("title").value.trim();
  if (!title) return;
  const hexColor = new FormData(event.target).get("color");
  const saved = await run("Saved on the server.",
    () => call("POST", "/tasks", { title, description: "", hexColor }));
  if (saved) $("title").value = "";
});

$("status").textContent = "Add a task to save it on the live server.";
if (login.account) run("These are your tasks on the server.");
