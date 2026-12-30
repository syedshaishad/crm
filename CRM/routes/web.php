<?php

use App\Http\Controllers\ActivityController;
use App\Http\Controllers\Api\V1\ApiTokenController;
use App\Http\Controllers\ClientRequestController;
use App\Http\Controllers\ClientUserController;
use App\Http\Controllers\DashboardController;
use App\Http\Controllers\ImportExportController;
use App\Http\Controllers\NotificationsController;
use App\Http\Controllers\PushSubscriptionController;
use App\Http\Controllers\SavedViewController;
use App\Http\Controllers\SearchController;
use App\Http\Controllers\TrashController;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Route;
use Illuminate\Support\Facades\Storage;
use Modules\Clients\Http\ClientController;
use Modules\Challans\Http\DeliveryChallanController;
use Modules\Amc\Http\AmcContractController;
use Modules\Cheques\Http\PdcChequeController;
use Modules\Challans\Http\DeliveryRouteController;
use Modules\Petty\Http\PettyEntryController;
use Modules\Petty\Http\DayCloseController;
use Modules\Work\Http\SalaryAdvanceController;
use Modules\Billing\Http\AssetController;
use Modules\Work\Http\AttendanceController;
use Modules\Expiry\Http\ExpiryDocumentController;
use Modules\Documents\Http\DocumentController;
use Modules\Expenses\Http\ExpenseController;
use Modules\Installer\Http\InstallController;
use Modules\Invoices\Http\CreditNoteController;
use Modules\Invoices\Http\InvoiceController;
use Modules\Leads\Http\LeadsController;
use Modules\Payments\Http\PaymentController;
use Modules\Products\Http\ProductController;
use Modules\Projects\Http\ProjectController;
use Modules\Purchases\Http\PurchaseOrderController;
use Modules\Proposals\Http\ProposalController;
use Modules\Reports\Http\ReportController;
use Modules\Renewals\Http\RenewalsController;
use Modules\Settings\Http\SettingsController;
use Modules\Settings\Http\UsersController;
use Modules\Tasks\Http\TaskController;

/*
|--------------------------------------------------------------------------
| Installer (only while NOT installed)
|--------------------------------------------------------------------------
*/
Route::middleware('not.installed')->prefix('install')->name('installer.')->group(function () {
    Route::get('/', [InstallController::class, 'welcome'])->name('welcome');
    Route::get('/requirements', [InstallController::class, 'requirements'])->name('requirements');
    Route::get('/database', [InstallController::class, 'database'])->name('database');
    Route::post('/database', [InstallController::class, 'databaseStore'])->name('database.store');
    Route::get('/admin', [InstallController::class, 'admin'])->name('admin');
    Route::post('/admin', [InstallController::class, 'adminStore'])->name('admin.store');
    Route::get('/company', [InstallController::class, 'company'])->name('company');
    Route::post('/company', [InstallController::class, 'companyStore'])->name('company.store');
    Route::get('/mail', [InstallController::class, 'mail'])->name('mail');
    Route::post('/mail', [InstallController::class, 'mailStore'])->name('mail.store');
    Route::get('/integrations', [InstallController::class, 'integrations'])->name('integrations');
    Route::post('/integrations', [InstallController::class, 'integrationsStore'])->name('integrations.store');
    Route::get('/license', [InstallController::class, 'license'])->name('license');
    Route::post('/license', [InstallController::class, 'licenseStore'])->name('license.store');
    Route::get('/finish', [InstallController::class, 'finish'])->name('finish');
    Route::post('/complete', [InstallController::class, 'complete'])->name('complete');
});

/*
|--------------------------------------------------------------------------
| Public demo entry (only does anything when DEMO_MODE=true)
|--------------------------------------------------------------------------
| One shared visitor login + landing page. The hourly demo:reset schedule
| wipes all demo data, so anything a visitor changes disappears within the
| hour; DemoGuard blocks licence/settings/user areas for that account.
*/
Route::middleware('installed')->group(function () {
    Route::get('/demo', fn () => view('demo.landing'))->name('demo.landing');
    Route::post('/demo/login', function (Request $r) {
        if (! config('demo.enabled')) {
            abort(404);
        }
        $user = \App\Models\User::where('email', config('demo.email', 'demo@demo.local'))->first();
        abort_unless($user && $user->is_active, 404, 'Demo login is not set up yet.');
        \Illuminate\Support\Facades\Auth::login($user);
        $r->session()->regenerate();

        return redirect()->intended('/');
    })->middleware(['guest', 'throttle:10,1'])->name('demo.login');
});

