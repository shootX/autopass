<?php

use App\Mail\ApiKeyCodeMail;
use App\Mail\CorporateInviteMail;
use App\Mail\PasswordResetMail;
use App\Mail\TemporaryPasswordMail;
use App\Mail\VerificationMail;
use App\Models\User;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Facades\Password;

// Every e-mail uses the shared navy/mint frame of the corporate invite, never the old green/lime one.
dataset('mails', [
    'invite' => [fn () => new CorporateInviteMail('Fleet', 'https://autopass.ge/partner/register/x', 7), 'რეგისტრაციის დაწყება'],
    'verification' => [fn () => new VerificationMail('123456'), '123456'],
    'api key code' => [fn () => new ApiKeyCodeMail('654321', 10), 'API გასაღების კოდი'],
    'temporary password' => [fn () => new TemporaryPasswordMail('Fleet', '405123456', 'Tmp-Pass-1', 24), 'Tmp-Pass-1'],
    'password reset' => [fn () => new PasswordResetMail('https://autopass.ge/password/reset/t', 60), 'პაროლის შეცვლა'],
]);

it('renders every mail in the Autopass brand frame', function (Closure $make, string $text) {
    $html = $make()->render();

    expect($html)->toContain($text)
        ->toContain('#133A6B')->toContain('#9CCBB8')->toContain('#0B2545')
        ->toContain('alt="autopass"')->toContain('image/png')
        ->not->toContain('#14482F')->not->toContain('#B5DD3A');
})->with('mails');

it('sends the forgot-password link as the branded mail', function () {
    Mail::fake();
    $user = makeUser('555960099', User::ROLE_ADMIN);
    $user->forceFill(['email' => 'admin@example.com'])->save();

    Password::sendResetLink(['email' => 'admin@example.com']);

    Mail::assertSent(PasswordResetMail::class, fn ($mail) => $mail->hasTo('admin@example.com')
        && str_contains($mail->url, '/password/reset/') && $mail->minutes === 60);
});
