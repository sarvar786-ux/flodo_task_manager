# Flodo Flutter Assignment — Task Management App

## Track
- **Track B (Mobile Specialist)**: Flutter + local persistence (Hive). No backend.
- **Stretch goal chosen**: **1) Debounced autocomplete search + highlight matched title text**.

## Features (Core Requirements)
- **Task model fields**: Title, Description, Due Date, Status (**To-Do / In Progress / Done**) + optional **Blocked By** (one other task).
- **Main list view**:
  - Shows all tasks
  - **Blocked tasks** render visually distinct (greyed out) until the blocking task is **Done**
  - Search by **Title** (debounced)
  - Filter by **Status**
- **Task create/edit**:
  - Create, update, delete
  - **2-second simulated delay** on create/update with non-blocking UI + loading state + Save disabled
  - **Drafts** persist if you leave the screen (back/minimize) and come back later
- **Persistence**: Tasks saved locally and survive app restarts (Hive).

## Tech Notes (Important)
- The assignment says “every task must have exactly four fields”. Internally, tasks are stored with a Hive key (an id) so we can update/delete them, but the **task data** itself remains exactly the required fields + optional `blockedByTaskId`.

## Setup (Run Locally)
1. Install Flutter (stable) and ensure `flutter doctor` is clean.
2. From this project directory:

```bash
flutter pub get
flutter run
```

## Notes for the Reviewer
- All task **creates/updates** simulate a **2-second delay** while showing a loading state and disabling the Save button (prevents double-save).
- Draft behavior is implemented for **new task creation**: if you back out or background the app mid-entry, reopening **New task** restores what you typed.

## Project Structure
- `lib/main.dart`: app entry + theme
- `lib/features/tasks/`: task list + editor screens + state
- `lib/data/`: Hive repositories (tasks + drafts)

## AI Usage Report
I used AI tooling to accelerate scaffolding and edge-case checks.
- **Most helpful prompts**:
  - “Implement Riverpod state for CRUD with async saving and loading UI”
  - “Show a Flutter widget that highlights matching search text in a string”
- **Example of bad AI output & fix**:
  - An early suggestion stored extra fields directly on the task model (like `createdAt`) which would violate the assignment. I corrected the design by storing the task id as the Hive key instead.

## Demo Video Checklist (60–90 seconds)
- Show create/edit/delete
- Show debounced search + highlighted matches
- Show blocked-by behavior (greyed out until blocker is Done)
- Mention one decision: keeping task “id” outside the task fields to match the spec.