/*
|--------------------------------------------------------------------------
| App (only when installed; license gate where enforcement enabled)
|--------------------------------------------------------------------------
*/
Route::middleware(['installed', 'license'])->group(function () {
    Route::get('/', [DashboardController::class, 'index'])->middleware('auth')->name('dashboard');
    Route::get('/money', [DashboardController::class, 'money'])->middleware('auth')->name('dashboard.money');
    Route::get('/work', [DashboardController::class, 'work'])->middleware('auth')->name('dashboard.work');
    Route::get('/cashflow', [DashboardController::class, 'cashflow'])->middleware('auth')->name('dashboard.cashflow');

    Route::middleware(['auth', 'module', 'demo.guard'])->group(function () {
        Route::get('search', [SearchController::class, 'index'])->name('search');
        Route::get('saved-views', [SavedViewController::class, 'index'])->name('saved-views.index');
        Route::post('saved-views', [SavedViewController::class, 'store'])->name('saved-views.store');
        Route::post('saved-views/{savedView}/default', [SavedViewController::class, 'makeDefault'])->name('saved-views.default');
        Route::delete('saved-views/{savedView}', [SavedViewController::class, 'destroy'])->name('saved-views.destroy');
        Route::get('activity', [ActivityController::class, 'index'])->name('activity.index');
        Route::get('notifications', [NotificationsController::class, 'index'])->name('notifications.index');
        Route::post('notifications/{id}/read', [NotificationsController::class, 'markRead'])->name('notifications.read');
        Route::post('notifications/read-all', [NotificationsController::class, 'markAllRead'])->name('notifications.readAll');
        Route::get('push/public-key', [PushSubscriptionController::class, 'publicKey'])->name('push.publicKey');
        Route::post('push/subscriptions', [PushSubscriptionController::class, 'store'])->name('push.subscribe');
        Route::delete('push/subscriptions', [PushSubscriptionController::class, 'destroy'])->name('push.unsubscribe');
        Route::post('push/test', [PushSubscriptionController::class, 'test'])->name('push.test');
        Route::get('import', [ImportExportController::class, 'importForm'])->name('import.index');
        Route::post('import', [ImportExportController::class, 'importStore'])->name('import.store');
        Route::get('export/{type}', [ImportExportController::class, 'export'])->name('export.csv');
        Route::post('sync/rotate', [ImportExportController::class, 'rotateFeed'])->name('sync.rotate');
        Route::get('trash', [TrashController::class, 'index'])->name('trash.index');
        Route::post('trash/{type}/{id}/restore', [TrashController::class, 'restore'])->name('trash.restore');
        Route::delete('trash/{type}/{id}', [TrashController::class, 'destroy'])->name('trash.destroy');
        Route::resource('clients', ClientController::class);
        Route::get('clients/{client}/ledger', [ClientController::class, 'ledger'])->name('clients.ledger');
        Route::get('clients/{client}/ledger/export', [ClientController::class, 'ledgerExport'])->name('clients.ledger.export');
        Route::post('clients/{client}/statement', [ClientController::class, 'statement'])->name('clients.statement');
        Route::post('clients/bulk', [ClientController::class, 'bulk'])->name('clients.bulk');
        Route::post('clients/{client}/users', [ClientUserController::class, 'store'])->name('clients.users.store');
        Route::get('clients/{client}/prices', [ClientController::class, 'prices'])->name('clients.prices');
        Route::post('clients/{client}/prices', [ClientController::class, 'priceStore'])->name('clients.prices.store');
        Route::delete('clients/{client}/prices/{price}', [ClientController::class, 'priceDestroy'])->name('clients.prices.destroy');
        Route::post('clients/{client}/users/{user}/toggle', [ClientUserController::class, 'toggle'])->name('clients.users.toggle');
        Route::delete('clients/{client}/users/{user}', [ClientUserController::class, 'destroy'])->name('clients.users.destroy');
        Route::resource('leads', LeadsController::class)->except(['show']);
        Route::post('leads/{lead}/convert', [LeadsController::class, 'convert'])->name('leads.convert');
        Route::post('leads/{lead}/move', [LeadsController::class, 'move'])->name('leads.move');
        Route::post('leads/{lead}/bump', [LeadsController::class, 'bump'])->name('leads.bump');
        Route::post('leads/bulk', [LeadsController::class, 'bulk'])->name('leads.bulk');
        Route::resource('projects', ProjectController::class);
        Route::post('projects/bulk', [ProjectController::class, 'bulk'])->name('projects.bulk');
        Route::post('projects/{project}/bill-time', [ProjectController::class, 'billTime'])->name('projects.billTime');
        Route::get('quality', [\Modules\Projects\Http\QualityController::class, 'index'])->name('quality.index');        Route::post('quality/incidents', [\Modules\Projects\Http\QualityController::class, 'incidentStore'])->name('quality.incidents.store');
        Route::put('quality/incidents/{incident}', [\Modules\Projects\Http\QualityController::class, 'incidentUpdate'])->name('quality.incidents.update');
        Route::delete('quality/incidents/{incident}', [\Modules\Projects\Http\QualityController::class, 'incidentDestroy'])->name('quality.incidents.destroy');
        Route::post('quality/improvements', [\Modules\Projects\Http\QualityController::class, 'improvementStore'])->name('quality.improvements.store');
        Route::post('quality/improvements/{improvement}/move', [\Modules\Projects\Http\QualityController::class, 'improvementMove'])->name('quality.improvements.move');
        Route::delete('quality/improvements/{improvement}', [\Modules\Projects\Http\QualityController::class, 'improvementDestroy'])->name('quality.improvements.destroy');
        Route::get('automations', [\Modules\Projects\Http\AutomationController::class, 'index'])->name('automations.index');
        Route::post('automations', [\Modules\Projects\Http\AutomationController::class, 'store'])->name('automations.store');
        Route::post('automations/{rule}/toggle', [\Modules\Projects\Http\AutomationController::class, 'toggle'])->name('automations.toggle');
        Route::delete('automations/{rule}', [\Modules\Projects\Http\AutomationController::class, 'destroy'])->name('automations.destroy');
        Route::post('automations/run-now', [\Modules\Projects\Http\AutomationController::class, 'runNow'])->name('automations.run');
        Route::get('meetings', [\Modules\Projects\Http\MeetingController::class, 'index'])->name('meetings.index');
        Route::post('meetings', [\Modules\Projects\Http\MeetingController::class, 'store'])->name('meetings.store');
        Route::put('meetings/{meeting}/notes', [\Modules\Projects\Http\MeetingController::class, 'notes'])->name('meetings.notes');
        Route::delete('meetings/{meeting}', [\Modules\Projects\Http\MeetingController::class, 'destroy'])->name('meetings.destroy');
        Route::get('knowledge', [\Modules\Projects\Http\ArticleController::class, 'index'])->name('knowledge.index');
        Route::post('knowledge', [\Modules\Projects\Http\ArticleController::class, 'store'])->name('knowledge.store');
        Route::get('knowledge/{article}', [\Modules\Projects\Http\ArticleController::class, 'show'])->name('knowledge.show');
        Route::put('knowledge/{article}', [\Modules\Projects\Http\ArticleController::class, 'update'])->name('knowledge.update');
        Route::post('knowledge/{article}/pin', [\Modules\Projects\Http\ArticleController::class, 'pin'])->name('knowledge.pin');
        Route::delete('knowledge/{article}', [\Modules\Projects\Http\ArticleController::class, 'destroy'])->name('knowledge.destroy');
        Route::resource('products', ProductController::class)->except(['show']);
        Route::post('products/bulk', [ProductController::class, 'bulk'])->name('products.bulk');
        Route::get('products/{product}/stock', [ProductController::class, 'stock'])->name('products.stock');
        Route::post('products/{product}/stock', [ProductController::class, 'stockStore'])->name('products.stock.store');
        Route::post('products/{product}/audit', [ProductController::class, 'stockAudit'])->name('products.stock.audit');
        Route::delete('products/{product}/stock/{entry}', [ProductController::class, 'stockDestroy'])->name('products.stock.destroy');
        Route::resource('tasks', TaskController::class)->except(['show']);
        Route::post('tasks/{task}/toggle', [TaskController::class, 'toggle'])->name('tasks.toggle');
        Route::post('tasks/{task}/move', [TaskController::class, 'move'])->name('tasks.move');
        Route::post('tasks/bulk', [TaskController::class, 'bulk'])->name('tasks.bulk');
        Route::post('tasks/{task}/comments', [TaskController::class, 'commentStore'])->name('tasks.comments.store');
        Route::post('tasks/{task}/time', [TaskController::class, 'timeStore'])->name('tasks.time.store');
        Route::post('tasks/{task}/checklist', [TaskController::class, 'checklistStore'])->name('tasks.checklist.store');
        Route::post('tasks/{task}/handover', [TaskController::class, 'handover'])->name('tasks.handover');
        Route::post('tasks/{task}/deps', [TaskController::class, 'depStore'])->name('tasks.deps.store');
        Route::delete('task-deps/{dep}', [TaskController::class, 'depDestroy'])->name('tasks.deps.destroy');
        Route::post('tasks/{task}/share', [TaskController::class, 'shareLink'])->name('tasks.share');
        Route::post('tasks/from-template', [TaskController::class, 'fromTemplate'])->name('tasks.fromTemplate');
        Route::post('tasks/{task}/apply-checklist', [TaskController::class, 'applyChecklist'])->name('tasks.applyChecklist');
        Route::get('task-templates', [TaskController::class, 'templates'])->name('tasks.templates');
        Route::post('task-templates', [TaskController::class, 'templateStore'])->name('tasks.templates.store');
        Route::delete('task-templates/{template}', [TaskController::class, 'templateDestroy'])->name('tasks.templates.destroy');
        Route::post('checklist-templates', [TaskController::class, 'checklistTemplateStore'])->name('tasks.checklistTemplates.store');
        Route::delete('checklist-templates/{template}', [TaskController::class, 'checklistTemplateDestroy'])->name('tasks.checklistTemplates.destroy');        Route::delete('task-times/{time}', [TaskController::class, 'timeDestroy'])->name('tasks.time.destroy');
        Route::post('task-checklist/{item}/toggle', [TaskController::class, 'checklistToggle'])->name('tasks.checklist.toggle');
        Route::delete('task-checklist/{item}', [TaskController::class, 'checklistDestroy'])->name('tasks.checklist.destroy');
        Route::get('attendance', [AttendanceController::class, 'index'])->name('attendance.index');
        Route::post('attendance', [AttendanceController::class, 'store'])->name('attendance.store');
        Route::get('leaves', [\Modules\Work\Http\LeaveController::class, 'index'])->name('leaves.index');
        Route::post('leaves', [\Modules\Work\Http\LeaveController::class, 'store'])->name('leaves.store');
        Route::post('leaves/{leave}/decide', [\Modules\Work\Http\LeaveController::class, 'decide'])->name('leaves.decide');
        Route::delete('leaves/{leave}', [\Modules\Work\Http\LeaveController::class, 'destroy'])->name('leaves.destroy');
        Route::get('shifts', [\Modules\Work\Http\ShiftController::class, 'index'])->name('shifts.index');
        Route::post('shifts', [\Modules\Work\Http\ShiftController::class, 'store'])->name('shifts.store');
        Route::delete('shifts/{shift}', [\Modules\Work\Http\ShiftController::class, 'destroy'])->name('shifts.destroy');
        Route::get('appraisals', [\Modules\Work\Http\AppraisalController::class, 'index'])->name('appraisals.index');
        Route::get('hr', [\Modules\Work\Http\HrController::class, 'index'])->name('hr.index');
        // HR people directory + per-employee profile (no clash with 'hr' above).
        Route::get('hr/people', [\Modules\Work\Http\PeopleController::class, 'index'])->name('hr.people');
        Route::get('hr/people/{user}', [\Modules\Work\Http\PeopleController::class, 'show'])->name('hr.people.show');
        // Employee self-service payslips (own slips only, no billing perm needed).
        Route::get('my/payslips', [\Modules\Work\Http\MyPayslipController::class, 'index'])->name('my.payslips');
        Route::get('my/payslips/{payslip}', [\Modules\Work\Http\MyPayslipController::class, 'show'])->name('my.payslip');
        Route::post('appraisals', [\Modules\Work\Http\AppraisalController::class, 'store'])->name('appraisals.store');
        Route::delete('appraisals/{appraisal}', [\Modules\Work\Http\AppraisalController::class, 'destroy'])->name('appraisals.destroy');
        Route::get('team-load', [\Modules\Work\Http\TeamController::class, 'load'])->name('team.load');
        Route::post('team-rebalance', [\Modules\Work\Http\TeamController::class, 'rebalance'])->name('team.rebalance');
        Route::get('skills', [\Modules\Work\Http\SkillsController::class, 'index'])->name('skills.index');
        Route::post('skills', [\Modules\Work\Http\SkillsController::class, 'storeSkill'])->name('skills.store');
        Route::delete('skills/{skill}', [\Modules\Work\Http\SkillsController::class, 'destroySkill'])->name('skills.destroy');
        Route::post('skills/rate', [\Modules\Work\Http\SkillsController::class, 'rate'])->name('skills.rate');
        Route::delete('skills-rating/{userSkill}', [\Modules\Work\Http\SkillsController::class, 'unrate'])->name('skills.unrate');
        Route::post('skills/train', [\Modules\Work\Http\SkillsController::class, 'train'])->name('skills.train');
        Route::get('field', [\Modules\Work\Http\FieldController::class, 'index'])->name('field.index');
        Route::post('field/checkin', [\Modules\Work\Http\FieldController::class, 'checkin'])->name('field.checkin');
        Route::post('field/{visit}/checkout', [\Modules\Work\Http\FieldController::class, 'checkout'])->name('field.checkout');
        Route::get('voice', [\Modules\Work\Http\VoiceController::class, 'index'])->name('voice.index');
        Route::post('voice/suggest', [\Modules\Work\Http\VoiceController::class, 'suggest'])->name('voice.suggest');
        Route::post('voice/{suggestion}/review', [\Modules\Work\Http\VoiceController::class, 'review'])->name('voice.review');
        Route::post('voice/poll', [\Modules\Work\Http\VoiceController::class, 'poll'])->name('voice.poll');
        Route::post('voice/poll/{poll}/vote', [\Modules\Work\Http\VoiceController::class, 'vote'])->name('voice.vote');
        Route::delete('task-comments/{comment}', [TaskController::class, 'commentDestroy'])->name('tasks.comments.destroy');
        Route::resource('invoices', InvoiceController::class)->only(['index', 'create', 'store', 'show', 'edit', 'update', 'destroy']);
        Route::post('invoices/{invoice}/sent', [InvoiceController::class, 'markSent'])->name('invoices.sent');
        Route::get('invoices-recurring', [InvoiceController::class, 'recurringIndex'])->name('invoices.recurring');
        Route::post('invoices/{invoice}/recurring', [InvoiceController::class, 'recurringStore'])->name('invoices.recurring.store');
        Route::post('recurring/{profile}/toggle', [InvoiceController::class, 'recurringToggle'])->name('recurring.toggle');
        Route::post('recurring/{profile}/cancel', [InvoiceController::class, 'recurringCancel'])->name('recurring.cancel');
        Route::post('recurring/{profile}/autosend', [InvoiceController::class, 'recurringAutoSend'])->name('recurring.autosend');
        Route::delete('recurring/{profile}', [InvoiceController::class, 'recurringDestroy'])->name('recurring.destroy');
        Route::get('credit-notes', [CreditNoteController::class, 'index'])->name('credits.index');
        Route::get('credit-notes/create', [CreditNoteController::class, 'create'])->name('credits.create');
        Route::post('credit-notes', [CreditNoteController::class, 'store'])->name('credits.store');
        Route::get('credit-notes/{creditNote}', [CreditNoteController::class, 'show'])->name('credits.show');
        Route::post('credit-notes/{creditNote}/apply', [CreditNoteController::class, 'apply'])->name('credits.apply');
        Route::delete('credit-notes/{creditNote}', [CreditNoteController::class, 'destroy'])->name('credits.destroy');
        Route::post('proposals', [ProposalController::class, 'store'])->name('proposals.store');
        Route::get('proposals', [ProposalController::class, 'index'])->name('proposals.index');
        Route::get('proposals/create', [ProposalController::class, 'create'])->name('proposals.create');
        Route::get('proposals/{proposal}', [ProposalController::class, 'show'])->name('proposals.show');
        Route::get('proposals/{proposal}/edit', [ProposalController::class, 'edit'])->name('proposals.edit');
        Route::put('proposals/{proposal}', [ProposalController::class, 'update'])->name('proposals.update');
        Route::patch('proposals/{proposal}', [ProposalController::class, 'update']);
        Route::delete('proposals/{proposal}', [ProposalController::class, 'destroy'])->name('proposals.destroy');
        Route::post('proposals/{proposal}/send', [ProposalController::class, 'send'])->name('proposals.send');
        Route::post('proposals/{proposal}/convert', [ProposalController::class, 'convert'])->name('proposals.convert');
        Route::post('proposals/{proposal}/email', [ProposalController::class, 'email'])->name('proposals.email');
        Route::post('proposals/{proposal}/followup', [ProposalController::class, 'followup'])->name('proposals.followup');
        Route::get('proposals/{proposal}/pitch', [ProposalController::class, 'pitch'])->name('proposals.pitch');
        Route::post('proposals/{proposal}/duplicate', [ProposalController::class, 'duplicate'])->name('proposals.duplicate');
        Route::post('proposals/{proposal}/start-project', [ProposalController::class, 'startProject'])->name('proposals.startProject');
        Route::post('proposals/{proposal}/reply', [ProposalController::class, 'staffReply'])->name('proposals.reply');
        Route::post('proposals/{proposal}/accept-offline', [ProposalController::class, 'acceptOffline'])->name('proposals.acceptOffline');
        Route::post('proposals/{proposal}/decline-offline', [ProposalController::class, 'declineOffline'])->name('proposals.declineOffline');
        Route::get('proposals/{proposal}/compare', [ProposalController::class, 'compare'])->name('proposals.compare');
        Route::get('proposals-templates', [\Modules\Proposals\Http\ProposalTemplateController::class, 'index'])->name('proposals.templates');
        Route::post('proposals/{proposal}/save-template', [\Modules\Proposals\Http\ProposalTemplateController::class, 'saveAs'])->name('proposals.templates.save');
        Route::post('proposals-templates/{template}/use', [\Modules\Proposals\Http\ProposalTemplateController::class, 'use'])->name('proposals.templates.use');
        Route::delete('proposals-templates/{template}', [\Modules\Proposals\Http\ProposalTemplateController::class, 'destroy'])->name('proposals.templates.destroy');
        Route::resource('challans', DeliveryChallanController::class);
        Route::post('challans/{challan}/issue', [DeliveryChallanController::class, 'issue'])->name('challans.issue');
        Route::resource('routes', DeliveryRouteController::class)->parameters(['routes' => 'route'])->only(['index', 'create', 'store', 'show', 'destroy']);
        Route::post('routes/{route}/stops/{stop}/move', [DeliveryRouteController::class, 'move'])->name('routes.move');
        Route::post('routes/{route}/stops/{stop}/toggle', [DeliveryRouteController::class, 'toggle'])->name('routes.toggle');
        Route::resource('amc', AmcContractController::class)->parameters(['amc' => 'amcContract']);
        Route::post('amc/{amcContract}/renew', [AmcContractController::class, 'renew'])->name('amc.renew');
        Route::resource('expiry', ExpiryDocumentController::class)->parameters(['expiry' => 'expiryDocument']);
        Route::post('expiry/{expiryDocument}/renew', [ExpiryDocumentController::class, 'renew'])->name('expiry.renew');
        Route::get('renewals', [RenewalsController::class, 'index'])->name('renewals.index');
        Route::post('renewals/sync', [RenewalsController::class, 'sync'])->name('renewals.sync');
        Route::post('renewals/{renewal}/draft', [RenewalsController::class, 'draft'])->name('renewals.draft');
        Route::post('renewals/{renewal}/mark', [RenewalsController::class, 'mark'])->name('renewals.mark');
        Route::get('client-requests', [ClientRequestController::class, 'index'])->name('client-requests.index');
        Route::get('client-requests/{clientRequest}', [ClientRequestController::class, 'show'])->name('client-requests.show');
        Route::post('client-requests/{clientRequest}/reply', [ClientRequestController::class, 'reply'])->name('client-requests.reply');
        Route::post('client-requests/{clientRequest}/status', [ClientRequestController::class, 'status'])->name('client-requests.status');
        Route::post('invoices/{invoice}/email', [InvoiceController::class, 'sendEmail'])->name('invoices.email');
        Route::post('invoices/{invoice}/whatsapp', [InvoiceController::class, 'whatsapp'])->name('invoices.whatsapp');
        Route::post('invoices/{invoice}/tds', [InvoiceController::class, 'claimTds'])->name('invoices.tds.claim');
        Route::post('invoices/{invoice}/remind', [InvoiceController::class, 'remind'])->name('invoices.remind');
        Route::post('invoices/{invoice}/late-fee', [InvoiceController::class, 'applyLateFee'])->name('invoices.latefee');
        Route::post('invoices/{invoice}/advance', [InvoiceController::class, 'applyAdvance'])->name('invoices.advance');
        Route::post('invoices/{invoice}/duplicate', [InvoiceController::class, 'duplicate'])->name('invoices.duplicate');
        Route::post('invoices/bulk-email', [InvoiceController::class, 'bulkEmail'])->name('invoices.bulkEmail');
        Route::post('invoices/{invoice}/call', [InvoiceController::class, 'logCall'])->name('invoices.call');
        Route::get('reminders', [InvoiceController::class, 'reminders'])->name('reminders.index');
        Route::post('invoices/{invoice}/link', [InvoiceController::class, 'publicLink'])->name('invoices.link');
        Route::post('payments/razorpay/order', [PaymentController::class, 'razorpayOrder'])->name('payments.razorpay.order');
        Route::resource('payments', PaymentController::class)->only(['index', 'create', 'store', 'show', 'destroy']);
        Route::get('payments-split', [PaymentController::class, 'split'])->name('payments.split');
        Route::post('payments-split', [PaymentController::class, 'splitStore'])->name('payments.splitStore');
        Route::post('invoices/{invoice}/writeoff', [InvoiceController::class, 'writeoff'])->name('invoices.writeoff');
        Route::resource('cheques', PdcChequeController::class)->parameters(['cheques' => 'cheque']);
        Route::post('cheques/{cheque}/deposit', [PdcChequeController::class, 'deposit'])->name('cheques.deposit');
        Route::post('cheques/{cheque}/clear', [PdcChequeController::class, 'clear'])->name('cheques.clear');
        Route::post('cheques/{cheque}/bounce', [PdcChequeController::class, 'bounce'])->name('cheques.bounce');
        Route::post('cheques/{cheque}/cancel', [PdcChequeController::class, 'cancel'])->name('cheques.cancel');
        Route::resource('petty', PettyEntryController::class)->parameters(['petty' => 'pettyEntry'])->only(['index', 'store', 'destroy']);
        Route::get('day-close', [DayCloseController::class, 'index'])->name('dayclose.index');
        Route::post('day-close', [DayCloseController::class, 'store'])->name('dayclose.store');
        Route::get('salary', [SalaryAdvanceController::class, 'index'])->name('salary.index');
        Route::post('salary', [SalaryAdvanceController::class, 'store'])->name('salary.store');
        Route::delete('salary/{advance}', [SalaryAdvanceController::class, 'destroy'])->name('salary.destroy');
        Route::get('payroll', [\Modules\Work\Http\PayrollController::class, 'index'])->name('payroll.index');
        Route::post('payroll/run', [\Modules\Work\Http\PayrollController::class, 'run'])->name('payroll.run');
        Route::get('payroll/{payroll}', [\Modules\Work\Http\PayrollController::class, 'show'])->name('payroll.show');
        Route::post('payroll/{payroll}/finalize', [\Modules\Work\Http\PayrollController::class, 'finalize'])->name('payroll.finalize');
        Route::delete('payroll/{payroll}', [\Modules\Work\Http\PayrollController::class, 'destroy'])->name('payroll.destroy');
        Route::get('payroll/{payroll}/slips/{payslip}', [\Modules\Work\Http\PayrollController::class, 'slip'])->name('payroll.slip');
        Route::get('structures', [\Modules\Work\Http\StructureController::class, 'index'])->name('structures.index');
        Route::post('structures', [\Modules\Work\Http\StructureController::class, 'store'])->name('structures.store');
        Route::delete('structures/{structure}', [\Modules\Work\Http\StructureController::class, 'destroy'])->name('structures.destroy');
        Route::get('holidays', [\Modules\Work\Http\HolidayController::class, 'index'])->name('holidays.index');
        Route::post('holidays', [\Modules\Work\Http\HolidayController::class, 'store'])->name('holidays.store');
        Route::delete('holidays/{holiday}', [\Modules\Work\Http\HolidayController::class, 'destroy'])->name('holidays.destroy');
        Route::get('overtime', [\Modules\Work\Http\OvertimeController::class, 'index'])->name('overtime.index');
        Route::post('overtime', [\Modules\Work\Http\OvertimeController::class, 'store'])->name('overtime.store');
        Route::post('overtime/{entry}/decide', [\Modules\Work\Http\OvertimeController::class, 'decide'])->name('overtime.decide');
        Route::delete('overtime/{entry}', [\Modules\Work\Http\OvertimeController::class, 'destroy'])->name('overtime.destroy');
        Route::get('loans', [\Modules\Work\Http\LoanController::class, 'index'])->name('loans.index');
        Route::post('loans', [\Modules\Work\Http\LoanController::class, 'store'])->name('loans.store');
        Route::delete('loans/{loan}', [\Modules\Work\Http\LoanController::class, 'destroy'])->name('loans.destroy');
        Route::get('bonuses', [\Modules\Work\Http\BonusController::class, 'index'])->name('bonuses.index');
        Route::post('bonuses', [\Modules\Work\Http\BonusController::class, 'store'])->name('bonuses.store');
        Route::post('bonuses/{bonus}/decide', [\Modules\Work\Http\BonusController::class, 'decide'])->name('bonuses.decide');
        Route::delete('bonuses/{bonus}', [\Modules\Work\Http\BonusController::class, 'destroy'])->name('bonuses.destroy');
        Route::get('reimbursements', [\Modules\Work\Http\ReimbursementController::class, 'index'])->name('reimbursements.index');
        Route::post('reimbursements', [\Modules\Work\Http\ReimbursementController::class, 'store'])->name('reimbursements.store');
        Route::post('reimbursements/{reimbursement}/decide', [\Modules\Work\Http\ReimbursementController::class, 'decide'])->name('reimbursements.decide');
        Route::delete('reimbursements/{reimbursement}', [\Modules\Work\Http\ReimbursementController::class, 'destroy'])->name('reimbursements.destroy');
        Route::get('exits', [\Modules\Work\Http\ExitController::class, 'index'])->name('exits.index');
        Route::post('exits', [\Modules\Work\Http\ExitController::class, 'store'])->name('exits.store');
        Route::post('exits/{exit}/complete', [\Modules\Work\Http\ExitController::class, 'complete'])->name('exits.complete');
        Route::delete('exits/{exit}', [\Modules\Work\Http\ExitController::class, 'destroy'])->name('exits.destroy');
        Route::get('fixed-assets', [AssetController::class, 'index'])->name('assets.index');
        Route::post('fixed-assets', [AssetController::class, 'store'])->name('assets.store');
        Route::delete('fixed-assets/{asset}', [AssetController::class, 'destroy'])->name('assets.destroy');
        Route::post('fixed-assets/{asset}/assign', [AssetController::class, 'assign'])->name('assets.assign');
        Route::post('payments/{payment}/link', [PaymentController::class, 'publicLink'])->name('payments.link');
        Route::post('payments/{payment}/email', [PaymentController::class, 'email'])->name('payments.email');
        Route::resource('expenses', ExpenseController::class);
        Route::post('expenses/{expense}/approve', [ExpenseController::class, 'approve'])->name('expenses.approve');
        Route::post('expenses/{expense}/reject', [ExpenseController::class, 'reject'])->name('expenses.reject');
        Route::resource('purchase-orders', PurchaseOrderController::class);
        Route::post('purchase-orders/{purchaseOrder}/send', [PurchaseOrderController::class, 'send'])->name('purchase-orders.send');
        Route::post('purchase-orders/{purchaseOrder}/receive', [PurchaseOrderController::class, 'receive'])->name('purchase-orders.receive');
        Route::get('expenses-recurring', [ExpenseController::class, 'recurringIndex'])->name('expenses.recurring');
        Route::post('expenses/{expense}/recurring', [ExpenseController::class, 'recurringStore'])->name('expenses.recurring.store');
        Route::post('expenses-recurring/{profile}/toggle', [ExpenseController::class, 'recurringToggle'])->name('expenses.recurring.toggle');
        Route::delete('expenses-recurring/{profile}', [ExpenseController::class, 'recurringDestroy'])->name('expenses.recurring.destroy');
        Route::get('reports', [ReportController::class, 'index'])->name('reports.index');
        Route::get('reports/export', [ReportController::class, 'export'])->name('reports.export');
        Route::get('reports/gstr1', [ReportController::class, 'gstr1'])->name('reports.gstr1');
        Route::get('reports/gstr1/export', [ReportController::class, 'gstr1Export'])->name('reports.gstr1.export');
        Route::get('reports/breakdown', [ReportController::class, 'breakdown'])->name('reports.breakdown');
        Route::get('reports/exports', [ReportController::class, 'exports'])->name('reports.exports');
        Route::get('reports/tds', [ReportController::class, 'tds'])->name('reports.tds');
        Route::get('reports/tds/export', [ReportController::class, 'tdsExport'])->name('reports.tds.export');
        Route::get('reports/tally', [ReportController::class, 'tally'])->name('reports.tally');
        Route::get('reports/proposals', [ReportController::class, 'proposals'])->name('reports.proposals');
        Route::get('reports/clients', [ReportController::class, 'clients'])->name('reports.clients');
        Route::get('reports/receivables', [ReportController::class, 'receivables'])->name('reports.receivables');
        Route::get('reports/pnl', [ReportController::class, 'pnl'])->name('reports.pnl');
        Route::get('reports/staff', [ReportController::class, 'staff'])->name('reports.staff');
        Route::get('reports/scheduled', [\Modules\Reports\Http\ReportScheduleController::class, 'index'])->name('reports.schedules.index');
        Route::post('reports/scheduled', [\Modules\Reports\Http\ReportScheduleController::class, 'store'])->name('reports.schedules.store');
        Route::post('reports/scheduled/{schedule}/toggle', [\Modules\Reports\Http\ReportScheduleController::class, 'toggle'])->name('reports.schedules.toggle');
        Route::delete('reports/scheduled/{schedule}', [\Modules\Reports\Http\ReportScheduleController::class, 'destroy'])->name('reports.schedules.destroy');
        Route::get('documents', [DocumentController::class, 'index'])->name('documents.index');
        Route::post('documents', [DocumentController::class, 'store'])->name('documents.store');
        Route::patch('documents/{document}/move', [DocumentController::class, 'move'])->name('documents.move');
        Route::get('documents/{document}/download', [DocumentController::class, 'download'])->name('documents.download');
        Route::post('documents/{document}/request-sign', [DocumentController::class, 'requestSign'])->name('documents.request-sign');
        Route::delete('documents/{document}', [DocumentController::class, 'destroy'])->name('documents.destroy');

        Route::prefix('settings')->name('settings.')->group(function () {
            Route::get('/', [SettingsController::class, 'index'])->name('index');
            Route::get('general', [SettingsController::class, 'general'])->name('general');
            Route::post('general', [SettingsController::class, 'generalStore'])->name('general.store');
            Route::get('billing', [SettingsController::class, 'billing'])->name('billing');
            Route::post('billing', [SettingsController::class, 'billingStore'])->name('billing.store');
            Route::get('branding', [SettingsController::class, 'branding'])->name('branding');
            Route::post('branding', [SettingsController::class, 'brandingStore'])->name('branding.store');
            Route::get('integrations', [SettingsController::class, 'integrations'])->name('integrations');
            Route::post('integrations', [SettingsController::class, 'integrationsStore'])->name('integrations.store');
            Route::post('integrations/test-mail', [SettingsController::class, 'integrationsTestMail'])->name('integrations.test');
            Route::post('whatsapp', [SettingsController::class, 'whatsappStore'])->name('whatsapp.store');
            Route::post('whatsapp/test', [SettingsController::class, 'whatsappTest'])->name('whatsapp.test');
            Route::get('tax', [SettingsController::class, 'tax'])->name('tax');
            Route::post('tax', [SettingsController::class, 'taxStore'])->name('tax.store');
            Route::get('emails', [SettingsController::class, 'emails'])->name('emails');
            Route::post('emails', [SettingsController::class, 'emailsStore'])->name('emails.store');
            Route::get('updates', [SettingsController::class, 'updates'])->name('updates');
            Route::post('updates', [SettingsController::class, 'updatesApply'])->name('updates.apply');
            Route::post('updates/check', [SettingsController::class, 'updatesCheck'])->middleware('throttle:10,1')->name('updates.check');
            Route::post('updates/fetch', [SettingsController::class, 'updatesFetch'])->middleware('throttle:10,1')->name('updates.fetch');
            Route::get('updates/backup', [SettingsController::class, 'updatesBackup'])->name('updates.backup');
            Route::post('updates/backup-mail', [SettingsController::class, 'backupMail'])->name('updates.backupmail');
            Route::get('updates/backups/{file}/download', [SettingsController::class, 'downloadBackup'])->name('updates.backup.download');
            Route::delete('updates/backups/{file}', [SettingsController::class, 'destroyBackup'])->name('updates.backup.destroy');
            Route::get('license', [SettingsController::class, 'license'])->name('license');
            Route::post('license/activate', [SettingsController::class, 'licenseActivate'])->name('license.activate');
            Route::post('license/deactivate', [SettingsController::class, 'licenseDeactivate'])->name('license.deactivate');
            Route::post('license/refresh', [SettingsController::class, 'licenseRefresh'])->name('license.refresh');
            Route::get('api', [ApiTokenController::class, 'index'])->name('api');
            Route::post('api/tokens', [ApiTokenController::class, 'store'])->name('api.tokens.store');
            Route::delete('api/tokens/{id}', [ApiTokenController::class, 'destroy'])->name('api.tokens.destroy');
            Route::post('api/webhooks', [\App\Http\Controllers\WebhookController::class, 'store'])->name('api.webhooks.store');
            Route::post('api/webhooks/{webhook}/toggle', [\App\Http\Controllers\WebhookController::class, 'toggle'])->name('api.webhooks.toggle');
            Route::post('api/webhooks/{webhook}/ping', [\App\Http\Controllers\WebhookController::class, 'ping'])->name('api.webhooks.ping');
            Route::delete('api/webhooks/{webhook}', [\App\Http\Controllers\WebhookController::class, 'destroy'])->name('api.webhooks.destroy');
            Route::get('api/webhooks/{webhook}/deliveries', [\App\Http\Controllers\WebhookController::class, 'deliveries'])->name('api.webhooks.deliveries');
            Route::get('account', [UsersController::class, 'account'])->name('account');
            Route::put('account', [UsersController::class, 'accountUpdate'])->name('account.update');
            Route::post('account/2fa/setup', [UsersController::class, 'setup2fa'])->name('account.2fa.setup');
            Route::post('account/2fa/confirm', [UsersController::class, 'confirm2fa'])->name('account.2fa.confirm');
            Route::post('account/2fa/disable', [UsersController::class, 'disable2fa'])->name('account.2fa.disable');
            Route::middleware('admin')->group(function () {
                Route::resource('users', UsersController::class)->except(['show']);
                Route::get('modules', [SettingsController::class, 'modules'])->name('modules');
                Route::post('modules', [SettingsController::class, 'modulesStore'])->name('modules.store');
                Route::get('snippets', [\Modules\Proposals\Http\SnippetController::class, 'index'])->name('snippets.index');
                Route::post('snippets', [\Modules\Proposals\Http\SnippetController::class, 'store'])->name('snippets.store');
                Route::put('snippets/{snippet}', [\Modules\Proposals\Http\SnippetController::class, 'update'])->name('snippets.update');
                Route::delete('snippets/{snippet}', [\Modules\Proposals\Http\SnippetController::class, 'destroy'])->name('snippets.destroy');
            });
        });
    });
});

