// Follows the sync steps in lib/features/home/repository/task_repository.dart.
// Tasks are saved in this browser first, then sent to the live server.
"use strict";

const API = "https://task-app-api-sahel.onrender.com";

class ServerError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

// `request(method, path, token, body)` returns the server's JSON, or throws
// ServerError when it refuses and TypeError when it cannot be reached.
async function request(method, path, token, body) {
  const headers = {};
  if (body) headers["Content-Type"] = "application/json";
  if (token) headers["x-auth-token"] = token;
  const response = await fetch(API + path, {
    method, headers, body: body && JSON.stringify(body),
  });
  const data = await response.json().catch(() => null);
  if (!response.ok) throw new ServerError(response.status, data?.error ?? `Error ${response.status}`);
  return data;
}

function createStore(saved, save, send = request) {
  const store = { account: null, token: null, tasks: [], server: null, ...saved };
  const keep = () => save(store);

  function change(id, values) {
    store.tasks = store.tasks.map((task) => task.id === id
      ? { ...task, ...values, updatedAt: new Date().toISOString(), synced: false } : task);
    keep();
  }

  // The visitor gets a test account, so no personal details are needed.
  async function logIn() {
    store.account ??= {
      name: "Website visitor",
      email: `visitor-${crypto.randomUUID()}@example.com`,
      password: crypto.randomUUID(),
    };
    keep();
    const login = () => send("POST", "/auth/login", null, {
      email: store.account.email, password: store.account.password,
    });
    try {
      store.token = (await login()).token;
    } catch (error) {
      if (error.status !== 400) throw error;
      // New visitor, or the demo server was wiped: make the account and send everything again.
      await send("POST", "/auth/signup", null, store.account);
      store.token = (await login()).token;
      store.tasks = store.tasks.map((task) => ({ ...task, synced: false }));
    }
    keep();
  }

  async function sendChanges() {
    for (const task of store.tasks.filter((task) => task.deleted)) {
      try {
        await send("DELETE", "/tasks", store.token, { taskId: task.id });
      } catch (error) {
        if (error.status !== 404) throw error; // Already gone from the server.
      }
      store.tasks = store.tasks.filter((other) => other.id !== task.id);
      keep();
    }

    const waiting = store.tasks.filter((task) => !task.synced && !task.deleted);
    if (waiting.length) {
      await send("POST", "/tasks/sync", store.token,
        waiting.map(({ synced, deleted, ...task }) => task));
      const sent = new Map(waiting.map((task) => [task.id, task.updatedAt]));
      store.tasks = store.tasks.map((task) =>
        sent.get(task.id) === task.updatedAt ? { ...task, synced: true } : task);
      keep();
    }

    store.server = await send("GET", "/tasks", store.token);
    // A change made while this was running stays here for the next sync.
    const changed = store.tasks.filter((task) => !task.synced);
    const ids = new Set(changed.map((task) => task.id));
    store.tasks = [
      ...changed,
      ...store.server.filter((task) => !ids.has(task.id)).map((task) => ({
        id: task.id, title: task.title, description: task.description, hexColor: task.hexColor,
        dueAt: task.dueAt, createdAt: task.createdAt, updatedAt: task.updatedAt,
        synced: true, deleted: false,
      })),
    ].sort((a, b) => b.createdAt.localeCompare(a.createdAt));
    keep();
  }

  return {
    store,
    waiting: () => store.tasks.filter((task) => !task.synced).length,
    add(title, hexColor) {
      const now = new Date().toISOString();
      store.tasks = [{
        id: crypto.randomUUID(), title, description: "", hexColor,
        dueAt: now, createdAt: now, updatedAt: now, synced: false, deleted: false,
      }, ...store.tasks];
      keep();
    },
    rename: (id, title) => change(id, { title }),
    remove: (id) => change(id, { deleted: true }),
    async sync() {
      if (!store.token) await logIn();
      try {
        await sendChanges();
      } catch (error) {
        if (error.status !== 401) throw error;
        await logIn();
        await sendChanges();
      }
    },
  };
}

if (typeof module !== "undefined") module.exports = { createStore, request, ServerError };
