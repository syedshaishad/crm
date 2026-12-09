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
    private const HOLIDAY_KEY = 'work.holiday_days';

    /** Holiday dates in an inclusive range, as a Y-m-d keyed lookup set. */
    public static function holidaysBetween(string $from, string $to): array
    {
        // Container-scoped, so it is shared within one request but never
        // leaks into the next one (or the next queue job / test).
        if (! app()->bound(self::HOLIDAY_KEY)) {
            app()->scoped(self::HOLIDAY_KEY, fn () => Holiday::pluck('day')
                ->map(fn ($d) => substr((string) $d, 0, 10))
                ->all());
        }

        // Y-m-d strings compare correctly as plain strings.
        return array_fill_keys(
            array_filter(app(self::HOLIDAY_KEY), fn ($d) => $d >= $from && $d <= $to),
            true
        );
    }

    /** Drop memoised lookups; call after a holiday is added or removed. */
    public static function flush(): void
    {
        if (app()->bound(self::HOLIDAY_KEY)) {
            app()->forgetInstance(self::HOLIDAY_KEY);
        }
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