// Razorpay webhook must stay outside auth (per-install secret validates it).
Route::post('webhooks/razorpay', [PaymentController::class, 'webhook'])->name('webhooks.razorpay');

// Live CSV feeds for Sheets/Zoho: token-gated, throttled, no login.
Route::get('sync/feed/{token}/{type}', [ImportExportController::class, 'feed'])->middleware(['installed', 'throttle:60,1'])->name('sync.feed');

// Public proposal signing link for clients (token-guarded, no login).
Route::get('proposals/sign/{token}', [ProposalController::class, 'sign'])->name('proposals.sign');
Route::post('proposals/sign/{token}', [ProposalController::class, 'signStore'])->name('proposals.sign.store');
Route::post('proposals/sign/{token}/decline', [ProposalController::class, 'decline'])->name('proposals.decline');
Route::get('tasks/view/{token}', [TaskController::class, 'publicView'])->name('tasks.public');
Route::post('tasks/view/{token}/accept', [TaskController::class, 'publicAccept'])->name('tasks.public.accept');
Route::post('proposals/sign/{token}/reply', [ProposalController::class, 'signReply'])->middleware('throttle:5,1')->name('proposals.sign.reply');

// Public invoice / receipt view + download for clients (token-guarded, no login).
Route::get('invoices/view/{token}', [InvoiceController::class, 'publicView'])->name('invoices.public');
Route::get('payments/receipt/{token}', [PaymentController::class, 'publicView'])->name('payments.public');

