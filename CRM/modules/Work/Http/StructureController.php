<?php

namespace Modules\Work\Http;

use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Routing\Controller;
use Modules\Work\SalaryStructure;

class StructureController extends Controller
{
    public function __construct()
    {
        $this->middleware('perm:billing');
    }

    public function index()
    {
        $this->authorizeManager();

        return view('structures.index', [
            'rows' => SalaryStructure::with('user')->orderByDesc('effective_from')->paginate(perPage()),
            'users' => User::where('is_active', true)->orderBy('name')->get(['id', 'name']),
        ]);
    }

    /** Pay revision history is compensation — managers only. */
    protected function authorizeManager(): void
    {
        $me = auth()->user();
        abort_unless($me && ($me->isAdmin() || $me->isManager()), 403, 'Only managers change pay structures.');
    }

    public function store(Request $r)
    {
        $this->authorizeManager();
        $data = $r->validate([
            'user_id' => 'required|exists:users,id',
            'effective_from' => 'required|date',
            'basic' => 'required|numeric|min:0', 'hra' => 'nullable|numeric|min:0', 'allowances' => 'nullable|numeric|min:0',
        ]);
        SalaryStructure::create([...$data, 'hra' => $data['hra'] ?? 0, 'allowances' => $data['allowances'] ?? 0, 'is_active' => true]);

        return back()->with('ok', 'Salary structure saved — applies from '.d($data['effective_from']).'.');
    }

    public function destroy(SalaryStructure $structure)
    {
        $this->authorizeManager();
        $structure->delete();

        return back()->with('ok', 'Structure removed.');
    }
}
