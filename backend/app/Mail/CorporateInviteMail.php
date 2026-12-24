<?php

namespace App\Mail;

use Illuminate\Bus\Queueable;
use Illuminate\Mail\Mailable;
use Illuminate\Mail\Mailables\Content;
use Illuminate\Mail\Mailables\Envelope;
use Illuminate\Mail\Mailables\Headers;
use Illuminate\Queue\SerializesModels;

class CorporateInviteMail extends Mailable
{
    use Queueable, SerializesModels;

    public function __construct(
        public ?string $companyName,
        public string $url,
        public int $days
    ) {}

    public function envelope(): Envelope
    {
        return new Envelope(
            subject: 'Autopass · მოწვევა კომპანიის ანგარიშზე',
        );
    }

    public function headers(): Headers
    {
        return new Headers(text: [
            'X-Mailer' => 'Autopass',
        ]);
    }

    public function content(): Content
    {
        return new Content(
            view: 'mail.corporate-invite',
            text: 'mail.corporate-invite-text',
        );
    }
}
