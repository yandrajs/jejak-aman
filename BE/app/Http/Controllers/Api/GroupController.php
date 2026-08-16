<?php
namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\CreateGroupRequest;
use App\Http\Requests\JoinGroupRequest;
use App\Models\Expedition;
use App\Models\Group;
use App\Models\GroupMember;
use App\Support\ApiResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Str;
use Illuminate\Support\Facades\DB;

class GroupController extends Controller
{
    public function index(Request $request)
    {
        $groups = Group::query()->whereHas('members', fn ($q) => $q->active()->where('user_id', $request->user()->id))
            ->with(['members' => fn ($q) => $q->active()])
            ->with('members.user')->latest()->get();
        return ApiResponse::success('Daftar kelompok berhasil diambil.', $groups);
    }
    public function store(CreateGroupRequest $request)
    {
        $expedition = Expedition::findOrFail($request->integer('expedition_id'));

        if ($expedition->user_id !== $request->user()->id || $expedition->mode !== 'group') {
            return ApiResponse::error('Hanya pemilik pendakian kelompok yang dapat membuat grup.', 403);
        }

        $group = DB::transaction(function () use ($request, $expedition) {
            $group = Group::create([
                'expedition_id' => $expedition->id,
                'name' => $request->string('name')->toString(),
                'code' => strtoupper(Str::random(8)),
                'member_limit' => $request->integer('member_limit', 20),
            ]);

            GroupMember::create([
                'group_id' => $group->id,
                'user_id' => $request->user()->id,
                'role' => 'leader',
            ]);

            return $group;
        });

        $expedition->update(['status' => 'ready']);

        return ApiResponse::success('Kelompok berhasil dibuat.', $this->loadGroupState($group->fresh()), 201);
    }

    public function join(JoinGroupRequest $request)
    {
        $group = Group::where('code', strtoupper($request->string('code')->toString()))->first();

        if (!$group) {
            return ApiResponse::error('Kode kelompok tidak ditemukan.', 404);
        }

        $membership = $group->members()->active()->where('user_id', $request->user()->id)->first();
        if ($membership) {
            return ApiResponse::error('Anda sudah menjadi anggota kelompok ini.', 409);
        }

        if ($group->members()->active()->count() >= $group->member_limit) {
            return ApiResponse::error('Kapasitas kelompok sudah penuh.', 409);
        }

        GroupMember::updateOrCreate(
            ['group_id' => $group->id, 'user_id' => $request->user()->id],
            ['role' => 'member', 'status' => 'active'],
        );

        return ApiResponse::success('Berhasil bergabung ke kelompok.', $this->loadGroupState($group->fresh()));
    }

    public function show(Request $request, Group $group)
    {
        $allowed = $request->user()->role === 'admin'
            || $group->members()->active()->where('user_id', $request->user()->id)->exists();

        if (!$allowed) return ApiResponse::error('Anda tidak memiliki akses ke kelompok ini.', 403);

        return ApiResponse::success('Data kelompok berhasil diambil.', $this->loadGroupState($group, withExpedition: true));
    }
    public function startSession(Request $request, Group $group)
    {
        $membership = $group->members()->active()->where('user_id', $request->user()->id)->first();
        if (!$membership) return ApiResponse::error('Anda bukan anggota kelompok ini.', 403);
        if ($membership->role !== 'leader') return ApiResponse::error('Hanya host kelompok yang dapat memulai pendakian.', 403);
        if ($group->session_status === 'active') return ApiResponse::success('Pendakian kelompok sudah aktif.', $this->loadGroupState($group));
        $group->update(['session_status' => 'active', 'session_started_at' => now(), 'session_ended_at' => null]);
        return ApiResponse::success('Pendakian kelompok dimulai.', $this->loadGroupState($group->fresh()));
    }
    public function finishSession(Request $request, Group $group)
    {
        $membership = $group->members()->active()->where('user_id', $request->user()->id)->first();
        if (!$membership) return ApiResponse::error('Anda bukan anggota kelompok ini.', 403);
        if ($membership->role !== 'leader') return ApiResponse::error('Hanya host kelompok yang dapat menyelesaikan pendakian.', 403);
        $group->update(['session_status' => 'completed', 'session_ended_at' => now()]);
        return ApiResponse::success('Pendakian kelompok selesai.', $this->loadGroupState($group->fresh()));
    }

    public function updateLocation(Request $request, Group $group)
    {
        $membership = $group->members()->active()->where('user_id', $request->user()->id)->first();
        if (!$membership) return ApiResponse::error('Anda bukan anggota kelompok ini.', 403);

        $data = $request->validate([
            'latitude' => ['required', 'numeric', 'between:-90,90'],
            'longitude' => ['required', 'numeric', 'between:-180,180'],
            'recorded_at' => ['nullable', 'date'],
        ]);

        $membership->update([
            'last_latitude' => $data['latitude'],
            'last_longitude' => $data['longitude'],
            'last_location_at' => $data['recorded_at'] ?? now(),
        ]);

        return ApiResponse::success('Lokasi anggota berhasil diperbarui.', [
            'groupId' => $group->id,
            'userId' => $request->user()->id,
            'latitude' => $data['latitude'],
            'longitude' => $data['longitude'],
            'last_location_at' => $data['recorded_at'] ?? now(),
        ]);
    }

    private function loadGroupState(Group $group, bool $withExpedition = false)
    {
        $group->load([
            'members' => function ($q) {
                $q->active()->select('id', 'group_id', 'user_id', 'role', 'status', 'last_latitude', 'last_longitude', 'last_location_at', 'created_at', 'updated_at');
            },
            'members.user',
        ]);

        if ($withExpedition) {
            $group->load('expedition.route.mountain');
        }

        return $group;
    }

    public function leave(Request $request, Group $group)
    {
        $membership = $group->members()->active()->where('user_id', $request->user()->id)->first();
        if (!$membership) return ApiResponse::error('Anda bukan anggota kelompok ini.', 404);
        if ($membership->role === 'leader') return ApiResponse::error('Ketua kelompok tidak dapat keluar sebelum menunjuk pengganti.', 409);
        $membership->update(['status' => 'left']);
        return ApiResponse::success('Berhasil keluar dari kelompok.');
    }
}
