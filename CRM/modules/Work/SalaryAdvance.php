<?php

namespace Modules\Work;

use App\Models\User;
use Illuminate\Database\Eloquent\Model;

class SalaryAdvance extends Model
{
    protected $fillable = ['user_id', 'kind', 'amount', 'dated', 'note', 'created_by'];

    protected $casts = ['dated' => 'date', 'amount' => 'float'];

    public function user()
    {
        return $this->belongsTo(User::class);
    }

    /** Still owed by a staffer (advances minus recoveries). */
    public static function balance(int $userId): float
    {
        return (float) (self::balances([$userId])[$userId] ?? 0);
    }

    /** Net balance per user id in one grouped query: [user_id => balance]. */
    public static function balances(iterable $userIds): array
    {
        $ids = collect($userIds)->map(fn ($v) => (int) $v)->unique()->values()->all();
        if (! $ids) {
            return [];
        }

        return self::whereIn('user_id', $ids)
            ->selectRaw("user_id, SUM(CASE WHEN kind = 'recovery' THEN -amount ELSE amount END) as net")
            ->groupBy('user_id')
            ->pluck('net', 'user_id')
            ->mapWithKeys(fn ($v, $id) => [(int) $id => round((float) $v, 2)])
            ->all();
    }
}
