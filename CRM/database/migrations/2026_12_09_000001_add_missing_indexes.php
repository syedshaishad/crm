<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Third index pass: columns used by list filters, aggregates and eager loads
 * that the first two passes did not cover. MySQL creates an implicit index for
 * every foreign key, but SQLite does not, so these guards skip anything the
 * database already indexes by columns (not just by name).
 */
return new class extends Migration
{
    /** table => list of column sets */
    private array $indexes = [
        'projects' => [
            ['client_id'],
            ['status'],
            ['due_date'],
        ],
        'tasks' => [
            ['project_id'],
            ['client_id'],
            ['assigned_to'],
        ],
        'task_times' => [
            ['task_id', 'invoice_id'],
        ],
        'task_checklists' => [
            ['task_id'],
        ],
        'project_feedback' => [
            ['project_id'],
        ],
        'leads' => [
            ['follow_up_on'],
            ['assigned_to'],
        ],
        'amc_contracts' => [
            ['client_id'],
            ['product_id'],
            ['end_date'],
        ],
        'delivery_challans' => [
            ['client_id'],
            ['invoice_id'],
            ['status'],
        ],
        'documents' => [
            ['linkable_type', 'linkable_id'],
        ],
        'client_requests' => [
            ['status', 'created_at'],
            ['assigned_to'],
        ],
    ];

    public function up(): void
    {
        foreach ($this->indexes as $table => $groups) {
            if (! Schema::hasTable($table)) {
                continue;
            }
            foreach ($groups as $columns) {
                foreach ($columns as $column) {
                    if (! Schema::hasColumn($table, $column)) {
                        continue 2;
                    }
                }
                $name = $this->name($table, $columns);
                if (Schema::hasIndex($table, $columns) || Schema::hasIndex($table, $name)) {
                    continue;
                }
                Schema::table($table, fn (Blueprint $t) => $t->index($columns, $name));
            }
        }
    }

    public function down(): void
    {
        foreach ($this->indexes as $table => $groups) {
            if (! Schema::hasTable($table)) {
                continue;
            }
            foreach ($groups as $columns) {
                $name = $this->name($table, $columns);
                if (! Schema::hasIndex($table, $name)) {
                    continue;
                }
                try {
                    Schema::table($table, fn (Blueprint $t) => $t->dropIndex($name));
                } catch (Throwable $e) {
                    // A foreign key may rely on it on MySQL; keeping it is harmless.
                }
            }
        }
    }

    private function name(string $table, array $columns): string
    {
        return $table.'_'.implode('_', $columns).'_index';
    }
};
