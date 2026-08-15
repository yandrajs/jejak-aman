<?php
namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\CheckoutRequest;
use App\Http\Requests\CreateExpeditionRequest;
use App\Models\Expedition;
use App\Support\ApiResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class ExpeditionController extends Controller
{
    public function store(CreateExpeditionRequest $request)
    {
        $data = $request->validated();
        $expedition = DB::transaction(function () use ($request, $data) {
            return Expedition::create([
                'user_id' => $request->user()->id,
                'route_id' => $data['route_id'],
                'mode' => $data['mode'],
                'planned_return_at' => $data['planned_return_at'] ?? null,
                'notes' => $data['notes'] ?? null,
                'status' => 'registered',
            ]);
        });

        return ApiResponse::success('Pendakian berhasil didaftarkan.', $expedition->load('route.mountain'), 201);
    }

    public function show(Request $request, Expedition $expedition)
    {
        if ($request->user()->role !== 'admin' && $expedition->user_id !== $request->user()->id) {
            return ApiResponse::error('Anda tidak dapat mengakses pendakian ini.', 403);
        }

        return ApiResponse::success('Detail pendakian berhasil diambil.', $expedition->load(['route.mountain','group.members.user','alerts']));
    }

    public function start(Request $request, Expedition $expedition)
    {
        if ($request->user()->role !== 'admin' && $expedition->user_id !== $request->user()->id) {
            return ApiResponse::error('Anda tidak dapat memulai pendakian ini.', 403);
        }
        if (!in_array($expedition->status, ['registered','ready'], true)) {
            return ApiResponse::error('Pendakian tidak berada pada status yang dapat dimulai.', 409);
        }

        $expedition->update(['status' => 'active', 'started_at' => now()]);

        return ApiResponse::success('Pendakian dimulai. Mode monitoring aktif.', $expedition->fresh());
    }

    public function checkout(CheckoutRequest $request)
    {
        $expedition = Expedition::findOrFail($request->integer('expedition_id'));

        if ($request->user()->role !== 'admin' && $expedition->user_id !== $request->user()->id) {
            return ApiResponse::error('Anda tidak dapat melakukan check-out pendakian ini.', 403);
        }

        $expedition->update([
            'status' => 'completed',
            'ended_at' => now(),
            'notes' => $request->input('notes', $expedition->notes),
        ]);

        return ApiResponse::success('Check-out berhasil dicatat.', $expedition->fresh());
    }
}
