<?php

namespace App\Console\Commands;

use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;

/**
 * Moves uploads that used to sit on the world-readable public disk into the
 * private disk. Only files still referenced by a record are touched, each is
 * copied first and the public copy is removed only after the copy succeeded.
 */
class PrivatizeFiles extends Command
{
    protected $signature = 'files:privatize {--dry-run : List what would move without changing anything}';

    protected $description = 'Move private uploads (documents, receipts, signatures, covers, attachments) off the public disk.';

    public function handle(): int
    {
        $paths = collect()
            ->merge(DB::table('documents')->select('path')->pluck('path'))
            ->merge(DB::table('documents')->whereNotNull('signature_path')->pluck('signature_path'))
            ->merge(DB::table('expenses')->whereNotNull('receipt_path')->pluck('receipt_path'))
            ->merge(DB::table('proposals')->whereNotNull('cover_path')->pluck('cover_path'))
            ->merge(DB::table('proposals')->whereNotNull('signature_path')->pluck('signature_path'))
            ->merge(DB::table('task_comments')->whereNotNull('file_path')->pluck('file_path'))
            ->filter()
            // Branding, avatars and product art are public by design (they
            // render on public invoice/proposal pages), even if a demo
            // document row happens to point at one.
            ->reject(fn ($p) => preg_match('#^(branding|avatars|products)/#', $p) === 1)
            ->unique()
            ->values();

        $dry = (bool) $this->option('dry-run');
        $moved = 0;
        $skipped = 0;
        foreach ($paths as $path) {
            if (Storage::disk('local')->exists($path)) {
                continue; // already private
            }
            if (! Storage::disk('public')->exists($path)) {
                $skipped++;

                continue;
            }
            if ($dry) {
                $this->line('would move '.$path);
                $moved++;

                continue;
            }
            $stream = Storage::disk('public')->readStream($path);
            if ($stream === null || Storage::disk('local')->writeStream($path, $stream) !== true) {
                if (is_resource($stream)) {
                    fclose($stream);
                }
                $this->warn('could not copy '.$path);
                $skipped++;

                continue;
            }
            if (is_resource($stream)) {
                fclose($stream);
            }
            Storage::disk('public')->delete($path);
            $moved++;
        }
        $this->info(($dry ? 'Would move ' : 'Moved ').$moved.' file(s); '.$skipped.' referenced file(s) were missing.');

        return self::SUCCESS;
    }
}
