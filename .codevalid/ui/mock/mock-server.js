import { authSession, emptyEvents } from "./mock-data.js";

function json(route, status, body) {
  return route.fulfill({
    status,
    contentType: "application/json",
    body: JSON.stringify(body),
  });
}

function clone(value) {
  return JSON.parse(JSON.stringify(value));
}

function buildOccurrenceSeries(body, count) {
  const total = Math.max(2, Number(count || 2));
  const baseStart = new Date(body.start_date || body.due_date);
  const baseDue = new Date(body.due_date || body.start_date || body.start_date);

  return Array.from({ length: total }, (_, index) => {
    const startDate = new Date(baseStart);
    const dueDate = new Date(baseDue);
    startDate.setDate(startDate.getDate() + index);
    dueDate.setDate(dueDate.getDate() + index);
    return {
      id: `task-rec-generated-${index + 1}`,
      ...body,
      task_title: body.task_title,
      start_date: startDate.toISOString().slice(0, 10),
      due_date: dueDate.toISOString().slice(0, 10),
      recurrence_group_id: "series-generated-1",
    };
  });
}

export async function setupMockRoutes(page, options = {}) {
  let tasksState = clone(options.tasks ?? emptyEvents);
  const session = options.session ?? authSession;

  await page.route("**/api/auth/signin", async (route) =>
    json(route, 200, session)
  );
  await page.route("**/api/auth/signup", async (route) =>
    json(route, 201, session)
  );
  await page.route("**/api/events", async (route) =>
    json(route, 200, options.events ?? emptyEvents)
  );
  await page.route("**/api/v1/tasks", async (route) => {
    const method = route.request().method();
    if (method === "GET") {
      return json(route, 200, tasksState);
    }
    if (method === "POST") {
      const body = route.request().postDataJSON();
      const hasRecurrence = body?.recurrence?.enabled;
      if (hasRecurrence) {
        const created = buildOccurrenceSeries(body, body.recurrence.occurrenceCount ?? 2);
        tasksState = [...tasksState, ...created];
        return json(route, 201, created[0]);
      }
      const created = {
        id: `task-created-${tasksState.length + 1}`,
        recurrence_group_id: null,
        ...body,
      };
      tasksState = [...tasksState, created];
      return json(route, 201, created);
    }
    return route.fallback();
  });
  await page.route("**/api/v1/tasks/*", async (route) => {
    const method = route.request().method();
    const taskId = route.request().url().split("/").pop();
    if (method === "PUT" || method === "PATCH") {
      const body = route.request().postDataJSON();
      const current = tasksState.find((task) => task.id === taskId);
      const applyMode = body?.recurringAction ?? body?.applyTo ?? "single";
      if (current?.recurrence_group_id && applyMode === "series") {
        tasksState = tasksState.map((task) =>
          task.recurrence_group_id === current.recurrence_group_id
            ? { ...task, ...body }
            : task
        );
      } else {
        tasksState = tasksState.map((task) =>
          task.id === taskId ? { ...task, ...body } : task
        );
      }
      const updated = tasksState.find((task) => task.id === taskId) ?? current ?? body;
      return json(route, 200, updated);
    }
    if (method === "DELETE") {
      const bodyText = route.request().postData() || "{}";
      const body = JSON.parse(bodyText || "{}");
      const current = tasksState.find((task) => task.id === taskId);
      const applyMode = body?.recurringAction ?? body?.applyTo ?? "single";
      if (current?.recurrence_group_id && applyMode === "series") {
        tasksState = tasksState.filter(
          (task) => task.recurrence_group_id !== current.recurrence_group_id
        );
      } else {
        tasksState = tasksState.filter((task) => task.id !== taskId);
      }
      return json(route, 200, { success: true });
    }
    return route.fallback();
  });
}

export { json };
