<?php

namespace App\Providers;

use App\Contracts\NostrEventVerifierInterface;
use App\Contracts\PaymentGatewayInterface;
use App\Logging\RedactSecretsProcessor;
use App\Services\MockNostrEventVerifier;
use App\Services\MockPaymentGateway;
use App\Services\Nip05VerificationService;
use App\Services\PayoutRoutingService;
use App\Services\SafeWellKnownClient;
use App\Services\SchnorrNostrEventVerifier;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;
use Monolog\Logger as MonologLogger;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        $this->app->singleton(PaymentGatewayInterface::class, MockPaymentGateway::class);
        $this->app->singleton(SafeWellKnownClient::class, fn () => new SafeWellKnownClient);
        $this->app->singleton(Nip05VerificationService::class);
        $this->app->singleton(PayoutRoutingService::class);

        $this->app->bind(NostrEventVerifierInterface::class, function ($app) {
            if (app()->environment(['local', 'testing']) && config('nostr.mock_verification', false) === true) {
                return $app->make(MockNostrEventVerifier::class);
            }

            return $app->make(SchnorrNostrEventVerifier::class);
        });
    }

    public function boot(): void
    {
        $this->configureRateLimiters();
        $this->configureLogRedaction();
    }

    private function configureRateLimiters(): void
    {
        RateLimiter::for('auth', fn (Request $request) => Limit::perMinute(15)->by($request->ip()));
        RateLimiter::for('predictions', fn (Request $request) => Limit::perMinute(20)->by($request->user()?->id ?: $request->ip()));
        RateLimiter::for('claims', fn (Request $request) => Limit::perMinute(10)->by($request->user()?->id ?: $request->ip()));
        RateLimiter::for('clubs', fn (Request $request) => Limit::perMinute(30)->by($request->user()?->id ?: $request->ip()));
        RateLimiter::for('outbound-verify', fn (Request $request) => Limit::perMinute(10)->by($request->user()?->id ?: $request->ip()));
    }

    private function configureLogRedaction(): void
    {
        $driver = Log::getLogger();
        if ($driver instanceof MonologLogger) {
            $driver->pushProcessor(new RedactSecretsProcessor);
        }
    }
}
