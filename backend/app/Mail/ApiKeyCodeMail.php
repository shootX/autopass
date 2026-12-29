<?php

namespace App\Mail;

use Illuminate\Bus\Queueable;
use Illuminate\Mail\Mailable;
use Illuminate\Mail\Mailables\Content;
use Illuminate\Mail\Mailables\Envelope;
use Illuminate\Mail\Mailables\Headers;
use Illuminate\Queue\SerializesModels;

/** The one-time code a company types to see its API key. */
class ApiKeyCodeMail extends Mailable
{
    use Queueable, SerializesModels;

    public function __construct(public string $code, public int $minutes) {}

    public function envelope(): Envelope
    {
        return new Envelope(subject: 'Autopass · API გასაღების კოდი');
    }

    public function headers(): Headers
    {
        return new Headers(text: ['X-Mailer' => 'Autopass']);
    }

    public function content(): Content
    {
        return new Content(view: 'mail.verification', with: [
            'title' => 'Autopass · API გასაღების კოდი',
            'eyebrow' => 'Autopass Business',
            'heading' => 'API გასაღების კოდი',
            'intro' => 'კომპანიის API გასაღების სანახავად',
            'ignore' => 'თუ კოდი თქვენ არ მოგითხოვიათ, არავის გაუზიაროთ და შეცვალეთ პანელის პაროლი.',
        ]);
    }
}
