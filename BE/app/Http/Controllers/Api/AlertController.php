<?php
namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\MissingAlertRequest;
use App\Models\MissingAlert;
use App\Support\ApiResponse;
use Illuminate\Http\Request;

class AlertController extends Controller
{
    public function store(MissingAlertRequest $request)
    {
        $alert = MissingAlert::create([
            ...$request->validated(),
            'reporter_id' => $request->user()->id,
            'status' => 'open',
            'severity' => $request->input('severity', 'warning'),
        ]);

        return ApiResponse::success('Laporan pendaki terpisah berhasil dibuat.', $alert->load('missingUser'), 201);
    }

    public function index()
    {
        $alerts = MissingAlert::query()
            ->whereIn('status', ['open','investigating'])
            ->with(['missingUser:id,name,device_id','reporter:id,name','expedition.route.mountain'])
            ->latest()
            ->paginate(25);

        return ApiResponse::success('Daftar alert aktif berhasil diambil.', $alerts);
    }

    public function resolve(Request $request, MissingAlert $alert)
    {
        $alert->update([
            'status' => 'resolved',
            'resolved_at' => now(),
        ]);

        return ApiResponse::success('Alert berhasil diselesaikan.', $alert->fresh());
    }
}
