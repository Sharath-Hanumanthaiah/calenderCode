import { format } from "date-fns";
import { Trash2 } from "lucide-react";
import { parseOccurrenceCountInput, type RecurrenceFormState } from "@/lib/taskRecurrence";
import { parseTaskDate } from "@/lib/taskDates";
import { DatePicker } from "@/components/ui/date-picker";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import {
  TASK_EFFORT_OPTIONS,
  TASK_STATUS_OPTIONS,
  type TaskFormState,
} from "@/components/tasks/task-types";

function toFormDateValue(date: Date | undefined): string {
  return date ? format(date, "yyyy-MM-dd") : "";
}

interface TaskFormModalProps {
  open: boolean;
  form: TaskFormState;
  dateRangeError: string | null;
  createRecurrence: RecurrenceFormState;
  editRecurrenceSummary: string | null;
  editRecurringChoice: "occurrence" | "series" | null;
  deleteRecurringChoice: "occurrence" | "series" | null;
  isSaving: boolean;
  isDeleting: boolean;
  idPrefix?: string;
  onClose: () => void;
  onSave: () => void;
  onDelete: () => void;
  onFormChange: (updater: (current: TaskFormState) => TaskFormState) => void;
  onDateRangeErrorClear: () => void;
  onCreateRecurrenceChange: (updater: (current: RecurrenceFormState) => RecurrenceFormState) => void;
  onEditRecurringChoiceChange: (choice: "occurrence" | "series") => void;
  onDeleteRecurringChoiceChange: (choice: "occurrence" | "series") => void;
}

