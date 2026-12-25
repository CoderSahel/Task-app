# Task App

A to-do app for Android that keeps working offline, built with Flutter. Tasks are saved on the phone first and synced with [task-app-backend](https://github.com/CoderSahel/task-app-backend) when there is a connection.

**Project website:** https://codersahel.github.io/Task-app/

## What it does

- Sign up, log in and log out.
- Add, edit and delete tasks with a color, a due date and a time.
- Browse tasks by day, one week at a time.
- Work offline. Changes sync after each edit, when the app opens and when any connection comes back.
- Show whether a sync failed because of the connection, the server or an expired login.
- Keep each account's tasks separate on a shared phone.

## Screens

From an Android phone:

| Tasks for the chosen day, with the whole week on top | No connection | Adding a task with a date, a time and a color |
|---|---|---|
| <img src="docs/screens/tasks.webp" width="240" alt="Task list for Saturday 26 December with three colored tasks and their times"> | <img src="docs/screens/offline.webp" width="240" alt="The same list with a message that the server cannot be reached and a crossed-out cloud beside one task"> | <img src="docs/screens/new-task.webp" width="240" alt="Form with a title, a description, a date, a time and a color wheel"> |

## Run it

You need [Flutter](https://docs.flutter.dev/get-started/install) and an Android phone or emulator.

```bash
flutter pub get
flutter run
```

The app uses the live demo API at `https://task-app-api-sahel.onrender.com`. To use your own, pass its address. From the Android emulator, `10.0.2.2` is your computer:

```bash
flutter run --dart-define=API_URL=http://10.0.2.2:8000
```

Run the checks with `flutter analyze --no-fatal-infos` and `flutter test`. The analyzer lists notices about Flutter moving its Material widgets to a separate package.

## How it is organized

| Folder | Contents |
|---|---|
| `lib/core` | API address, HTTP client and errors, secure token storage |
| `lib/features/auth` | Sign up, login and the saved session |
| `lib/features/home` | Task screens, the phone's database and the sync |
| `docs` | The project website |

## Limits

- The demo API sleeps when idle, so the first login can take a minute or more.
- The demo API is wiped when it restarts. You then need a new account, and tasks from the old account no longer show. Don't put real information in it.
- If a task is changed on two phones, the newest change wins.
- There is no password reset and there are no reminders.
- Release builds are signed with the debug key. Add your own key before publishing the app.
