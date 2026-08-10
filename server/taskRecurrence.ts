import { addDays, addMonths, startOfDay } from "date-fns";

export type TaskRecurrenceRule = {
  frequency: "daily" | "weekly" | "monthly";
  intervalDays?: number;
  intervalMonths?: number;
  endType: "on_date" | "after_count";
  endDate?: string;
  occurrenceCount?: number;
};

export type RecurrenceInput = {
  enabled: boolean;
  frequency: "daily" | "weekly" | "monthly";
  interval?: number;
  endType: "on_date" | "after_count";
  endDate?: string;
  occurrenceCount?: number;
};

function parseYmdToLocalDate(ymd: string): Date {
  const [y, m, d] = ymd.split("-").map(Number);
  return new Date(y, m - 1, d);
}

export function durationDaysInclusive(start: Date, end: Date): number {
  const s = startOfDay(start).getTime();
  const e = startOfDay(end).getTime();
  return Math.max(0, Math.round((e - s) / 86400000));
}

export function buildRecurrenceRuleFromInput(
  input: RecurrenceInput,
): TaskRecurrenceRule | null {
  if (!input.enabled) return null;
  const interval = input.interval ?? 1;

  if (input.frequency === "monthly") {
    if (input.endType === "on_date") {
      return {
        frequency: input.frequency,
        intervalMonths: interval,
        endType: "on_date",
        endDate: input.endDate,
      };
    }
    return {
      frequency: input.frequency,
      intervalMonths: interval,
      endType: "after_count",
      occurrenceCount: input.occurrenceCount,
    };
  }

  const intervalDays = input.frequency === "daily" ? interval : interval * 7;
  if (input.endType === "on_date") {
    return {
      frequency: input.frequency,
      intervalDays,
      endType: "on_date",
      endDate: input.endDate,
    };
  }
  return {
    frequency: input.frequency,
    intervalDays,
    endType: "after_count",
    occurrenceCount: input.occurrenceCount,
  };
}

export function expandRecurrenceOccurrences(
  startDate: Date,
  dueDate: Date,
  rule: TaskRecurrenceRule,
): { start: Date; due: Date }[] {
  const span = durationDaysInclusive(startDate, dueDate);
  const baseStart = startOfDay(startDate);
  const dates: { start: Date; due: Date }[] = [];

  if (rule.endType === "after_count") {
    const n = rule.occurrenceCount ?? 2;
    for (let i = 0; i < n; i++) {
      const s =
        rule.frequency === "monthly"
          ? addMonths(baseStart, i * (rule.intervalMonths ?? 1))
          : addDays(baseStart, i * (rule.intervalDays ?? 1));
      dates.push({ start: s, due: addDays(s, span) });
    }
    return dates;
  }

  const endCap = parseYmdToLocalDate(rule.endDate!);
  const endCapDay = startOfDay(endCap).getTime();

  for (let i = 0; ; i++) {
    const s =
      rule.frequency === "monthly"
        ? addMonths(baseStart, i * (rule.intervalMonths ?? 1))
        : addDays(baseStart, i * (rule.intervalDays ?? 1));
    if (startOfDay(s).getTime() > endCapDay) break;
    dates.push({ start: s, due: addDays(s, span) });
  }

  if (dates.length === 0) {
    dates.push({ start: baseStart, due: addDays(baseStart, span) });
  }

  return dates;
}

export function validateRecurrenceInput(input: unknown): string | null {
  if (!input || typeof input !== "object") return "Invalid recurrence payload";
  const r = input as RecurrenceInput;
  if (!r.enabled) return null;
  if (!["daily", "weekly", "monthly"].includes(r.frequency)) {
    return "Invalid recurrence frequency";
  }
  if (!["on_date", "after_count"].includes(r.endType)) {
    return "Invalid recurrence endType";
  }
  if (r.endType === "on_date") {
    if (!r.endDate || !/^\d{4}-\d{2}-\d{2}$/.test(r.endDate)) {
      return "endDate (YYYY-MM-DD) is required when endType is on_date";
    }
  } else if (!r.occurrenceCount || r.occurrenceCount < 2 || r.occurrenceCount > 365) {
    return "occurrenceCount (2-365) is required when endType is after_count";
  }
  return null;
}
