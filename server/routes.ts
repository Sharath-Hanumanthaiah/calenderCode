import { Router } from "express";
import {
  buildRecurrenceRuleFromInput,
  expandRecurrenceOccurrences,
  validateRecurrenceInput,
  type RecurrenceInput,
} from "./taskRecurrence.js";
import {
  formatDateYmd,
  newTaskId,
  parseLocalDate,
  readTasks,
  writeTasks,
  type Task,
} from "./taskStore.js";

const DEMO_USER_ID = "demo-user";

function calendarDay(d: Date) {
  return new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime();
}

function toApiDate(value: string | Date | null | undefined): string | null {
  if (!value) return null;
  if (typeof value === "string" && /^\d{4}-\d{2}-\d{2}$/.test(value)) return value;
  const parsed = parseLocalDate(value);
  return parsed ? formatDateYmd(parsed) : null;
}

function syncCompletionFields(task: Partial<Task>, body: Record<string, unknown>) {
  const next = { ...task };

  if (Object.prototype.hasOwnProperty.call(body, "is_completed")) {
    if (body.is_completed && !task.is_completed) {
      next.completed_date = new Date().toISOString();
      next.status = "completed";
      next.is_completed = true;
    } else if (!body.is_completed && task.is_completed) {
      next.completed_date = null;
      next.is_completed = false;
      if (!next.status || next.status === "completed") next.status = "pending";
    }
  }

  if (Object.prototype.hasOwnProperty.call(body, "status")) {
    if (body.status === "completed") {
      next.is_completed = true;
      next.status = "completed";
      next.completed_date = next.completed_date ?? new Date().toISOString();
    } else if (typeof body.status === "string") {
      next.status = body.status as Task["status"];
      next.is_completed = false;
      next.completed_date = null;
    }
  }

  return next;
}

export const taskRouter = Router();

taskRouter.get("/", (_req, res) => {
  const tasks = readTasks()
    .filter((t) => t.user_id === DEMO_USER_ID)
    .sort((a, b) => (a.created_date < b.created_date ? 1 : -1));
  res.json(tasks);
});

taskRouter.get("/:id", (req, res) => {
  const task = readTasks().find(
    (t) => t.id === req.params.id && t.user_id === DEMO_USER_ID,
  );
  if (!task) return res.status(404).json({ error: "Task not found" });
  res.json(task);
});

taskRouter.post("/", (req, res) => {
  const body = req.body ?? {};
  const recurrenceRaw = body.recurrence as RecurrenceInput | undefined;

  if (!body.task_title || typeof body.task_title !== "string") {
    return res.status(400).json({ error: "task_title is required" });
  }

  const startDate = toApiDate(body.start_date);
  const dueDate = toApiDate(body.due_date);

  if (startDate && dueDate) {
    const s = parseLocalDate(startDate)!;
    const d = parseLocalDate(dueDate)!;
    if (calendarDay(d) < calendarDay(s)) {
      return res.status(400).json({ error: "Due date must be on or after the start date" });
    }
  }

  const base: Omit<Task, "id"> = {
    user_id: DEMO_USER_ID,
    task_title: body.task_title.trim(),
    task_description: body.task_description ?? null,
    start_date: startDate,
    due_date: dueDate,
    priority: body.priority || null,
    status: body.is_completed ? "completed" : body.status || "pending",
    effort: body.effort || null,
    remarks: body.remarks ?? null,
    created_date: new Date().toISOString(),
    completed_date: body.is_completed || body.status === "completed" ? new Date().toISOString() : null,
    is_completed: Boolean(body.is_completed) || body.status === "completed",
    recurrence_group_id: null,
    recurrence_index: null,
    recurrence_rule: null,
    is_recurrence_master: false,
  };

  if (recurrenceRaw !== undefined && recurrenceRaw !== null) {
    const err = validateRecurrenceInput(recurrenceRaw);
    if (err) return res.status(400).json({ error: err });
  }

  const rule = recurrenceRaw ? buildRecurrenceRuleFromInput(recurrenceRaw) : null;

  if (rule && (!startDate || !dueDate)) {
    return res
      .status(400)
      .json({ error: "Recurring tasks require both start_date and due_date" });
  }

  const tasks = readTasks();

  if (rule) {
    const groupId = newTaskId();
    const slots = expandRecurrenceOccurrences(
      parseLocalDate(startDate)!,
      parseLocalDate(dueDate)!,
      rule,
    );

    const created: Task[] = slots.map((slot, i) => ({
      ...base,
      id: newTaskId(),
      start_date: formatDateYmd(slot.start),
      due_date: formatDateYmd(slot.due),
      recurrence_group_id: groupId,
      recurrence_index: i,
      recurrence_rule: i === 0 ? rule : null,
      is_recurrence_master: i === 0,
    }));

    writeTasks([...tasks, ...created]);
    return res.status(201).json(created.length === 1 ? created[0] : created);
  }

  const task: Task = { ...base, id: newTaskId() };
  writeTasks([...tasks, task]);
  res.status(201).json(task);
});

