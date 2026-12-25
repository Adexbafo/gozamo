<?php

namespace App\Logging;

use App\Support\SecretRedactor;
use Monolog\LogRecord;
use Monolog\Processor\ProcessorInterface;

/**
 * Redacts custodial secrets (nsec, NWC URIs, bunker URIs, bearer/Nostr auth headers)
 * before records reach any Laravel log handler.
 */
final class RedactSecretsProcessor implements ProcessorInterface
{
    public function __invoke(LogRecord $record): LogRecord
    {
        return $record->with(
            message: SecretRedactor::redactString($record->message),
            context: SecretRedactor::redactArray($record->context),
            extra: SecretRedactor::redactArray($record->extra),
        );
    }
}
