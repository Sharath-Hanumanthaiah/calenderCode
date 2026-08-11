export const authUser = {
  id: "user-1",
  username: "johndoe",
  email: "john@example.com",
  fullName: "John Doe",
  phone: "+1 (555) 000-0000",
  organization: "Acme Corp",
};

export const authSession = {
  user: authUser,
  token: "mock-valid-token",
};

export const emptyEvents = [];

export const existingTask = {
  id: "task-1",
  task_title: "Prepare sprint report",
  description: "Compile engineering sprint updates.",
  start_date: "2026-06-10",
  due_date: "2026-06-12",
  priority: "P2",
  remarks: "Share with product and design.",
  effort: "medium",
  status: "pending",
  recurrence_group_id: null,
  recurrence_rule: null,
  is_recurrence_master: false,
};

export const archiveNotesTask = {
  id: "task-2",
  task_title: "Archive notes",
  description: "Clean up meeting notes.",
  start_date: "2026-06-11",
  due_date: "2026-06-11",
  priority: "P3",
  remarks: "Move to knowledge base.",
  effort: "low",
  status: "pending",
  recurrence_group_id: null,
  recurrence_rule: null,
  is_recurrence_master: false,
};

export const createdTask = {
  id: "task-created-1",
  task_title: "Draft launch checklist",
  description: "Prepare release checklist for launch readiness.",
  start_date: "2026-06-10",
  due_date: "2026-06-12",
  priority: "P1",
  remarks: "Need sign-off from ops.",
  effort: "medium",
  status: "pending",
  recurrence_group_id: null,
  recurrence_rule: null,
  is_recurrence_master: false,
};

export const updatedTaskSingle = {
  ...existingTask,
  task_title: "Prepare sprint report - revised",
  due_date: "2026-06-13",
};

export const recurringSeriesOccurrence1 = {
  id: "rec-1",
  task_title: "Recurring Daily Standup",
  description: "Standup follow-up task.",
  start_date: "2026-06-15",
  due_date: "2026-06-15",
  priority: "P2",
  remarks: "Recurring daily.",
  effort: "low",
  status: "pending",
  recurrence_group_id: "series-1",
  recurrence_rule: { frequency: "daily", interval: 1, endType: "after_count", occurrenceCount: 3 },
  is_recurrence_master: true,
};

export const recurringSeriesOccurrence2 = {
  ...recurringSeriesOccurrence1,
  id: "rec-2",
  start_date: "2026-06-16",
  due_date: "2026-06-16",
  is_recurrence_master: false,
};

export const recurringSeriesOccurrence3 = {
  ...recurringSeriesOccurrence1,
  id: "rec-3",
  start_date: "2026-06-17",
  due_date: "2026-06-17",
  is_recurrence_master: false,
};

export const recurringCreateMaster = {
  task_title: "Recurring Daily Standup",
  description: "Standup follow-up task.",
};

export const recurringSeriesTasks = [
  recurringSeriesOccurrence1,
  recurringSeriesOccurrence2,
  recurringSeriesOccurrence3,
];

export const recurringSingleOccurrenceUpdatedTasks = [
  {
    ...recurringSeriesOccurrence1,
    task_title: "Recurring Daily Standup - One Off",
  },
  recurringSeriesOccurrence2,
  recurringSeriesOccurrence3,
];

export const recurringEntireSeriesUpdatedTasks = recurringSeriesTasks.map((task) => ({
  ...task,
  priority: "P1",
}));

export const recurringAfterSingleDeleteTasks = [
  recurringSeriesOccurrence2,
  recurringSeriesOccurrence3,
];

export const consistencyCreatedTask = {
  id: "task-consistency-created",
  task_title: "Validate release scope",
  description: "Cross-check release scope with roadmap.",
  start_date: "2026-06-20",
  due_date: "2026-06-21",
  priority: "P2",
  remarks: "Discuss blockers in review.",
  effort: "medium",
  status: "pending",
  recurrence_group_id: null,
  recurrence_rule: null,
  is_recurrence_master: false,
};

export const consistencyUpdatedTask = {
  ...existingTask,
  task_title: "Prepare sprint report",
  due_date: "2026-06-23",
};

export const consistencyInitialTasks = [existingTask, archiveNotesTask, recurringSeriesOccurrence1, recurringSeriesOccurrence2, recurringSeriesOccurrence3];

export function formatTaskListDate(dateValue) {
  return new Date(`${dateValue}T00:00:00Z`).toLocaleDateString("en-US", {
    weekday: "short",
    day: "2-digit",
    month: "short",
    year: "numeric",
    timeZone: "UTC",
  });
}

export function monthLabelForTaskPage(dateValue) {
  return new Date(`${dateValue}T00:00:00Z`).toLocaleDateString("en-US", {
    month: "short",
    timeZone: "UTC",
  }).toUpperCase();
}

export function dayLabelForTaskPage(dateValue) {
  return new Date(`${dateValue}T00:00:00Z`).toLocaleDateString("en-US", {
    day: "2-digit",
    timeZone: "UTC",
  });
}
