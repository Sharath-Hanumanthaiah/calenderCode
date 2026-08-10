# Task Calendar

Calendar-only task app modeled on the SPIDER `/tasks` calendar.

## Features

- Month calendar view at `/task`
- Create / update / delete tasks
- Recurring tasks (daily / weekly / monthly)
- Occurrence vs series update/delete for recurring tasks
- Status and priority summary cards

## Run

```bash
npm install
npm run dev
```

- UI: http://localhost:5173/task
- API: http://localhost:3001/api/v1/tasks

Tasks persist in `server/data/tasks.json`.


Task Assignment and Management
Users can create tasks as well as schedule tasks in advance. User can update existing task or delete task. Creating recurring task is possible and updating or deleting recurring task is possible with option of full series or current occurrence.
Acceptance Criteria

Acceptance criteria are simple checks that explain when this task should be considered done.
User can create a task by manually entering title, description, start date, due date, and priority and remarks.
Start date is always before the end date.
User can update and delete the task

