<?php

namespace App\Providers;

use App\Contracts\NostrEventVerifierInterface;
use App\Contracts\PaymentGatewayInterface;
use App\Services\MockNostrEventVerifier;
use App\Services\MockPaymentGateway;
use App\Services\SchnorrNostrEventVerifier;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    /**
     * Register any application services.
     */
    public function register(): void
    {
        $this->app->singleton(PaymentGatewayInterface::class, MockPaymentGateway::class);
        $this->app->bind(NostrEventVerifierInterface::class, function ($app) {
            if (! app()->isProduction() && (app()->environment('testing') || config('nostr.mock_verification', true))) {
                return $app->make(MockNostrEventVerifier::class);
            }

            return $app->make(SchnorrNostrEventVerifier::class);
        });
    }

    /**
     * Bootstrap any application services.
     */
    public function boot(): void
    {
        //
    }
}
