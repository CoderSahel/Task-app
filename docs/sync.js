// The sync rules of the app, rewritten from
// lib/features/home/repository/task_repository.dart for this page.
"use strict";

const OFFLINE = "offline", FAILED = "failed", EXPIRED = "expired", SYNCED = "synced";

function createDemo() {
  const phone = new Map();
  const server = new Map();
  let clock = 0;
  let nextId = 1;
  let connection = "online";

  // Every change is saved on the phone first and marked as not synced.
  function save(task, change) {
    phone.set(task.id, { ...task, ...change, updatedAt: ++clock, synced: false });
  }

  return {
    setConnection(value) { connection = value; },
    add(title, color) { save({ id: nextId++, title, color, deleted: false }); },
    rename(id, title) { save(phone.get(id), { title }); },
    remove(id) { save(phone.get(id), { deleted: true }); },

    phoneTasks: () => [...phone.values()].filter((task) => !task.deleted),
    waitingDeletes: () => [...phone.values()].filter((task) => task.deleted).length,
    serverTasks: () => [...server.values()],

    sync() {
      if (connection !== "online") return connection;
      // 1. Send deletes.
      for (const task of [...phone.values()].filter((task) => task.deleted)) {
        server.delete(task.id);
        phone.delete(task.id);
      }
      // 2. Send new and edited tasks. The id decides whether it is new.
      for (const task of [...phone.values()].filter((task) => !task.synced)) {
        const old = server.get(task.id);
        if (!old || old.updatedAt <= task.updatedAt) {
          server.set(task.id, { id: task.id, title: task.title, color: task.color, updatedAt: task.updatedAt });
        }
        phone.set(task.id, { ...task, synced: true });
      }
      // 3. Take the server's list.
      phone.clear();
      for (const task of server.values()) phone.set(task.id, { ...task, synced: true, deleted: false });
      return SYNCED;
    },
  };
}

if (typeof module !== "undefined") module.exports = { createDemo };
