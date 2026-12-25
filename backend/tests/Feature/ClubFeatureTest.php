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
        Sanctum::actingAs($user, ['*']);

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

    public function test_message_pagination_limit_returns_latest_one_hundred_messages(): void
    {
        $user = User::create(['pubkey' => str_repeat('a', 64)]);
        $club = Club::create(['name' => 'Pagination Club', 'short_name' => 'PC']);
        Sanctum::actingAs($user, ['*']);
        $club->members()->attach($user->id);

        foreach (range(1, 105) as $index) {
            $club->messages()->create([
                'user_id' => $user->id,
                'body' => "Message {$index}",
                'pinned' => false,
            ]);
        }

        $this->getJson("/api/v1/clubs/{$club->id}/messages")
            ->assertOk()
            ->assertJsonCount(100, 'messages');
    }

    public function test_empty_message_is_rejected(): void
    {
        $user = User::create(['pubkey' => str_repeat('b', 64)]);
        $club = Club::create(['name' => 'Validation Club', 'short_name' => 'VC']);
        Sanctum::actingAs($user, ['*']);
        $club->members()->attach($user->id);

        $this->postJson("/api/v1/clubs/{$club->id}/messages", ['body' => ''])
            ->assertUnprocessable();

        $this->postJson("/api/v1/clubs/{$club->id}/messages", ['body' => '   '])
            ->assertUnprocessable();
    }
}
