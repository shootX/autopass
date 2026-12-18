<?php

namespace App\Console\Commands;

use App\Services\Sms\SmsGateway;
use App\Services\Sms\SmsMessage;
use App\Services\Sms\SmsStatus;
use App\Support\Phone;
use Illuminate\Console\Command;
use Illuminate\Support\Str;

/**
 * Operator check after setting SMSOFFICE_API_KEY on the server: sends one short text
 * through the configured gateway and explains the provider's answer.
 */
class SendTestSms extends Command
{
    protected $signature = 'sms:test {phone : Georgian mobile, e.g. 555123456}';

    protected $description = 'Send one test SMS through the configured gateway (SMS_DRIVER)';

    /** SMSOffice error codes from https://www.smsoffice.ge/integration/ */
    private const OFFICE_ERRORS = [
        10 => 'destination contains non-Georgian numbers',
        20 => 'balance is too low',
        40 => 'text is too long',
        60 => 'content is missing',
        70 => 'numbers are missing',
        75 => 'number is on the stop list',
        76 => 'number has a wrong format',
        77 => 'number is on the stop list or has a wrong format',
        80 => 'no user for this key (check SMSOFFICE_API_KEY)',
        110 => 'sender is not valid (check SMSOFFICE_SENDER)',
        120 => 'API access is not enabled in the SMSOffice profile',
        150 => 'sender is not registered at SMSOffice (check SMSOFFICE_SENDER)',
        500 => 'key is missing (set SMSOFFICE_API_KEY)',
        -100 => 'temporary provider outage, try again',
    ];

    public function handle(SmsGateway $gateway): int
    {
        $local = Phone::normalize((string) $this->argument('phone'));
        if ($local === null) {
            $this->error('Phone must be a Georgian mobile like 555123456.');

            return self::INVALID;
        }

        $message = new SmsMessage(
            destination: Phone::forSms($local),
            content: 'Autopass.ge: სატესტო შეტყობინება / test message',
            purpose: 'test',
            reference: 'test'.Str::lower(Str::random(12)),
        );

        $this->line('Driver: '.config('sms.driver').', sender: '.config('sms.office.sender'));
        $result = $gateway->send($message);

        if ($result->ok()) {
            $this->info($result->status === SmsStatus::Simulated
                ? 'Simulated only (SMS_DRIVER=mock): nothing was sent to the phone.'
                : 'Accepted by SMSOffice. Reference: '.$result->reference);

            return self::SUCCESS;
        }

        $why = $result->errorCode !== null
            ? (self::OFFICE_ERRORS[$result->errorCode] ?? 'see SMSOffice error list')
            : ($result->reason ?? 'unknown');
        $this->error(sprintf(
            'Not sent: %s (code %s, %s).',
            $result->status->value,
            $result->errorCode ?? '-',
            $why,
        ));

        return self::FAILURE;
    }
}
