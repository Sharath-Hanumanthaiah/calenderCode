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
