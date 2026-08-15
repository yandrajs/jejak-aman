<?php
namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Expedition;
use App\Models\MissingAlert;
use App\Support\ApiResponse;
use Illuminate\Http\Request;

class AdminController extends Controller
{
    public function dashboard()
    {
        return ApiResponse::success('Dashboard operator berhasil diambil.', [
            'active_expeditions' => Expedition::where('status','active')->count(),
            'registered_expeditions' => Expedition::where('status','registered')->count(),
            'completed_today' => Expedition::where('status','completed')->whereDate('ended_at', today())->count(),
            'active_alerts' => MissingAlert::whereIn('status',['open','investigating'])->count(),
        ]);
    }

    public function expeditions(Request $request)
    {
        $query = Expedition::query()
            ->with(['user:id,name,phone','route.mountain','group.members.user'])
            ->latest();

        if ($request->filled('status')) $query->where('status', $request->string('status'));
        if ($request->filled('date')) $query->whereDate('created_at', $request->date('date'));

        return ApiResponse::success('Data pendakian operator berhasil diambil.', $query->paginate(25));
    }

    public function checkouts(Request $request)
    {
        $query = Expedition::query()
            ->where('status','completed')
            ->with(['user:id,name,phone','route.mountain'])
            ->latest('ended_at');

        return ApiResponse::success('Laporan pendakian yang turun berhasil diambil.', $query->paginate(25));
    }
}