taskRouter.put("/:id", (req, res) => {
  const scope = String(req.query.scope || "").toLowerCase();
  const body = req.body ?? {};
  const tasks = readTasks();
  const index = tasks.findIndex(
    (t) => t.id === req.params.id && t.user_id === DEMO_USER_ID,
  );

  if (index < 0) return res.status(404).json({ error: "Task not found" });

  const existing = tasks[index];
  const nextStart = Object.prototype.hasOwnProperty.call(body, "start_date")
    ? toApiDate(body.start_date)
    : existing.start_date;
  const nextDue = Object.prototype.hasOwnProperty.call(body, "due_date")
    ? toApiDate(body.due_date)
    : existing.due_date;

  if (nextStart && nextDue) {
    const s = parseLocalDate(nextStart)!;
    const d = parseLocalDate(nextDue)!;
    if (calendarDay(d) < calendarDay(s)) {
      return res.status(400).json({ error: "Due date must be on or after the start date" });
    }
  }

  const patch = syncCompletionFields(
    {
      task_title:
        body.task_title !== undefined ? String(body.task_title).trim() : existing.task_title,
      task_description:
        body.task_description !== undefined
          ? body.task_description
          : existing.task_description,
      priority: body.priority !== undefined ? body.priority || null : existing.priority,
      status: body.status !== undefined ? body.status : existing.status,
      effort: body.effort !== undefined ? body.effort || null : existing.effort,
      remarks: body.remarks !== undefined ? body.remarks : existing.remarks,
      start_date: nextStart,
      due_date: nextDue,
      is_completed: existing.is_completed,
      completed_date: existing.completed_date,
    },
    body,
  );

  if (scope === "series" && existing.recurrence_group_id) {
    const groupId = existing.recurrence_group_id;
    const startProvided = Object.prototype.hasOwnProperty.call(body, "start_date");
    const dueProvided = Object.prototype.hasOwnProperty.call(body, "due_date");

    const startDeltaMs =
      startProvided && nextStart && existing.start_date
        ? parseLocalDate(nextStart)!.getTime() - parseLocalDate(existing.start_date)!.getTime()
        : null;
    const dueDeltaMs =
      dueProvided && nextDue && existing.due_date
        ? parseLocalDate(nextDue)!.getTime() - parseLocalDate(existing.due_date)!.getTime()
        : null;

    const updatedTasks: Task[] = [];
    for (let i = 0; i < tasks.length; i++) {
      const task = tasks[i];
      if (task.user_id !== DEMO_USER_ID || task.recurrence_group_id !== groupId) continue;

      const shiftedStart =
        startDeltaMs !== null
          ? task.start_date
            ? formatDateYmd(new Date(parseLocalDate(task.start_date)!.getTime() + startDeltaMs))
            : nextStart
          : task.start_date;
      const shiftedDue =
        dueDeltaMs !== null
          ? task.due_date
            ? formatDateYmd(new Date(parseLocalDate(task.due_date)!.getTime() + dueDeltaMs))
            : nextDue
          : task.due_date;

      const updated: Task = {
        ...task,
        ...patch,
        start_date: shiftedStart,
        due_date: shiftedDue,
        recurrence_group_id: task.recurrence_group_id,
        recurrence_index: task.recurrence_index,
        recurrence_rule: task.recurrence_rule,
        is_recurrence_master: task.is_recurrence_master,
      };
      tasks[i] = updated;
      updatedTasks.push(updated);
    }

    writeTasks(tasks);
    return res.json({
      message: "Recurring series updated successfully",
      updatedCount: updatedTasks.length,
      updatedTasks,
    });
  }

  const updated: Task = {
    ...existing,
    ...patch,
    recurrence_group_id: existing.recurrence_group_id,
    recurrence_index: existing.recurrence_index,
    recurrence_rule: existing.recurrence_rule,
    is_recurrence_master: existing.is_recurrence_master,
  };
  tasks[index] = updated;
  writeTasks(tasks);
  res.json(updated);
});

