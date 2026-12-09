<?php

namespace Modules\Work;

use Illuminate\Database\Eloquent\Model;

class Holiday extends Model
{
    protected $fillable = ['day', 'name'];

    protected $casts = ['day' => 'date'];

    protected static function booted(): void
    {
        // Any write invalidates WorkCalendar's per-request memo, wherever it came from.
        static::saved(fn () => WorkCalendar::flush());
        static::deleted(fn () => WorkCalendar::flush());
    }
}
