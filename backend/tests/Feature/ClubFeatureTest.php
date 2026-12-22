<?php

namespace Tests\Feature;

use App\Models\Club;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class ClubFeatureTest extends TestCase
{
    use RefreshDatabase;

    public function test_join_leave_and_message_flow(): void
    {
        $user = User::create(['pubkey' => str_repeat('9', 64)]);
        $club = Club::create(['name' => 'Test Club', 'short_name' => 'TC']);
        Sanctum::actingAs($user);

        $this->postJson("/api/v1/clubs/{$club->id}/join")
            ->assertOk()->assertJsonPath('is_joined', true);
        $this->assertTrue($club->members()->whereKey($user->id)->exists());

        $this->postJson("/api/v1/clubs/{$club->id}/messages", ['body' => 'My prediction is Home'])
            ->assertCreated()->assertJsonPath('message.body', 'My prediction is Home');
        $this->getJson("/api/v1/clubs/{$club->id}/messages")
            ->assertOk()->assertJsonCount(1, 'messages');

        $this->deleteJson("/api/v1/clubs/{$club->id}/leave")
            ->assertOk()->assertJsonPath('is_joined', false);
        $this->assertFalse($club->members()->whereKey($user->id)->exists());
    }
}
