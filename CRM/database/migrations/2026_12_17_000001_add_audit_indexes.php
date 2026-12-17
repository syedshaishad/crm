<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Fourth index pass (audit batch): FK columns SQLite does not index
 * implicitly, plus the columns the list screens filter/aggregate on.
 * Guards skip column groups whose table or columns do not exist.
 */
return new class extends Migration
{
    private array $indexes = [
        'invoice_items' => [['invoice_id']],
        'proposal_items' => [['proposal_id']],
        'delivery_challan_items' => [['delivery_challan_id']],
        'purchase_order_items' => [['purchase_order_id']],
        'tds_entries' => [['invoice_id'], ['expense_id'], ['client_id', 'kind'], ['fy', 'deducted_on']],
        'stock_entries' => [['product_id', 'type'], ['reference']],
        'expiry_documents' => [['valid_to'], ['category']],
        'leaves' => [['user_id', 'status']],
        'overtime_entries' => [['user_id', 'status']],
        'reimbursements' => [['user_id', 'status']],
        'bonuses' => [['user_id', 'status']],
        'staff_loans' => [['user_id', 'status']],
        'field_visits' => [['user_id', 'check_in_at']],
        'salary_advances' => [['user_id', 'dated']],
        'payslips' => [['user_id']],
        'loan_repayments' => [['loan_id']],
        'pdc_cheques' => [['status', 'cheque_date'], ['client_id'], ['invoice_id']],
        'delivery_routes' => [['status', 'route_date']],
        'invoice_call_logs' => [['invoice_id']],
        'reminder_logs' => [['invoice_id'], ['status']],
        'proposal_followup_logs' => [['proposal_id']],
        'webhook_deliveries' => [['status']],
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
