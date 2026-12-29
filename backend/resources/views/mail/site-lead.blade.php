@extends('mail.layout')

@section('title', 'Autopass · ახალი მოთხოვნა საიტიდან')
@section('preheader', $lead->company.' · '.$lead->phone)
@section('eyebrow', 'Autopass Business')
@section('heading', 'ახალი მოთხოვნა საიტიდან')
@section('subheading', 'კომპანიამ autopass.ge-ზე დატოვა ნომერი.')

@section('content')
<table cellpadding="0" cellspacing="0" border="0" width="100%" style="font-size:16px;line-height:26px;color:#45505F;">
    <tr><td style="padding:4px 0;width:120px;color:#9AA6B4;">კომპანია</td><td style="padding:4px 0;color:#133A6B;font-weight:700;">{{ $lead->company }}</td></tr>
    <tr><td style="padding:4px 0;color:#9AA6B4;">ტელეფონი</td><td style="padding:4px 0;color:#133A6B;font-weight:700;">{{ $lead->phone }}</td></tr>
    <tr><td style="padding:4px 0;color:#9AA6B4;">ენა</td><td style="padding:4px 0;">{{ $lead->lang ?: 'ka' }}</td></tr>
    <tr><td style="padding:4px 0;color:#9AA6B4;">დრო</td><td style="padding:4px 0;">{{ $lead->created_at?->timezone('Asia/Tbilisi')->format('d.m.Y H:i') }}</td></tr>
</table>

<table cellpadding="0" cellspacing="0" border="0" align="center" style="margin:32px auto 0;">
    <tr>
        <td align="center" bgcolor="#133A6B" style="border-radius:999px;">
            <a href="{{ $adminUrl }}" target="_blank" style="display:inline-block;padding:16px 36px;font-size:16px;font-weight:700;color:#FFFFFF;text-decoration:none;border-radius:999px;">
                მოთხოვნების ნახვა
            </a>
        </td>
    </tr>
</table>
@endsection
