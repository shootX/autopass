<?php

namespace App\Mail;

use App\Models\SiteLead;
use Illuminate\Bus\Queueable;
use Illuminate\Mail\Mailable;
use Illuminate\Mail\Mailables\Content;
use Illuminate\Mail\Mailables\Envelope;
use Illuminate\Queue\SerializesModels;

/** A company left its phone in the business form of autopass.ge: the team hears of it at once (2026-12-29). */
class SiteLeadMail extends Mailable
{
    use Queueable, SerializesModels;

    public function __construct(public SiteLead $lead, public string $adminUrl) {}

    public function envelope(): Envelope
    {
        return new Envelope(subject: 'Autopass · ახალი მოთხოვნა საიტიდან: '.$this->lead->company);
    }

    public function content(): Content
    {
        return new Content(view: 'mail.site-lead');
    }
}
