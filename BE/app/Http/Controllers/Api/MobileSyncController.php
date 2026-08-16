<?php
namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\GpsPoint;
use App\Models\Group;
use App\Models\GroupMember;
use App\Models\HikingSession;
use App\Models\SafetyEvent;
use App\Support\ApiResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class MobileSyncController extends Controller
{
    public function sync(Request $request)
    {
        $data = $request->validate([
            'sessions' => ['array'], 'sessions.*.client_uuid' => ['required', 'uuid'],
            'sessions.*.mode' => ['required', 'in:solo,group'], 'sessions.*.started_at' => ['required', 'date'],
            'sessions.*.status' => ['required', 'in:active,completed,cancelled'],
            'gps_points' => ['array'], 'gps_points.*.client_uuid' => ['required', 'uuid'],
            'gps_points.*.session_client_uuid' => ['required', 'uuid'], 'gps_points.*.latitude' => ['required', 'numeric'],
            'gps_points.*.longitude' => ['required', 'numeric'], 'gps_points.*.recorded_at' => ['required', 'date'],
            'safety_events' => ['array'], 'safety_events.*.client_uuid' => ['required', 'uuid'],
            'safety_events.*.session_client_uuid' => ['nullable', 'uuid'], 'safety_events.*.type' => ['required', 'string', 'max:40'],
            'safety_events.*.status' => ['required', 'string', 'max:30'], 'safety_events.*.occurred_at' => ['required', 'date'],
        ]);

        $counts = DB::transaction(function () use ($data, $request) {
            $sessions = [];
            foreach ($data['sessions'] ?? [] as $row) {
                if (!empty($row['group_id']) && !Group::whereKey($row['group_id'])->whereHas('members', fn ($q) => $q->where('user_id', $request->user()->id))->exists()) {
                    abort(403, 'Anda bukan anggota grup sesi.');
                }
                $session = HikingSession::updateOrCreate(
                    ['client_uuid' => $row['client_uuid']],
                    collect($row)->except(['client_uuid', 'user_id'])->all() + ['user_id' => $request->user()->id]
                );
                if ($session->user_id !== $request->user()->id) abort(403);
                $sessions[$session->client_uuid] = $session->id;
            }
            $points = 0;
            foreach ($data['gps_points'] ?? [] as $row) {
                $id = $sessions[$row['session_client_uuid']] ?? HikingSession::where('client_uuid', $row['session_client_uuid'])->where('user_id', $request->user()->id)->value('id');
                if (!$id) abort(422, 'Sesi GPS tidak ditemukan.');
                GpsPoint::updateOrCreate(['client_uuid' => $row['client_uuid']], collect($row)->except(['client_uuid', 'session_client_uuid'])->all() + ['hiking_session_id' => $id]);

                // Update member location in group context
                $session = HikingSession::where('client_uuid', $row['session_client_uuid'])->where('user_id', $request->user()->id)->first();
                if ($session && $session->group_id) {
                    GroupMember::where('group_id', $session->group_id)
                        ->where('user_id', $request->user()->id)
                        ->where('status', 'active')
                        ->update([
                            'last_latitude' => $row['latitude'],
                            'last_longitude' => $row['longitude'],
                            'last_location_at' => $row['recorded_at'] ?? now(),
                        ]);
                }

                $points++;
            }
            $events = 0;
            foreach ($data['safety_events'] ?? [] as $row) {
                $id = empty($row['session_client_uuid']) ? null : ($sessions[$row['session_client_uuid']] ?? HikingSession::where('client_uuid', $row['session_client_uuid'])->where('user_id', $request->user()->id)->value('id'));
                SafetyEvent::updateOrCreate(['client_uuid' => $row['client_uuid']], collect($row)->except(['client_uuid', 'session_client_uuid'])->all() + ['hiking_session_id' => $id, 'user_id' => $request->user()->id]);
                $events++;
            }
            return ['sessions' => count($sessions), 'gps_points' => $points, 'safety_events' => $events];
        });

        return ApiResponse::success('Data lokal berhasil disinkronkan.', $counts);
    }
}