// Public document signing link (token-guarded, no login).
Route::get('documents/sign/{token}', [DocumentController::class, 'publicSign'])->name('documents.sign');
Route::post('documents/sign/{token}', [DocumentController::class, 'publicSignStore'])->name('documents.sign.store');
// Public client checkout (token-guarded, throttled, balance-capped server-side).
Route::post('invoices/pay/{token}/order', [PaymentController::class, 'publicOrder'])->middleware('throttle:20,1')->name('invoices.pay.order');
Route::post('invoices/pay/{token}/verify', [PaymentController::class, 'publicVerify'])->middleware('throttle:20,1')->name('invoices.pay.verify');

// Serves uploaded files (logos, favicons, receipts, documents) when the host forbids
// the public/storage symlink. When the symlink exists the web server serves these
// directly and this route is never reached.
Route::get('storage/{path}', function (string $path) {
    if (! Storage::disk('public')->exists($path)) {
        abort(404);
    }

    return Storage::disk('public')->response($path);
})->where('path', '.*')->name('storage.fallback');

// Private uploads (documents, receipts, signatures, covers, attachments) are
// stored outside the web root. Staff sessions may open any; a public token page
// may only open a file that belongs to the record its token identifies.
Route::get('files/{path}', function (Request $r, string $path) {
    if (! Storage::disk('local')->exists($path)) {
        abort(404);
    }
    $token = (string) $r->query('token', '');
    $ownsToken = $token !== '' && (
        \Modules\Documents\Document::withTrashed()->where('sign_token', $token)
            ->where(fn ($q) => $q->where('path', $path)->orWhere('signature_path', $path))->exists()
        || \Modules\Proposals\Proposal::withTrashed()->where('sign_token', $token)
            ->where(fn ($q) => $q->where('signature_path', $path)->orWhere('cover_path', $path))->exists()
    );
    if (! $ownsToken) {
        if (! auth()->check()) {
            abort(403);
        }
        // Staff must be allowed into the module that owns the file.
        $user = auth()->user();
        $allowed = (\Modules\Documents\Document::withTrashed()->where(fn ($q) => $q->where('path', $path)->orWhere('signature_path', $path))->exists() && user_can('documents', 'view', $user))
            || (\Modules\Expenses\Expense::withTrashed()->where('receipt_path', $path)->exists() && user_can('billing', 'view', $user))
            || (\Modules\Proposals\Proposal::withTrashed()->where(fn ($q) => $q->where('cover_path', $path)->orWhere('signature_path', $path))->exists() && user_can('sales', 'view', $user))
            || (\Modules\Tasks\TaskComment::where('file_path', $path)->exists() && user_can('work', 'view', $user));
        abort_unless($allowed, 403);
    }

    return Storage::disk('local')->response($path);
})->where('path', '.*')->name('files.show');

require __DIR__.'/auth.php';
require __DIR__.'/portal.php';
