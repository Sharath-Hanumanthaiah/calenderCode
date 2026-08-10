import { randomUUID } from "crypto";
import fs from "fs";
import path from "path";
import { fileURLToPath } from "url";
import type { TaskRecurrenceRule } from "./taskRecurrence.js";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const DATA_FILE = path.join(__dirname, "data", "tasks.json");

export type Task = {
  id: string;
  user_id: string;
  task_title: string;
  task_description: string | null;
  start_date: string | null;
  due_date: string | null;
  priority: "P1" | "P2" | "P3" | null;
  status: "pending" | "in_progress" | "completed";
  effort: "low" | "medium" | "high" | null;
  remarks: string | null;
  created_date: string;
  completed_date: string | null;
  is_completed: boolean;
  recurrence_group_id: string | null;
  recurrence_index: number | null;
  recurrence_rule: TaskRecurrenceRule | null;
  is_recurrence_master: boolean;
};

function ensureStore() {
  const dir = path.dirname(DATA_FILE);
  if (!fs.existsSync(dir)) fs.mkdirSync(dir, { recursive: true });
  if (!fs.existsSync(DATA_FILE)) {
    fs.writeFileSync(DATA_FILE, "[]", "utf-8");
  }
}

export function readTasks(): Task[] {
  ensureStore();
  const raw = fs.readFileSync(DATA_FILE, "utf-8");
  try {
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed) ? parsed : [];
  } catch {
    return [];
  }
}

export function writeTasks(tasks: Task[]) {
  ensureStore();
  fs.writeFileSync(DATA_FILE, JSON.stringify(tasks, null, 2), "utf-8");
}

export function formatDateYmd(date: Date): string {
  const y = date.getFullYear();
  const m = String(date.getMonth() + 1).padStart(2, "0");
  const d = String(date.getDate()).padStart(2, "0");
  return `${y}-${m}-${d}`;
}

export function parseLocalDate(value: string | Date | null | undefined): Date | null {
  if (!value) return null;
  if (value instanceof Date) return value;
  if (/^\d{4}-\d{2}-\d{2}$/.test(value)) {
    const [y, m, d] = value.split("-").map(Number);
    return new Date(y, m - 1, d);
  }
  const parsed = new Date(value);
  return Number.isNaN(parsed.getTime()) ? null : parsed;
}

export function newTaskId() {
  return randomUUID();
}
