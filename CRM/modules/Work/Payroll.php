<?php

namespace Modules\Work;

use Illuminate\Database\Eloquent\Model;

class Payroll extends Model
{
    protected $fillable = ['month', 'status', 'finalized_by', 'finalized_at'];

    protected $casts = ['month' => 'date', 'finalized_at' => 'datetime'];

    public function slips()
    {
        return $this->hasMany(Payslip::class);
    }

    public function label(): string
    {
        return $this->month->format('F Y');
    }

    /** Weekdays in the month minus company holidays. */
    public static function workingDays(string $month): int
    {
        $start = \Carbon\Carbon::parse($month)->startOfMonth();
        $end = $start->copy()->endOfMonth();

        return WorkCalendar::workingDaysBetween($start, $end);
    }
}
