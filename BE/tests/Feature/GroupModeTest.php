<?php

namespace Tests\Feature;

use App\Models\Expedition;
use App\Models\Mountain;
use App\Models\MountainRoute;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class GroupModeTest extends TestCase
{
    use RefreshDatabase;

    private function seedGroupContext(User $leader): array
    {
        $mountain = Mountain::create([
            'name' => 'Gunung Gede',
            'slug' => 'gunung-gede',
            'description' => 'Test',
            'latitude' => -6.78,
            'longitude' => 106.98,
            'is_active' => true,
        ]);

        $route = MountainRoute::create([
            'mountain_id' => $mountain->id,
            'name' => 'Jalur Cibodas',
            'description' => 'Test route',
            'distance_km' => 10,
            'estimated_hours' => 8,
            'is_active' => true,
        ]);

        $expedition = Expedition::create([
            'user_id' => $leader->id,
            'route_id' => $route->id,
            'mode' => 'group',
            'status' => 'registered',
        ]);

        return compact('mountain', 'route', 'expedition');
    }

    public function test_leader_can_create_group_with_server_code(): void
    {
        $leader = User::factory()->create();
        Sanctum::actingAs($leader);
        ['expedition' => $expedition] = $this->seedGroupContext($leader);

        $response = $this->postJson('/api/v1/groups', [
            'expedition_id' => $expedition->id,
            'name' => 'Pendakian Gunung Gede',
            'member_limit' => 20,
        ]);

        $response->assertCreated();
        $code = $response->json('data.code');
        $this->assertNotEmpty($code);
        $this->assertSame(8, strlen($code));
        $this->assertDatabaseHas('groups', [
            'name' => 'Pendakian Gunung Gede',
            'code' => $code,
        ]);
    }

    public function test_member_can_join_group_by_code(): void
    {
        $leader = User::factory()->create(['device_id' => 'DEVICE_A']);
        $member = User::factory()->create(['device_id' => 'DEVICE_B']);
        Sanctum::actingAs($leader);
        ['expedition' => $expedition] = $this->seedGroupContext($leader);

        $create = $this->postJson('/api/v1/groups', [
            'expedition_id' => $expedition->id,
            'name' => 'Test Group',
            'member_limit' => 20,
        ])->json('data');

        Sanctum::actingAs($member);

        $join = $this->postJson('/api/v1/groups/join', ['code' => $create['code']]);
        $join->assertOk();
        $members = collect($join->json('data.members'));
        $this->assertCount(2, $members);
        $this->assertTrue($members->pluck('user.id')->contains($member->id));
    }

    public function test_profile_update_accepts_device_id(): void
    {
        $user = User::factory()->create();
        Sanctum::actingAs($user);

        $response = $this->putJson('/api/v1/auth/me', [
            'device_id' => 'DEVICE_X',
        ]);

        $response->assertOk();
        $this->assertSame('DEVICE_X', $user->fresh()->device_id);
    }

    public function test_leader_can_start_group_session(): void
    {
        $leader = User::factory()->create();
        Sanctum::actingAs($leader);
        ['expedition' => $expedition] = $this->seedGroupContext($leader);

        $create = $this->postJson('/api/v1/groups', [
            'expedition_id' => $expedition->id,
            'name' => 'Test Group',
            'member_limit' => 20,
        ])->json('data');

        $response = $this->postJson("/api/v1/groups/{$create['id']}/session/start");
        $response->assertOk();
        $this->assertSame('active', $response->json('data.session_status'));
    }

    public function test_group_code_is_stable_across_fetches(): void
    {
        $leader = User::factory()->create();
        Sanctum::actingAs($leader);
        ['expedition' => $expedition] = $this->seedGroupContext($leader);

        $create = $this->postJson('/api/v1/groups', [
            'expedition_id' => $expedition->id,
            'name' => 'Stable Code Group',
            'member_limit' => 20,
        ])->json('data');

        $codeOnCreate = $create['code'];
        $this->assertNotEmpty($codeOnCreate);

        // Re-fetching the group (as happens every dashboard poll or app restart)
        // must return the SAME code — the code must never be regenerated.
        for ($i = 0; $i < 3; $i++) {
            $show = $this->getJson("/api/v1/groups/{$create['id']}");
            $show->assertOk();
            $this->assertSame($codeOnCreate, $show->json('data.code'));
        }

        $this->assertDatabaseHas('groups', [
            'id' => $create['id'],
            'code' => $codeOnCreate,
        ]);
    }

    public function test_join_code_is_normalized_and_case_insensitive(): void
    {
        $leader = User::factory()->create();
        Sanctum::actingAs($leader);
        ['expedition' => $expedition] = $this->seedGroupContext($leader);

        $create = $this->postJson('/api/v1/groups', [
            'expedition_id' => $expedition->id,
            'name' => 'Normalized Code Group',
            'member_limit' => 20,
        ])->json('data');

        $member = User::factory()->create();
        Sanctum::actingAs($member);

        // Lowercase and surrounding whitespace must still match the stored code.
        $lowerCode = strtolower($create['code']);
        $join = $this->postJson('/api/v1/groups/join', [
            'code' => "  $lowerCode  ",
        ]);
        $join->assertOk();
        $members = collect($join->json('data.members'));
        $this->assertTrue($members->pluck('user.id')->contains($member->id));
    }

    public function test_join_with_unknown_code_returns_clear_error(): void
    {
        $member = User::factory()->create();
        Sanctum::actingAs($member);

        $join = $this->postJson('/api/v1/groups/join', [
            'code' => 'ZZZZ',
        ]);

        $join->assertStatus(404);
        $join->assertJson(['success' => false]);
        $this->assertDatabaseCount('group_members', 0);
    }

    public function test_leader_can_finish_group_session(): void
    {
        $leader = User::factory()->create();
        Sanctum::actingAs($leader);
        ['expedition' => $expedition] = $this->seedGroupContext($leader);

        $create = $this->postJson('/api/v1/groups', [
            'expedition_id' => $expedition->id,
            'name' => 'Finishable Group',
            'member_limit' => 20,
        ])->json('data');

        $this->postJson("/api/v1/groups/{$create['id']}/session/start")->assertOk();

        $response = $this->postJson("/api/v1/groups/{$create['id']}/session/finish");
        $response->assertOk();
        $this->assertSame('completed', $response->json('data.session_status'));
        $this->assertNotNull($response->json('data.session_ended_at'));
    }

    public function test_non_host_cannot_finish_group_session(): void
    {
        $leader = User::factory()->create();
        Sanctum::actingAs($leader);
        ['expedition' => $expedition] = $this->seedGroupContext($leader);

        $create = $this->postJson('/api/v1/groups', [
            'expedition_id' => $expedition->id,
            'name' => 'Host Only Group',
            'member_limit' => 20,
        ])->json('data');

        $member = User::factory()->create();
        Sanctum::actingAs($member);
        $this->postJson('/api/v1/groups/join', ['code' => $create['code']])->assertOk();

        Sanctum::actingAs($leader);
        $this->postJson("/api/v1/groups/{$create['id']}/session/start")->assertOk();

        // Member must NOT be able to finish the session.
        Sanctum::actingAs($member);
        $response = $this->postJson("/api/v1/groups/{$create['id']}/session/finish");
        $response->assertStatus(403);

        // Group must still be active.
        $this->assertDatabaseHas('groups', [
            'id' => $create['id'],
            'session_status' => 'active',
        ]);
    }

    public function test_leader_and_member_share_same_group_state(): void
    {
        $leader = User::factory()->create();
        Sanctum::actingAs($leader);
        ['expedition' => $expedition] = $this->seedGroupContext($leader);

        $create = $this->postJson('/api/v1/groups', [
            'expedition_id' => $expedition->id,
            'name' => 'Shared State Group',
            'member_limit' => 20,
        ])->json('data');

        $member = User::factory()->create();
        Sanctum::actingAs($member);
        $join = $this->postJson('/api/v1/groups/join', ['code' => $create['code']])->assertOk()->json('data');

        // Leader and member must see the SAME groupId and session state.
        $this->assertSame($create['id'], $join['id']);
        $this->assertSame($create['code'], $join['code']);
        $this->assertSame($create['session_status'], $join['session_status']);

        $this->assertNotSame($leader->id, $member->id);
    }

    public function test_member_location_is_visible_to_other_member(): void
    {
        $leader = User::factory()->create();
        Sanctum::actingAs($leader);
        ['expedition' => $expedition] = $this->seedGroupContext($leader);

        $create = $this->postJson('/api/v1/groups', [
            'expedition_id' => $expedition->id,
            'name' => 'Location Group',
            'member_limit' => 20,
        ])->json('data');

        $member = User::factory()->create();
        Sanctum::actingAs($member);
        $this->postJson('/api/v1/groups/join', ['code' => $create['code']])->assertOk();

        // Member uploads their location via the authenticated endpoint.
        Sanctum::actingAs($member);
        $upload = $this->postJson("/api/v1/groups/{$create['id']}/locations", [
            'latitude' => -6.1234567,
            'longitude' => 106.7654321,
            'recorded_at' => '2026-08-15T10:42:00Z',
        ]);
        $upload->assertOk();
        $this->assertDatabaseHas('group_members', [
            'group_id' => $create['id'],
            'user_id' => $member->id,
            'last_latitude' => '-6.1234567',
        ]);

        // Leader (a DIFFERENT authenticated user) must see the member's location.
        Sanctum::actingAs($leader);
        $show = $this->getJson("/api/v1/groups/{$create['id']}");
        $show->assertOk();
        $members = collect($show->json('data.members'));
        $target = $members->firstWhere(fn ($m) => $m['user']['id'] == $member->id);
        $this->assertNotNull($target['last_latitude']);
        $this->assertEquals(-6.1234567, (float) $target['last_latitude']);
        $this->assertEquals(106.7654321, (float) $target['last_longitude']);
        $this->assertNotNull($target['last_location_at']);
    }

    public function test_non_member_cannot_upload_location_to_group(): void
    {
        $leader = User::factory()->create();
        Sanctum::actingAs($leader);
        ['expedition' => $expedition] = $this->seedGroupContext($leader);

        $create = $this->postJson('/api/v1/groups', [
            'expedition_id' => $expedition->id,
            'name' => 'Locked Location Group',
            'member_limit' => 20,
        ])->json('data');

        $outsider = User::factory()->create();
        Sanctum::actingAs($outsider);

        $upload = $this->postJson("/api/v1/groups/{$create['id']}/locations", [
            'latitude' => -6.0,
            'longitude' => 106.0,
        ]);
        $upload->assertStatus(403);

        $this->assertDatabaseMissing('group_members', [
            'group_id' => $create['id'],
            'user_id' => $outsider->id,
        ]);
    }

    public function test_group_list_returns_only_groups_the_user_belongs_to(): void
    {
        $leader = User::factory()->create();
        Sanctum::actingAs($leader);
        ['expedition' => $expedition] = $this->seedGroupContext($leader);

        $createA = $this->postJson('/api/v1/groups', [
            'expedition_id' => $expedition->id,
            'name' => 'Group A',
            'member_limit' => 20,
        ])->json('data');

        // A user who is NOT a member of group A must not see it in the index.
        $other = User::factory()->create();
        Sanctum::actingAs($other);
        $index = $this->getJson('/api/v1/groups')->assertOk();
        $ids = collect($index->json('data'))->pluck('id')->all();
        $this->assertNotContains($createA['id'], $ids);
    }

    public function test_member_can_leave_group(): void
    {
        $leader = User::factory()->create();
        Sanctum::actingAs($leader);
        ['expedition' => $expedition] = $this->seedGroupContext($leader);

        $create = $this->postJson('/api/v1/groups', [
            'expedition_id' => $expedition->id,
            'name' => 'Leavable Group',
            'member_limit' => 20,
        ])->json('data');

        $member = User::factory()->create();
        Sanctum::actingAs($member);
        $this->postJson('/api/v1/groups/join', ['code' => $create['code']])->assertOk();

        $leave = $this->deleteJson("/api/v1/groups/{$create['id']}/leave");
        $leave->assertOk();
        $this->assertTrue($leave->json('success'));
        $this->assertDatabaseHas('group_members', [
            'group_id' => $create['id'],
            'user_id' => $member->id,
            'status' => 'left',
        ]);
    }

    public function test_member_who_left_is_not_active_member_anymore(): void
    {
        $leader = User::factory()->create();
        Sanctum::actingAs($leader);
        ['expedition' => $expedition] = $this->seedGroupContext($leader);

        $create = $this->postJson('/api/v1/groups', [
            'expedition_id' => $expedition->id,
            'name' => 'Post Leave Group',
            'member_limit' => 20,
        ])->json('data');

        $member = User::factory()->create();
        Sanctum::actingAs($member);
        $this->postJson('/api/v1/groups/join', ['code' => $create['code']])->assertOk();
        $this->deleteJson("/api/v1/groups/{$create['id']}/leave")->assertOk();

        // Member who left can no longer fetch the group (403).
        $show = $this->getJson("/api/v1/groups/{$create['id']}");
        $show->assertStatus(403);

        // Member who left cannot upload location anymore (403).
        $upload = $this->postJson("/api/v1/groups/{$create['id']}/locations", [
            'latitude' => -6.0,
            'longitude' => 106.0,
        ]);
        $upload->assertStatus(403);

        // Leader sees only ACTIVE members: the departed member must not appear.
        Sanctum::actingAs($leader);
        $view = $this->getJson("/api/v1/groups/{$create['id']}")->assertOk();
        $members = collect($view->json('data.members'));
        $this->assertFalse($members->pluck('user.id')->contains($member->id));
    }

    public function test_member_can_rejoin_group_after_leave(): void
    {
        $leader = User::factory()->create();
        Sanctum::actingAs($leader);
        ['expedition' => $expedition] = $this->seedGroupContext($leader);

        $create = $this->postJson('/api/v1/groups', [
            'expedition_id' => $expedition->id,
            'name' => 'Rejoin Group',
            'member_limit' => 20,
        ])->json('data');

        $member = User::factory()->create();
        Sanctum::actingAs($member);
        $this->postJson('/api/v1/groups/join', ['code' => $create['code']])->assertOk();
        $this->deleteJson("/api/v1/groups/{$create['id']}/leave")->assertOk();

        // Re-join with the same code must succeed and reactivate membership.
        $rejoin = $this->postJson('/api/v1/groups/join', ['code' => $create['code']]);
        $rejoin->assertOk();
        $this->assertDatabaseHas('group_members', [
            'group_id' => $create['id'],
            'user_id' => $member->id,
            'status' => 'active',
        ]);
    }

    public function test_leader_cannot_leave_group(): void
    {
        $leader = User::factory()->create();
        Sanctum::actingAs($leader);
        ['expedition' => $expedition] = $this->seedGroupContext($leader);

        $create = $this->postJson('/api/v1/groups', [
            'expedition_id' => $expedition->id,
            'name' => 'Leader Stays Group',
            'member_limit' => 20,
        ])->json('data');

        $leave = $this->deleteJson("/api/v1/groups/{$create['id']}/leave");
        $leave->assertStatus(409);
        $this->assertDatabaseHas('group_members', [
            'group_id' => $create['id'],
            'user_id' => $leader->id,
            'role' => 'leader',
            'status' => 'active',
        ]);
    }

    public function test_left_member_not_in_group_list(): void
    {
        $leader = User::factory()->create();
        Sanctum::actingAs($leader);
        ['expedition' => $expedition] = $this->seedGroupContext($leader);

        $create = $this->postJson('/api/v1/groups', [
            'expedition_id' => $expedition->id,
            'name' => 'Left List Group',
            'member_limit' => 20,
        ])->json('data');

        $member = User::factory()->create();
        Sanctum::actingAs($member);
        $this->postJson('/api/v1/groups/join', ['code' => $create['code']])->assertOk();
        $this->deleteJson("/api/v1/groups/{$create['id']}/leave")->assertOk();

        // The member's group index must not contain the left group anymore.
        $index = $this->getJson('/api/v1/groups')->assertOk();
        $ids = collect($index->json('data'))->pluck('id')->all();
        $this->assertNotContains($create['id'], $ids);
    }

    public function test_member_can_send_group_sos_and_other_member_sees_it(): void
    {
        $leader = User::factory()->create(['name' => 'Leader A']);
        Sanctum::actingAs($leader);
        ['expedition' => $expedition] = $this->seedGroupContext($leader);

        $create = $this->postJson('/api/v1/groups', [
            'expedition_id' => $expedition->id,
            'name' => 'SOS Group',
            'member_limit' => 20,
        ])->json('data');

        $member = User::factory()->create(['name' => 'Member B']);
        Sanctum::actingAs($member);
        $this->postJson('/api/v1/groups/join', ['code' => $create['code']])->assertOk();

        // Member B kirim SOS ke grup.
        $sos = $this->postJson("/api/v1/groups/{$create['id']}/sos", [
            'latitude' => -6.2,
            'longitude' => 106.8,
            'client_uuid' => '5f2c90ce-8b9a-4d6a-9f3c-1a2b3c4d5e6f',
        ]);
        $sos->assertStatus(201);
        $this->assertSame('sos_activated', $sos->json('data.type'));
        $this->assertSame('active', $sos->json('data.status'));
        $this->assertSame((int) $create['id'], (int) $sos->json('data.group_id'));

        // Leader A (member lain) ambil daftar SOS grup → melihat SOS dari B.
        Sanctum::actingAs($leader);
        $list = $this->getJson("/api/v1/groups/{$create['id']}/sos")->assertOk();
        $events = collect($list->json('data'));
        $this->assertCount(1, $events);
        $target = $events->first();
        $this->assertSame('sos_activated', $target['type']);
        $this->assertSame((int) $member->id, (int) $target['user_id']);
        $this->assertSame('Member B', $target['user']['name']);
    }

    public function test_group_sos_requires_membership(): void
    {
        $leader = User::factory()->create();
        Sanctum::actingAs($leader);
        ['expedition' => $expedition] = $this->seedGroupContext($leader);

        $create = $this->postJson('/api/v1/groups', [
            'expedition_id' => $expedition->id,
            'name' => 'Locked SOS Group',
            'member_limit' => 20,
        ])->json('data');

        $outsider = User::factory()->create();
        Sanctum::actingAs($outsider);
        $this->postJson("/api/v1/groups/{$create['id']}/sos")->assertStatus(403);
        $this->getJson("/api/v1/groups/{$create['id']}/sos")->assertStatus(403);
    }
}
