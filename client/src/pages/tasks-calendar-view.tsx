import { useMemo, useState } from "react";
import { Calendar, momentLocalizer } from "react-big-calendar";
import moment from "moment";
import { AnimatePresence, motion } from "framer-motion";
import { useQuery } from "@tanstack/react-query";
import {
  ChevronLeft,
  ChevronRight,
  Clock3,
  CheckCircle2,
  Loader2,
  ArrowRight,
  Flag,
  AlertTriangle,
  CircleDot,
} from "lucide-react";
import { apiRequest } from "@/lib/queryClient";
import "react-big-calendar/lib/css/react-big-calendar.css";
import { parseTaskDate } from "@/lib/taskDates";
import { isTaskCompleted, type TaskItem } from "@/components/tasks/task-types";

const localizer = momentLocalizer(moment);

interface TasksCalendarViewProps {
  onEditTask: (task: TaskItem) => void;
  onCreateTask?: (prefill?: { startDate?: Date; dueDate?: Date }) => void;
}

type CalendarTask = TaskItem;

interface CalendarEvent {
  id: string;
  title: string;
  start: Date;
  end: Date;
  allDay?: boolean;
  resource: CalendarTask;
}

export default function TasksCalendarView({
  onEditTask,
  onCreateTask,
}: TasksCalendarViewProps) {
  const [date, setDate] = useState(new Date());

  const { data: allTasks = [], isLoading, error } = useQuery<CalendarTask[]>({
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

  const events = useMemo<CalendarEvent[]>(() => {
    if (!Array.isArray(allTasks)) return [];

    return allTasks
      .filter((task) => task.start_date || task.due_date)
      .map((task) => {
        const startValue = task.start_date || task.due_date;
        const endValue = task.due_date || task.start_date;
        const start = parseTaskDate(startValue as string) ?? new Date();
        const due = parseTaskDate(endValue as string) ?? start;
        const end = moment(due).add(1, "day").startOf("day").toDate();

        return {
          id: task.id,
          title: task.task_title,
          start: moment(start).startOf("day").toDate(),
          end,
          allDay: true,
          resource: task,
        };
      });
  }, [allTasks]);

  const counts = useMemo(() => {
    let pending = 0;
    let inProgress = 0;
    let completed = 0;

    allTasks.forEach((task) => {
      const normalized = (task.status || task.state || task.task_status || "pending")
        .toString()
        .toLowerCase();

      if (normalized.includes("complete") || normalized.includes("done")) completed += 1;
      else if (normalized.includes("progress")) inProgress += 1;
      else pending += 1;
    });

    return { pending, inProgress, completed };
  }, [allTasks]);

  const monthStart = useMemo(() => moment(date).startOf("month"), [date]);
  const monthEnd = useMemo(() => moment(date).endOf("month"), [date]);
  const today = useMemo(() => moment().startOf("day"), []);

  const getTaskReferenceDate = (task: CalendarTask) => {
    return task.start_date || task.due_date || null;
  };

  const isTaskCompletedLocal = (task: CalendarTask) => isTaskCompleted(task);

  const taskFallsInVisibleMonth = (task: CalendarTask) => {
    const start = task.start_date
      ? moment(parseTaskDate(task.start_date)).startOf("day")
      : null;
    const end = task.due_date ? moment(parseTaskDate(task.due_date)).endOf("day") : null;

    if (start && end) {
      return start.isSameOrBefore(monthEnd) && end.isSameOrAfter(monthStart);
    }
    if (start) return start.isBetween(monthStart, monthEnd, undefined, "[]");
    if (end) return end.isBetween(monthStart, monthEnd, undefined, "[]");
    return false;
  };

  const getTaskSortDate = (task: CalendarTask) => {
    const referenceDate = getTaskReferenceDate(task);
    const parsed = referenceDate ? parseTaskDate(referenceDate) : undefined;
    return parsed ? moment(parsed).valueOf() : 0;
  };

  const pendingMonthTasks = useMemo(() => {
    return allTasks
      .filter((task) => {
        const referenceDate = getTaskReferenceDate(task);
        if (!referenceDate || isTaskCompletedLocal(task) || !taskFallsInVisibleMonth(task)) {
          return false;
        }
        return moment(referenceDate).startOf("day").isSameOrBefore(today);
      })
      .sort((a, b) => getTaskSortDate(a) - getTaskSortDate(b));
  }, [allTasks, monthStart, monthEnd, today]);

  const upcomingTasks = useMemo(() => {
    return allTasks
      .filter((task) => {
        const referenceDate = getTaskReferenceDate(task);
        if (!referenceDate || isTaskCompletedLocal(task) || !taskFallsInVisibleMonth(task)) {
          return false;
        }
        return moment(referenceDate).startOf("day").isAfter(today);
      })
      .sort((a, b) => getTaskSortDate(a) - getTaskSortDate(b));
  }, [allTasks, monthStart, monthEnd, today]);

  const priorityCounts = useMemo(
    () => ({
      P1: allTasks.filter((task) => task.priority === "P1" && taskFallsInVisibleMonth(task))
        .length,
      P2: allTasks.filter((task) => task.priority === "P2" && taskFallsInVisibleMonth(task))
        .length,
      P3: allTasks.filter((task) => task.priority === "P3" && taskFallsInVisibleMonth(task))
        .length,
    }),
    [allTasks, monthStart, monthEnd],
  );

  const priorityMeta = {
    P1: {
      dot: "bg-red-400",
      event: "border-red-200 bg-red-50/90 text-red-600",
    },
    P2: {
      dot: "bg-amber-400",
      event: "border-amber-200 bg-amber-50/90 text-amber-600",
    },
    P3: {
      dot: "bg-sky-400",
      event: "border-sky-200 bg-sky-50/90 text-sky-600",
    },
    default: {
      dot: "bg-slate-300",
      event: "border-slate-200 bg-slate-50/90 text-slate-600",
    },
  } as const;

  const calendarClassName =
    "[&_.rbc-calendar]:min-h-[620px] [&_.rbc-calendar]:bg-transparent [&_.rbc-month-view]:overflow-hidden " +
    "[&_.rbc-month-view]:rounded-[22px] [&_.rbc-month-view]:border [&_.rbc-month-view]:border-[#e4dfd7] " +
    "[&_.rbc-header]:border-b [&_.rbc-header]:border-[#e6e0d7] [&_.rbc-header]:bg-[#fbf8f3] [&_.rbc-header]:py-3 [&_.rbc-header]:text-xs [&_.rbc-header]:font-medium [&_.rbc-header]:uppercase [&_.rbc-header]:tracking-[0.18em] [&_.rbc-header]:text-[#9b958a] " +
    "[&_.rbc-month-row+_.rbc-month-row]:border-t [&_.rbc-month-row+_.rbc-month-row]:border-[#ece6dd] " +
    "[&_.rbc-day-bg+_.rbc-day-bg]:border-l [&_.rbc-day-bg+_.rbc-day-bg]:border-[#ece6dd] " +
    "[&_.rbc-date-cell]:px-3 [&_.rbc-date-cell]:pt-3 [&_.rbc-date-cell]:text-sm [&_.rbc-date-cell]:font-medium [&_.rbc-date-cell]:text-slate-500 " +
    "[&_.rbc-date-cell.rbc-now]:font-semibold [&_.rbc-date-cell.rbc-now]:text-[#1f7a45] " +
    "[&_.rbc-off-range-bg]:bg-[#faf7f2] [&_.rbc-off-range]:text-slate-300 [&_.rbc-today]:bg-[#eef7ef] " +
    "[&_.rbc-row-content]:z-[1] [&_.rbc-event]:rounded-lg [&_.rbc-event]:border [&_.rbc-event]:bg-transparent [&_.rbc-event]:p-0 [&_.rbc-event]:shadow-none [&_.rbc-event-content]:overflow-visible " +
    "[&_.rbc-show-more]:mt-1 [&_.rbc-show-more]:px-2 [&_.rbc-show-more]:text-xs [&_.rbc-show-more]:font-medium [&_.rbc-show-more]:text-[#1f7a45]";

  const statCards = [
    {
      label: "Pending",
      value: counts.pending,
      icon: Clock3,
      shellClass: "border-[#eadfbd] bg-[#fff8ea]",
      iconClass: "bg-[#fff1cc] text-[#f59e0b]",
      textClass: "text-amber-700",
      valueClass: "text-[#1f2a44]",
    },
    {
      label: "In Progress",
      value: counts.inProgress,
      icon: ArrowRight,
      shellClass: "border-[#d9e9f7] bg-[#f4faff]",
      iconClass: "bg-[#e8f4ff] text-[#1d9bf0]",
      textClass: "text-sky-700",
      valueClass: "text-[#1f2a44]",
    },
    {
      label: "Completed",
      value: counts.completed,
      icon: CheckCircle2,
      shellClass: "border-[#d6efe5] bg-[#f2fbf7]",
      iconClass: "bg-[#dff7ec] text-[#10b981]",
      textClass: "text-emerald-700",
      valueClass: "text-[#1f2a44]",
    },
  ];

  const priorityCards = [
    {
      label: "High Priority",
      value: priorityCounts.P1,
      icon: AlertTriangle,
      shellClass: "border-[#f0d6d6] bg-[#fff7f7]",
      iconClass: "bg-[#ffe6e6] text-[#ef4444]",
      textClass: "text-red-700",
      valueClass: "text-[#1f2a44]",
    },
    {
      label: "Medium Priority",
      value: priorityCounts.P2,
      icon: Flag,
      shellClass: "border-[#eadfbd] bg-[#fff8ea]",
      iconClass: "bg-[#fff1cc] text-[#f59e0b]",
      textClass: "text-amber-700",
      valueClass: "text-[#1f2a44]",
    },
    {
      label: "Low Priority",
      value: priorityCounts.P3,
      icon: CircleDot,
      shellClass: "border-[#d9e9f7] bg-[#f4faff]",
      iconClass: "bg-[#e8f4ff] text-[#1d9bf0]",
      textClass: "text-sky-700",
      valueClass: "text-[#1f2a44]",
    },
  ];

  const openCreateModal = (startDate?: Date, endDate?: Date) => {
    onCreateTask?.({
      startDate,
      dueDate: endDate || startDate,
    });
  };

  const EventComponent = ({ event }: { event: CalendarEvent }) => {
    const priority = event.resource.priority || "default";
    const meta = priorityMeta[priority as "P1" | "P2" | "P3"] || priorityMeta.default;
    const done = isTaskCompletedLocal(event.resource);

    return (
      <div
        className={`flex items-center gap-1.5 rounded-md border px-2 py-1 text-xs font-medium ${meta.event}`}
      >
        <span className={`h-2 w-2 rounded-full ${meta.dot}`} />
        <span className={`truncate ${done ? "line-through opacity-70" : ""}`}>{event.title}</span>
      </div>
    );
  };

  const TaskListItem = ({
    title,
    dateValue,
    onClick,
    accentClass,
    completed,
  }: {
    title: string;
    dateValue?: string | null;
    onClick: () => void;
    accentClass: string;
    completed?: boolean;
  }) => {
    const taskDate = dateValue ? moment(parseTaskDate(dateValue)) : null;

    return (
      <motion.button
        type="button"
        initial={{ opacity: 0, y: 8 }}
        animate={{ opacity: 1, y: 0 }}
        exit={{ opacity: 0, y: -8 }}
        onClick={onClick}
        className="flex w-full items-center gap-3 rounded-xl border border-[#ece6dd] bg-white px-3 py-2.5 text-left transition hover:border-[#c6dbc9] hover:bg-[#fbfdfb]"
      >
        <div className={`flex min-w-[46px] flex-col items-center rounded-xl px-2 py-2 ${accentClass}`}>
          <span className="text-[10px] font-semibold uppercase tracking-[0.18em] text-slate-500">
            {taskDate ? taskDate.format("MMM") : "--"}
          </span>
          <span className="mt-0.5 text-base font-semibold leading-none text-slate-900">
            {taskDate ? taskDate.format("DD") : "--"}
          </span>
        </div>

        <div className="min-w-0 flex-1">
          <div
            className={`truncate text-sm font-semibold text-slate-800 ${completed ? "line-through text-slate-500" : ""}`}
          >
            {title}
          </div>
          <div className="mt-1 text-[11px] font-medium text-slate-400">
            {taskDate ? taskDate.format("ddd, DD MMM YYYY") : "No date"}
          </div>
        </div>
      </motion.button>
    );
  };

  if (isLoading) {
    return (
      <div className="flex h-full min-h-[540px] items-center justify-center rounded-[28px] border border-[#e8e2d8] bg-[#f8f6f2]">
        <div className="text-center">
          <Loader2 className="mx-auto h-8 w-8 animate-spin text-[#1f7a45]" />
          <div className="mt-3 text-sm font-medium text-slate-500">Loading calendar...</div>
        </div>
      </div>
    );
  }

  if (error) {
    return (
      <div className="flex h-full min-h-[540px] items-center justify-center rounded-[28px] border border-red-200 bg-red-50 px-6 text-center text-sm text-red-600">
        Error loading calendar: {(error as Error).message}
      </div>
    );
  }

  return (
    <div className="flex min-h-0 flex-1 flex-col gap-4 overflow-y-auto pb-2">
      <div className="grid grid-cols-1 gap-3 xl:grid-cols-2">
        <div className="rounded-[26px] border border-[#e4ddd3] bg-[#f7f4ef] p-2 shadow-sm">
          <div className="grid grid-cols-1 gap-3 md:grid-cols-3">
            {statCards.map((card) => {
              const Icon = card.icon;
              return (
                <div
                  key={card.label}
                  className={`rounded-[20px] border px-4 py-2.5 shadow-sm ${card.shellClass}`}
                >
                  <div className="flex items-center gap-3">
                    <div
                      className={`flex h-8 w-8 items-center justify-center rounded-xl ${card.iconClass}`}
                    >
                      <Icon className="h-4 w-4" />
                    </div>
                    <div className={`text-2xl font-semibold leading-none ${card.valueClass}`}>
                      {card.value}
                    </div>
                  </div>
                  <div className={`mt-2 text-[13px] font-semibold leading-tight ${card.textClass}`}>
                    {card.label}
                  </div>
                </div>
              );
            })}
          </div>
        </div>

        <div className="rounded-[26px] border border-[#e4ddd3] bg-[#f7f4ef] p-2 shadow-sm">
          <div className="grid grid-cols-1 gap-3 md:grid-cols-3">
            {priorityCards.map((card) => {
              const Icon = card.icon;
              return (
                <div
                  key={card.label}
                  className={`rounded-[20px] border px-4 py-2.5 shadow-sm ${card.shellClass}`}
                >
                  <div className="flex items-center gap-3">
                    <div
                      className={`flex h-8 w-8 items-center justify-center rounded-xl ${card.iconClass}`}
                    >
                      <Icon className="h-4 w-4" />
                    </div>
                    <div className={`text-2xl font-semibold leading-none ${card.valueClass}`}>
                      {card.value}
                    </div>
                  </div>
                  <div className={`mt-2 text-[13px] font-semibold leading-tight ${card.textClass}`}>
                    {card.label}
                  </div>
                </div>
              );
            })}
          </div>
        </div>
      </div>

      <div className="grid grid-cols-1 gap-4 xl:grid-cols-[minmax(0,1fr)_320px]">
        <div className="space-y-4">
          <div className="rounded-[24px] border border-[#e5dfd6] bg-[#f7f4ef] p-4 shadow-sm">
            <div className="flex flex-col gap-3 border-b border-[#e4ddd1] pb-4 lg:flex-row lg:items-center lg:justify-between">
              <div className="flex items-center gap-2">
                <button
                  onClick={() => setDate(new Date())}
                  className="rounded-xl border border-[#d7d0c4] bg-white px-3 py-1.5 text-sm font-medium text-slate-600 transition hover:text-[#1f7a45]"
                >
                  Today
                </button>
                <div className="flex items-center rounded-xl border border-[#d7d0c4] bg-white">
                  <button
                    onClick={() => setDate(moment(date).subtract(1, "month").toDate())}
                    className="px-3 py-2 text-slate-500 transition hover:text-slate-800"
                  >
                    <ChevronLeft className="h-4 w-4" />
                  </button>
                  <div className="h-6 w-px bg-[#e5dfd6]" />
                  <button
                    onClick={() => setDate(moment(date).add(1, "month").toDate())}
                    className="px-3 py-2 text-slate-500 transition hover:text-slate-800"
                  >
                    <ChevronRight className="h-4 w-4" />
                  </button>
                </div>
                <div className="text-2xl font-semibold tracking-tight text-slate-900">
                  {moment(date).format("MMMM YYYY")}
                </div>
              </div>

              <div className="rounded-full bg-[#e9efe8] px-4 py-2 text-sm font-medium text-[#1f7a45]">
                Month View
              </div>
            </div>

            <div className={`mt-4 overflow-hidden rounded-[22px] bg-white ${calendarClassName}`}>
              <Calendar
                localizer={localizer}
                events={events}
                startAccessor="start"
                endAccessor="end"
                toolbar={false}
                view="month"
                date={date}
                onNavigate={(newDate) => setDate(newDate)}
                popup
                selectable
                style={{ height: 640 }}
                components={{ event: EventComponent }}
                onSelectSlot={(slotInfo: { slots?: Date[]; start: Date }) => {
                  const selectedDates =
                    Array.isArray(slotInfo.slots) && slotInfo.slots.length > 0
                      ? slotInfo.slots
                      : [slotInfo.start];
                  const start = selectedDates[0];
                  const end = selectedDates[selectedDates.length - 1];
                  openCreateModal(start, end);
                }}
                onSelectEvent={(event: CalendarEvent) => onEditTask(event.resource)}
              />
            </div>
          </div>
        </div>

        <div className="space-y-4">
          <div className="rounded-2xl border border-[#e5dfd6] bg-white p-4 shadow-sm">
            <div className="flex items-center justify-between">
              <div className="text-lg font-semibold text-slate-900">Pending tasks</div>
              <div className="text-xs font-medium text-slate-400">{pendingMonthTasks.length}</div>
            </div>
            <div className="mt-4 max-h-[240px] space-y-2 overflow-y-auto pr-1">
              <AnimatePresence>
                {pendingMonthTasks.length > 0 ? (
                  pendingMonthTasks.map((task) => (
                    <TaskListItem
                      key={task.id}
                      title={task.task_title}
                      dateValue={task.start_date || task.due_date}
                      onClick={() => onEditTask(task)}
                      accentClass="bg-amber-50"
                    />
                  ))
                ) : (
                  <div className="rounded-xl border border-dashed border-[#ddd6cb] px-4 py-8 text-center text-sm text-slate-500">
                    No pending tasks in this month.
                  </div>
                )}
              </AnimatePresence>
            </div>
          </div>

          <div className="rounded-2xl border border-[#e5dfd6] bg-white p-4 shadow-sm">
            <div className="flex items-center justify-between">
              <div className="text-lg font-semibold text-slate-900">Upcoming tasks</div>
              <div className="text-xs font-medium text-slate-400">{upcomingTasks.length}</div>
            </div>
            <div className="mt-4 max-h-[240px] space-y-2 overflow-y-auto pr-1">
              <AnimatePresence>
                {upcomingTasks.length > 0 ? (
                  upcomingTasks.map((task) => (
                    <TaskListItem
                      key={task.id}
                      title={task.task_title}
                      dateValue={getTaskReferenceDate(task)}
                      onClick={() => onEditTask(task)}
                      accentClass="bg-emerald-50"
                    />
                  ))
                ) : (
                  <div className="rounded-xl border border-dashed border-[#ddd6cb] px-4 py-8 text-center text-sm text-slate-500">
                    No upcoming tasks in this month.
                  </div>
                )}
              </AnimatePresence>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
