<?php

namespace Modules\Work;

use Carbon\Carbon;

/**
 * Working-day arithmetic for attendance, leave and payroll.
 *
 * A working day is a weekday that is not a company holiday. Weekends and
 * holidays are never counted against leave, never marked as leave days and
 * never paid as working days — so the three screens cannot disagree.
 */
class WorkCalendar
{
    /** Holiday dates in an inclusive range, as a Y-m-d keyed lookup set. */
    public static function holidaysBetween(string $from, string $to): array
    {
        $dates = Holiday::whereDate('day', '>=', $from)
            ->whereDate('day', '<=', $to)
            ->pluck('day')
            ->map(fn ($d) => substr((string) $d, 0, 10))
            ->all();

        return array_fill_keys($dates, true);
    }

    /** @param array<string,bool> $holidays Set returned by holidaysBetween(). */
    public static function isWorkingDay(Carbon $day, array $holidays = []): bool
    {
        return ! $day->isWeekend() && ! isset($holidays[$day->toDateString()]);
    }

    /** Weekdays minus holidays in an inclusive range; 0 when reversed. */
    public static function workingDaysBetween(Carbon|string $from, Carbon|string $to): int
    {
        $start = Carbon::parse($from)->startOfDay();
        $end = Carbon::parse($to)->startOfDay();
        if ($end->lt($start)) {
            return 0;
        }
        $holidays = self::holidaysBetween($start->toDateString(), $end->toDateString());
        $n = 0;
        for ($d = $start->copy(); $d->lte($end); $d->addDay()) {
            if (self::isWorkingDay($d, $holidays)) {
                $n++;
            }
        }

        return $n;
    }
}
