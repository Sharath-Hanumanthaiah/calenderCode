import type { TaskRecurrenceRule } from "@/lib/taskRecurrence";

export interface TaskItem {
  id: string;
  task_title: string;
  task_description?: string | null;
  description?: string | null;
  start_date: string | null;
  due_date: string | null;
  priority?: "P1" | "P2" | "P3" | string | null;
  remarks?: string | null;
  effort?: "low" | "medium" | "high" | string | null;
  status?: string | null;
  state?: string | null;
  task_status?: string | null;
  recurrence_group_id?: string | null;
  recurrence_rule?: TaskRecurrenceRule | null;
  is_recurrence_master?: boolean | null;
}

export interface TaskFormState {
  id: string | null;
  task_title: string;
  description: string;
  priority: string;
  remarks: string;
  start_date: string;
  due_date: string;
  status: TaskStatus;
  effort: string;
  recurrence_group_id: string | null;
}

export const emptyTaskForm = (): TaskFormState => ({
  id: null,
  task_title: "",
  description: "",
  priority: "",
  remarks: "",
  start_date: "",
  due_date: "",
  status: "pending",
  effort: "",
  recurrence_group_id: null,
});

export type TaskStatus = "pending" | "in_progress" | "completed";

export const TASK_STATUS_OPTIONS: { value: TaskStatus; label: string }[] = [
  { value: "pending", label: "Pending" },
  { value: "in_progress", label: "In Progress" },
  { value: "completed", label: "Completed" },
];

export const TASK_EFFORT_OPTIONS = [
  { value: "low", label: "Low" },
  { value: "medium", label: "Medium" },
  { value: "high", label: "High" },
] as const;

export function getTaskStatus(task: TaskItem): TaskStatus {
  const normalized = (task.status || task.state || task.task_status || "pending")
    .toString()
    .toLowerCase();

  if (normalized.includes("complete") || normalized.includes("done")) {
    return "completed";
  }

  if (normalized.includes("progress")) {
    return "in_progress";
  }

  return "pending";
}

export function isTaskCompleted(task: TaskItem): boolean {
  return getTaskStatus(task) === "completed";
}
