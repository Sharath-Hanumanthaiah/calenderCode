import { useQuery } from "@tanstack/react-query";
import { Plus } from "lucide-react";
import { apiRequest } from "@/lib/queryClient";
import TasksCalendarView from "./tasks-calendar-view";
import { TaskFormModal } from "@/components/tasks/task-form-modal";
import { useTaskFormModal } from "@/hooks/use-task-form-modal";
import type { TaskItem } from "@/components/tasks/task-types";

export default function TaskPage() {
  const { data: tasks = [] } = useQuery<TaskItem[]>({
    queryKey: ["/api/v1/tasks"],
    queryFn: async () => {
      const response = await apiRequest("GET", "/api/v1/tasks");
      try {
        return await response.json();
      } catch {
        return [];
      }
    },
  });

  const modal = useTaskFormModal({ tasks });

  return (
    <div className="mx-auto flex min-h-screen w-full max-w-[1440px] flex-col px-4 py-6 sm:px-6 lg:px-8">
      <header className="mb-5 flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
        <div>
          <h1 className="text-3xl font-semibold tracking-tight text-slate-900">Tasks</h1>
          <p className="mt-1 text-sm text-slate-500">
            Calendar view with create, recurring, update, and delete.
          </p>
        </div>
        <button
          type="button"
          onClick={() => modal.openCreate()}
          className="inline-flex items-center gap-2 self-start rounded-full bg-[#1f7a45] px-4 py-2.5 text-sm font-semibold text-white transition hover:bg-[#19673a]"
        >
          <Plus className="h-4 w-4" />
          New task
        </button>
      </header>

      <TasksCalendarView onEditTask={modal.openEdit} onCreateTask={modal.openCreate} />

      <TaskFormModal
        open={modal.open}
        form={modal.form}
        dateRangeError={modal.dateRangeError}
        createRecurrence={modal.createRecurrence}
        editRecurrenceSummary={modal.editRecurrenceSummary}
        editRecurringChoice={modal.editRecurringChoice}
        deleteRecurringChoice={modal.deleteRecurringChoice}
        isSaving={modal.isSaving}
        isDeleting={modal.isDeleting}
        onClose={modal.close}
        onSave={modal.handleSave}
        onDelete={modal.handleDelete}
        onFormChange={modal.setForm}
        onDateRangeErrorClear={() => modal.setDateRangeError(null)}
        onCreateRecurrenceChange={modal.setCreateRecurrence}
        onEditRecurringChoiceChange={modal.setEditRecurringChoice}
        onDeleteRecurringChoiceChange={modal.setDeleteRecurringChoice}
      />
    </div>
  );
}
