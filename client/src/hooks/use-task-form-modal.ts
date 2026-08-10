import { useEffect, useState } from "react";
import moment from "moment";
import { useMutation, useQueryClient } from "@tanstack/react-query";
import { apiRequest } from "@/lib/queryClient";
import {
  defaultRecurrenceForm,
  recurrenceFormToApiPayload,
  validateRecurrenceForm,
  formatRecurrenceRule,
  type RecurrenceFormState,
} from "@/lib/taskRecurrence";
import { taskDateToInputValue } from "@/lib/taskDates";
import {
  emptyTaskForm,
  getTaskStatus,
  type TaskFormState,
  type TaskItem,
} from "@/components/tasks/task-types";

interface UseTaskFormModalOptions {
  tasks: TaskItem[];
  onSaveSuccess?: () => void;
  onDeleteSuccess?: () => void;
}

export function useTaskFormModal({
  tasks,
  onSaveSuccess,
  onDeleteSuccess,
}: UseTaskFormModalOptions) {
  const queryClient = useQueryClient();
  const [open, setOpen] = useState(false);
  const [editingTask, setEditingTask] = useState<TaskItem | null>(null);
  const [form, setForm] = useState<TaskFormState>(emptyTaskForm);
  const [dateRangeError, setDateRangeError] = useState<string | null>(null);
  const [createRecurrence, setCreateRecurrence] = useState<RecurrenceFormState>(() =>
    defaultRecurrenceForm(),
  );
  const [editRecurrenceSummary, setEditRecurrenceSummary] = useState<string | null>(null);
  const [editRecurringChoice, setEditRecurringChoice] = useState<
    "occurrence" | "series" | null
  >(null);
  const [deleteRecurringChoice, setDeleteRecurringChoice] = useState<
    "occurrence" | "series" | null
  >(null);

  useEffect(() => {
    if (!editingTask?.id) return;
    const fresh = tasks.find((t) => t.id === editingTask.id);
    if (fresh) setEditingTask(fresh);
  }, [tasks, editingTask?.id]);

  const invalidateTasks = () =>
    queryClient.invalidateQueries({ queryKey: ["/api/v1/tasks"] });

  const updateMutation = useMutation({
    mutationFn: async ({
      id,
      payload,
      scope,
    }: {
      id: string;
      payload: Record<string, unknown>;
      scope?: "occurrence" | "series";
    }) => {
      const q =
        scope === "occurrence" || scope === "series"
          ? `?scope=${encodeURIComponent(scope)}`
          : "";
      return await apiRequest("PUT", `/api/v1/tasks/${id}${q}`, payload);
    },
    onSuccess: () => {
      invalidateTasks();
      onSaveSuccess?.();
    },
  });

  const deleteMutation = useMutation({
    mutationFn: async ({
      id,
      scope,
    }: {
      id: string;
      scope?: "occurrence" | "series";
    }) => {
      const q =
        scope === "occurrence" || scope === "series"
          ? `?scope=${encodeURIComponent(scope)}`
          : "";
      return await apiRequest("DELETE", `/api/v1/tasks/${id}${q}`);
    },
    onSuccess: () => {
      invalidateTasks();
      onDeleteSuccess?.();
    },
  });

  const createMutation = useMutation({
    mutationFn: async (payload: Record<string, unknown>) => {
      return await apiRequest("POST", "/api/v1/tasks", payload);
    },
    onSuccess: () => {
      invalidateTasks();
      onSaveSuccess?.();
    },
  });

  const resetModal = () => {
    setOpen(false);
    setForm(emptyTaskForm());
    setEditingTask(null);
    setDateRangeError(null);
    setEditRecurrenceSummary(null);
    setEditRecurringChoice(null);
    setDeleteRecurringChoice(null);
    setCreateRecurrence(defaultRecurrenceForm());
  };

  const openEdit = (task: TaskItem) => {
    const rule =
      task.recurrence_rule ??
      tasks.find(
        (t) =>
          t.recurrence_group_id &&
          t.recurrence_group_id === task.recurrence_group_id &&
          t.recurrence_rule,
      )?.recurrence_rule;

    setEditingTask(task);
    setDateRangeError(null);
    setForm({
      id: task.id,
      task_title: task.task_title || "",
      description: task.task_description || task.description || "",
      priority: task.priority || "",
      remarks: task.remarks || "",
      start_date: taskDateToInputValue(task.start_date),
      due_date: taskDateToInputValue(task.due_date),
      status: getTaskStatus(task),
      effort: task.effort || "",
      recurrence_group_id: task.recurrence_group_id ?? null,
    });
    setEditRecurrenceSummary(
      task.recurrence_group_id && rule ? formatRecurrenceRule(rule) : null,
    );
    setEditRecurringChoice(task.recurrence_group_id ? "occurrence" : null);
    setDeleteRecurringChoice(null);
    setOpen(true);
  };

  const openCreate = (prefill?: { startDate?: Date; dueDate?: Date }) => {
    setEditingTask(null);
    setDateRangeError(null);
    setForm({
      ...emptyTaskForm(),
      start_date: prefill?.startDate ? moment(prefill.startDate).format("YYYY-MM-DD") : "",
      due_date: prefill?.dueDate
        ? moment(prefill.dueDate).format("YYYY-MM-DD")
        : prefill?.startDate
          ? moment(prefill.startDate).format("YYYY-MM-DD")
          : "",
    });
    setCreateRecurrence(defaultRecurrenceForm());
    setEditRecurrenceSummary(null);
    setEditRecurringChoice(null);
    setDeleteRecurringChoice(null);
    setOpen(true);
  };

  const handleSave = async () => {
    if (!form.task_title || !form.start_date || !form.due_date) return;

    if (moment(form.due_date).startOf("day").isBefore(moment(form.start_date).startOf("day"))) {
      setDateRangeError("Due date must be on or after the start date.");
      return;
    }
    setDateRangeError(null);

    const payload = {
      task_title: form.task_title,
      task_description: form.description || null,
      priority: form.priority || null,
      remarks: form.remarks || null,
      start_date: form.start_date,
      due_date: form.due_date,
      status: form.status,
      effort: form.effort || null,
      is_completed: form.status === "completed",
    };

    if (!form.id) {
      if (createRecurrence.enabled) {
        const recurrenceError = validateRecurrenceForm(createRecurrence);
        if (recurrenceError) {
          setDateRangeError(recurrenceError);
          return;
        }
      }
      const recurrencePayload = recurrenceFormToApiPayload(createRecurrence);
      await createMutation.mutateAsync({
        ...payload,
        ...(recurrencePayload ? { recurrence: recurrencePayload } : {}),
      });
      resetModal();
      return;
    }

    const scope =
      form.recurrence_group_id && editRecurringChoice === "series" ? "series" : undefined;

    await updateMutation.mutateAsync({ id: form.id, payload, scope });
    resetModal();
  };

  const handleDelete = async () => {
    if (!form.id) return;

    if (form.recurrence_group_id) {
      if (!deleteRecurringChoice) return;
      await deleteMutation.mutateAsync({
        id: form.id,
        scope: deleteRecurringChoice,
      });
    } else {
      await deleteMutation.mutateAsync({ id: form.id });
    }
    resetModal();
  };

  return {
    open,
    form,
    setForm,
    editingTask,
    dateRangeError,
    setDateRangeError,
    createRecurrence,
    setCreateRecurrence,
    editRecurrenceSummary,
    editRecurringChoice,
    setEditRecurringChoice,
    deleteRecurringChoice,
    setDeleteRecurringChoice,
    openEdit,
    openCreate,
    close: resetModal,
    handleSave,
    handleDelete,
    isSaving: createMutation.isPending || updateMutation.isPending,
    isDeleting: deleteMutation.isPending,
  };
}
