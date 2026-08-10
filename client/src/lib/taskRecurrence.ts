export type TaskRecurrenceRule = {
  frequency: "daily" | "weekly" | "monthly";
  intervalDays?: number;
  intervalMonths?: number;
  endType: "on_date" | "after_count";
  endDate?: string;
  occurrenceCount?: number;
};

export type RecurrenceFormState = {
  enabled: boolean;
  frequency: "daily" | "weekly" | "monthly";
  interval: number;
  endType: "on_date" | "after_count";
  endDate: string;
  occurrenceCount: number | "";
};

export const defaultRecurrenceForm = (): RecurrenceFormState => ({
  enabled: false,
  frequency: "weekly",
  interval: 1,
  endType: "on_date",
  endDate: "",
  occurrenceCount: 10,
});

export function parseOccurrenceCountInput(raw: string): number | "" {
  if (raw === "") return "";
  const n = parseInt(raw, 10);
  return Number.isNaN(n) ? "" : n;
}

export function validateRecurrenceForm(form: RecurrenceFormState): string | null {
  if (!form.enabled) return null;
  if (form.endType === "on_date" && !form.endDate) {
    return "End date is required for recurring tasks.";
  }
  if (form.endType === "after_count") {
    if (form.occurrenceCount === "") {
      return "Enter the number of occurrences (at least 2).";
    }
    if (form.occurrenceCount < 2 || form.occurrenceCount > 365) {
      return "Number of occurrences must be between 2 and 365.";
    }
  }
  return null;
}

export function recurrenceFormToApiPayload(form: RecurrenceFormState) {
  if (!form.enabled) return undefined;
  return {
    enabled: true,
    frequency: form.frequency,
    interval: form.interval,
    endType: form.endType,
    endDate: form.endType === "on_date" ? form.endDate : undefined,
    occurrenceCount:
      form.endType === "after_count" && typeof form.occurrenceCount === "number"
        ? form.occurrenceCount
        : undefined,
  };
}

export function formatRecurrenceRule(rule: TaskRecurrenceRule | null | undefined): string {
  if (!rule) return "";
  const step =
    rule.frequency === "daily"
      ? rule.intervalDays ?? 1
      : rule.frequency === "weekly"
        ? Math.max(1, Math.round((rule.intervalDays ?? 7) / 7))
        : rule.intervalMonths ?? 1;
  const unit =
    rule.frequency === "daily" ? "day" : rule.frequency === "weekly" ? "week" : "month";
  const every = step <= 1 ? `Every ${unit}` : `Every ${step} ${unit}s`;
  if (rule.endType === "after_count") {
    return `${every}, ${rule.occurrenceCount ?? "?"} occurrences`;
  }
  return `${every}, until ${rule.endDate ?? "?"}`;
}