taskRouter.delete("/:id", (req, res) => {
  const scope = String(req.query.scope || "").toLowerCase();
  let tasks = readTasks();
  const existing = tasks.find(
    (t) => t.id === req.params.id && t.user_id === DEMO_USER_ID,
  );

  if (!existing) return res.status(404).json({ error: "Task not found" });

  if (scope === "series" && existing.recurrence_group_id) {
    const deletedTasks = tasks.filter(
      (t) =>
        t.user_id === DEMO_USER_ID &&
        t.recurrence_group_id === existing.recurrence_group_id,
    );
    tasks = tasks.filter(
      (t) =>
        !(
          t.user_id === DEMO_USER_ID &&
          t.recurrence_group_id === existing.recurrence_group_id
        ),
    );
    writeTasks(tasks);
    return res.json({
      message: "Recurring series deleted successfully",
      deletedCount: deletedTasks.length,
      deletedTasks,
    });
  }

  if (scope === "occurrence") {
    const groupId = existing.recurrence_group_id;
    tasks = tasks.filter((t) => t.id !== existing.id);
    const deletedTask = existing;

    if (groupId) {
      const remaining = tasks
        .filter((t) => t.user_id === DEMO_USER_ID && t.recurrence_group_id === groupId)
        .sort((a, b) => String(a.start_date).localeCompare(String(b.start_date)));

      if (remaining.length === 1) {
        const only = remaining[0];
        const idx = tasks.findIndex((t) => t.id === only.id);
        tasks[idx] = {
          ...only,
          recurrence_group_id: null,
          recurrence_index: null,
          recurrence_rule: null,
          is_recurrence_master: false,
        };
      } else if (remaining.length > 1) {
        const carriedRule =
          remaining.find((t) => t.recurrence_rule)?.recurrence_rule ?? null;
        for (let i = 0; i < remaining.length; i++) {
          const idx = tasks.findIndex((t) => t.id === remaining[i].id);
          tasks[idx] = {
            ...tasks[idx],
            recurrence_rule: i === 0 ? carriedRule : null,
            is_recurrence_master: i === 0,
            recurrence_index: i,
          };
        }
      }
    }

    writeTasks(tasks);
    return res.json({ message: "Task deleted successfully", deletedTask });
  }

  if (existing.recurrence_group_id) {
    return res.status(400).json({
      error: "RECURRENCE_DELETE_SCOPE_REQUIRED",
      message:
        "This task is part of a recurring series. Pass query scope=occurrence or scope=series.",
      recurrence_group_id: existing.recurrence_group_id,
    });
  }

  tasks = tasks.filter((t) => t.id !== existing.id);
  writeTasks(tasks);
  res.json({ message: "Task deleted successfully", deletedTask: existing });
});
