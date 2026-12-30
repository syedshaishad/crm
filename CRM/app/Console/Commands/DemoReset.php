<?php

namespace App\Console\Commands;

use App\Models\User;
use App\Support\DemoServerSeeder;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Facades\Storage;

/**
 * Hourly demo-server reset: wipe every business table back to the seeded
 * demo dataset and flush sessions so every visitor starts clean.
 *
 * Safety: refuses to run unless DEMO_MODE=true, preserves the settings
 * table (company/tax configuration) and re-creates the demo logins, and
 * never touches licence files (they live outside the database).
 */
class DemoReset extends Command
{
    protected $signature = 'demo:reset';

    protected $description = 'Reset a demo server back to its seeded dataset (DEMO_MODE only).';

    /** Tables that survive the wipe. */
    private array $preserve = ['migrations', 'settings', 'users'];

    public function handle(): int
    {
        if (! config('demo.enabled')) {
            $this->error('Demo mode is disabled (DEMO_MODE is not true). Refusing to reset anything.');

            return self::FAILURE;
        }

        $tables = collect(Schema::getTables())
            ->map(fn ($t) => is_array($t) ? ($t['name'] ?? null) : ($t->name ?? null))
            ->filter()
            ->reject(fn ($name) => in_array($name, $this->preserve, true))
            ->values();

        Schema::disableForeignKeyConstraints();
        try {
            foreach ($tables as $table) {
                DB::table($table)->truncate();
            }
        } finally {
            Schema::enableForeignKeyConstraints();
        }

        // Only the demo logins survive; visitors' sessions/tokens are gone
        // with the truncated tables above, so everyone re-authenticates.
        $demoEmails = [
            config('demo.email', 'demo@demo.local'),
            config('demo.admin_email', 'demo-admin@demo.local'),
            config('demo.manager_email', 'demo-manager@demo.local'),
        ];
        User::whereNotIn('email', $demoEmails)->delete();

        Cache::flush();

        // Uploads from the last hour (documents, receipts, avatars) go too;
        // the guarded private disk holds visitor uploads, the public disk
        // holds the owner's logo/site files and is left alone.
        try {
            $private = Storage::disk('local');
            if ($private->exists('')) {
                $private->delete($private->allFiles());
            }
        } catch (\Throwable) {
            // Best effort: a locked file must not fail the whole reset.
        }

        // The seeder lives in app/Support (not database/seeders) because the
        // release package ships migrations only — seeders never reach a
        // production install, but this one must.
        (new DemoServerSeeder)->run();
        $this->info("Demo reset complete ({$tables->count()} tables wiped and re-seeded).");

        return self::SUCCESS;
    }
}
