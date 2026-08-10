import * as React from "react";
import { Calendar as CalendarIcon } from "lucide-react";
import { format } from "date-fns";

import { cn } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Calendar } from "@/components/ui/calendar";
import { Popover, PopoverContent, PopoverTrigger } from "@/components/ui/popover";

interface DatePickerProps {
  date?: Date;
  onDateChange?: (date: Date | undefined) => void;
  placeholder?: string;
  className?: string;
}

export function DatePicker({
  date,
  onDateChange,
  placeholder = "Pick a date",
  className,
}: DatePickerProps) {
  const [open, setOpen] = React.useState(false);

  return (
    <Popover open={open} onOpenChange={setOpen}>
      <PopoverTrigger asChild>
        <Button
          variant="outline"
          className={cn(
            "h-12 w-full justify-between border border-slate-200 bg-white px-4 text-sm font-normal text-slate-900 hover:bg-slate-50",
            !date && "text-muted-foreground",
            className,
          )}
        >
          {date ? format(date, "MM/dd/yyyy") : <span>{placeholder}</span>}
          <CalendarIcon className="h-5 w-5 text-gray-400" />
        </Button>
      </PopoverTrigger>
      <PopoverContent
        className="w-auto border border-slate-200 bg-white p-0 shadow-lg"
        align="start"
        side="top"
        avoidCollisions={false}
      >
        <Calendar
          mode="single"
          selected={date}
          onSelect={(selectedDate) => {
            if (selectedDate) {
              onDateChange?.(selectedDate);
              setOpen(false);
            }
          }}
          defaultMonth={date}
          initialFocus
          className="bg-white"
        />
      </PopoverContent>
    </Popover>
  );
}