export function TaskFormModal({
  open,
  form,
  dateRangeError,
  createRecurrence,
  editRecurrenceSummary,
  editRecurringChoice,
  deleteRecurringChoice,
  isSaving,
  isDeleting,
  idPrefix = "task",
  onClose,
  onSave,
  onDelete,
  onFormChange,
  onDateRangeErrorClear,
  onCreateRecurrenceChange,
  onEditRecurringChoiceChange,
  onDeleteRecurringChoiceChange,
}: TaskFormModalProps) {
  if (!open) return null;

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center">
      <div className="absolute inset-0 bg-black/40 backdrop-blur-sm" onClick={onClose} />
      <div className="relative z-50 max-h-[calc(100vh-2rem)] w-[480px] max-w-[calc(100vw-2rem)] overflow-y-auto rounded-[28px] border border-white/70 bg-white p-6 shadow-2xl">
        <h3 className="text-lg font-semibold text-slate-900">
          {form.id ? "Edit task" : "Create task"}
        </h3>
        <p className="mt-1 text-sm text-slate-500">
          {form.id
            ? "Update task details, schedule, and recurrence options."
            : "Add a task with optional recurring schedule."}
        </p>

        <label className="mt-5 block text-sm font-medium text-slate-600">Title</label>
        <input
          className="mt-1.5 w-full rounded-2xl border border-slate-200 px-3.5 py-2.5 text-sm outline-none transition focus:border-emerald-400 focus:ring-4 focus:ring-emerald-100"
          value={form.task_title}
          onChange={(e) => onFormChange((current) => ({ ...current, task_title: e.target.value }))}
        />

        <label className="mt-4 block text-sm font-medium text-slate-600">Description</label>
        <textarea
          className="mt-1.5 h-24 w-full resize-none rounded-2xl border border-slate-200 px-3.5 py-2.5 text-sm outline-none transition focus:border-emerald-400 focus:ring-4 focus:ring-emerald-100"
          value={form.description}
          onChange={(e) => onFormChange((current) => ({ ...current, description: e.target.value }))}
        />

        <div className="mt-4 grid grid-cols-1 gap-3 sm:grid-cols-2">
          <div>
            <label className="block text-sm font-medium text-slate-600">Start Date</label>
            <div className="mt-1.5">
              <DatePicker
                date={parseTaskDate(form.start_date)}
                onDateChange={(date) => {
                  onDateRangeErrorClear();
                  onFormChange((current) => ({
                    ...current,
                    start_date: toFormDateValue(date),
                  }));
                }}
                placeholder="Select start date"
                className="w-full"
              />
            </div>
          </div>
          <div>
            <label className="block text-sm font-medium text-slate-600">Due Date</label>
            <div className="mt-1.5">
              <DatePicker
                date={parseTaskDate(form.due_date)}
                onDateChange={(date) => {
                  onDateRangeErrorClear();
                  onFormChange((current) => ({
                    ...current,
                    due_date: toFormDateValue(date),
                  }));
                }}
                placeholder="Select due date"
                className="w-full"
              />
            </div>
          </div>
        </div>

        {dateRangeError && (
          <p className="mt-2 text-sm font-medium text-red-600" role="alert">
            {dateRangeError}
          </p>
        )}

        <div className="mt-4 grid grid-cols-1 gap-3 sm:grid-cols-2">
          <div>
            <label className="block text-sm font-medium text-slate-600">Priority</label>
            <Select
              value={form.priority || undefined}
              onValueChange={(value) =>
                onFormChange((current) => ({ ...current, priority: value }))
              }
            >
              <SelectTrigger className="mt-1.5">
                <SelectValue placeholder="Select priority" />
              </SelectTrigger>
              <SelectContent>
                <SelectItem value="P1">P1 (High)</SelectItem>
                <SelectItem value="P2">P2 (Medium)</SelectItem>
                <SelectItem value="P3">P3 (Low)</SelectItem>
              </SelectContent>
            </Select>
          </div>
          <div>
            <label className="block text-sm font-medium text-slate-600">Status</label>
            <Select
              value={form.status}
              onValueChange={(value) =>
                onFormChange((current) => ({
                  ...current,
                  status: value as TaskFormState["status"],
                }))
              }
            >
              <SelectTrigger className="mt-1.5">
                <SelectValue placeholder="Select status" />
              </SelectTrigger>
              <SelectContent>
                {TASK_STATUS_OPTIONS.map((option) => (
                  <SelectItem key={option.value} value={option.value}>
                    {option.label}
                  </SelectItem>
                ))}
              </SelectContent>
            </Select>
          </div>
        </div>

        <div className="mt-4">
          <label className="block text-sm font-medium text-slate-600">Effort</label>
          <Select
            value={form.effort || undefined}
            onValueChange={(value) =>
              onFormChange((current) => ({ ...current, effort: value }))
            }
          >
            <SelectTrigger className="mt-1.5">
              <SelectValue placeholder="Select effort" />
            </SelectTrigger>
            <SelectContent>
              {TASK_EFFORT_OPTIONS.map((option) => (
                <SelectItem key={option.value} value={option.value}>
                  {option.label}
                </SelectItem>
              ))}
            </SelectContent>
          </Select>
        </div>

        <div className="mt-4">
          <label className="block text-sm font-medium text-slate-600">Remarks</label>
          <input
            className="mt-1.5 w-full rounded-2xl border border-slate-200 px-3.5 py-2.5 text-sm outline-none transition focus:border-emerald-400 focus:ring-4 focus:ring-emerald-100"
            value={form.remarks}
            onChange={(e) => onFormChange((current) => ({ ...current, remarks: e.target.value }))}
          />
        </div>

        {!form.id && (
          <div className="mt-4 space-y-3 rounded-2xl border border-slate-200 bg-slate-50/80 p-4">
            <label className="flex cursor-pointer items-center gap-2 text-sm font-medium text-slate-700">
              <input
                id={`${idPrefix}-create-recurring`}
                type="checkbox"
                className="h-4 w-4 rounded border-slate-300 text-emerald-600"
                checked={createRecurrence.enabled}
                onChange={(e) =>
                  onCreateRecurrenceChange((r) => ({ ...r, enabled: e.target.checked }))
                }
              />
              Recurring task
            </label>
            {createRecurrence.enabled && (
              <div className="space-y-3 text-sm">
                <div className="grid grid-cols-2 gap-2">
                  <div>
                    <label className="text-xs text-slate-600">Repeats</label>
                    <Select
                      value={createRecurrence.frequency}
                      onValueChange={(value: "daily" | "weekly" | "monthly") =>
                        onCreateRecurrenceChange((r) => ({ ...r, frequency: value }))
                      }
                    >
                      <SelectTrigger className="mt-1 h-9">
                        <SelectValue />
                      </SelectTrigger>
                      <SelectContent>
                        <SelectItem value="daily">Daily</SelectItem>
                        <SelectItem value="weekly">Weekly</SelectItem>
                        <SelectItem value="monthly">Monthly</SelectItem>
                      </SelectContent>
                    </Select>
                  </div>
                  <div>
                    <label className="text-xs text-slate-600">
                      Every{" "}
                      {createRecurrence.frequency === "daily"
                        ? "(days)"
                        : createRecurrence.frequency === "weekly"
                          ? "(weeks)"
                          : "(months)"}
                    </label>
                    <input
                      type="number"
                      min={1}
                      max={52}
                      className="mt-1 h-9 w-full rounded-md border border-slate-200 bg-white px-3 text-sm"
                      value={createRecurrence.interval}
                      onChange={(e) =>
                        onCreateRecurrenceChange((r) => ({
                          ...r,
                          interval: Math.max(1, Math.min(52, Number(e.target.value) || 1)),
                        }))
                      }
                    />
                  </div>
                </div>
                <div>
                  <label className="text-xs text-slate-600">Ends</label>
                  <Select
                    value={createRecurrence.endType}
                    onValueChange={(value: "on_date" | "after_count") =>
                      onCreateRecurrenceChange((r) => ({ ...r, endType: value }))
                    }
                  >
                    <SelectTrigger className="mt-1 h-9">
                      <SelectValue />
                    </SelectTrigger>
                    <SelectContent>
                      <SelectItem value="on_date">On date</SelectItem>
                      <SelectItem value="after_count">After number of occurrences</SelectItem>
                    </SelectContent>
                  </Select>
                </div>
                {createRecurrence.endType === "on_date" ? (
                  <div>
                    <label className="text-xs text-slate-600">End date</label>
                    <div className="mt-1">
                      <DatePicker
                        date={parseTaskDate(createRecurrence.endDate)}
                        onDateChange={(date) =>
                          onCreateRecurrenceChange((r) => ({
                            ...r,
                            endDate: toFormDateValue(date),
                          }))
                        }
                        placeholder="Select end date"
                        className="h-10 w-full"
                      />
                    </div>
                  </div>
                ) : (
                  <div>
                    <label className="text-xs text-slate-600">Occurrences (min 2)</label>
                    <input
                      type="number"
                      min={2}
                      max={365}
                      className="mt-1 w-full rounded-xl border border-slate-200 px-2 py-2 text-sm"
                      value={createRecurrence.occurrenceCount}
                      onChange={(e) =>
                        onCreateRecurrenceChange((r) => ({
                          ...r,
                          occurrenceCount: parseOccurrenceCountInput(e.target.value),
                        }))
                      }
                    />
                  </div>
                )}
              </div>
            )}
          </div>
        )}

        {form.id && editRecurrenceSummary && (
          <div className="mt-4 rounded-2xl border border-emerald-100 bg-emerald-50/70 px-3 py-2 text-sm text-emerald-900">
            <span className="font-medium">Recurring: </span>
            {editRecurrenceSummary}
            <p className="mt-1 text-xs text-emerald-800/90">
              Choose whether these edits affect only this occurrence or the whole series.
            </p>
          </div>
        )}

        {form.id && form.recurrence_group_id && (
          <div className="mt-4 space-y-2 rounded-2xl border border-slate-200 bg-slate-50 px-3 py-3 text-sm">
            <div className="font-medium text-slate-700">Apply changes to</div>
            <label className="flex cursor-pointer items-start gap-2">
              <input
                type="radio"
                name={`${idPrefix}-edit-recurrence`}
                className="mt-1"
                checked={editRecurringChoice === "occurrence"}
                onChange={() => onEditRecurringChoiceChange("occurrence")}
              />
              <span>
                <span className="font-medium text-slate-800">This occurrence only</span>
                <span className="block text-xs text-slate-500">Only the selected task changes.</span>
              </span>
            </label>
            <label className="flex cursor-pointer items-start gap-2">
              <input
                type="radio"
                name={`${idPrefix}-edit-recurrence`}
                className="mt-1"
                checked={editRecurringChoice === "series"}
                onChange={() => onEditRecurringChoiceChange("series")}
              />
              <span>
                <span className="font-medium text-slate-800">Entire series</span>
                <span className="block text-xs text-slate-500">
                  Shift every linked occurrence together.
                </span>
              </span>
            </label>
          </div>
        )}

        {form.id && form.recurrence_group_id && (
          <div className="mt-4 space-y-2 rounded-2xl border border-slate-200 bg-slate-50 px-3 py-3 text-sm">
            <div className="font-medium text-slate-700">Delete recurring task</div>
            <label className="flex cursor-pointer items-start gap-2">
              <input
                type="radio"
                name={`${idPrefix}-delete-recurrence`}
                className="mt-1"
                checked={deleteRecurringChoice === "occurrence"}
                onChange={() => onDeleteRecurringChoiceChange("occurrence")}
              />
              <span>
                <span className="font-medium text-slate-800">This occurrence only</span>
                <span className="block text-xs text-slate-500">Keep other dates in the series.</span>
              </span>
            </label>
            <label className="flex cursor-pointer items-start gap-2">
              <input
                type="radio"
                name={`${idPrefix}-delete-recurrence`}
                className="mt-1"
                checked={deleteRecurringChoice === "series"}
                onChange={() => onDeleteRecurringChoiceChange("series")}
              />
              <span>
                <span className="font-medium text-slate-800">Entire series</span>
                <span className="block text-xs text-slate-500">Remove every linked occurrence.</span>
              </span>
            </label>
          </div>
        )}

        <div className="mt-6 flex flex-wrap items-center justify-end gap-3">
          {form.id && (
            <button
              type="button"
              onClick={onDelete}
              disabled={isDeleting || (!!form.recurrence_group_id && !deleteRecurringChoice)}
              className="inline-flex items-center gap-2 rounded-full border border-red-200 bg-red-50 px-4 py-2 text-sm font-semibold text-red-600 transition hover:bg-red-100 disabled:opacity-50"
            >
              <Trash2 className="h-4 w-4" />
              {form.recurrence_group_id
                ? deleteRecurringChoice === "series"
                  ? "Delete series"
                  : deleteRecurringChoice === "occurrence"
                    ? "Delete occurrence"
                    : "Choose delete option"
                : "Delete"}
            </button>
          )}

          <button
            type="button"
            onClick={onClose}
            className="rounded-full border border-slate-200 bg-white px-4 py-2 text-sm font-semibold text-slate-600 transition hover:border-slate-300 hover:text-slate-900"
          >
            Cancel
          </button>

          <button
            type="button"
            onClick={onSave}
            disabled={isSaving}
            className="rounded-full bg-[#1f7a45] px-5 py-2 text-sm font-semibold text-white transition hover:bg-[#19673a] disabled:opacity-50"
          >
            {isSaving ? "Saving…" : form.id ? "Save" : "Create"}
          </button>
        </div>
      </div>
    </div>
  );
}
