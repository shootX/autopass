@extends('mail.layout')

@section('title', $title ?? 'Autopass · ელფოსტის დადასტურება')
@section('preheader', 'თქვენი Autopass-ის ერთჯერადი კოდი: '.$code)
@section('eyebrow', $eyebrow ?? 'Autopass')
@section('heading', $heading ?? 'ელფოსტის დადასტურება')

@section('content')
<div style="font-size:16px;line-height:26px;color:#45505F;">
    გამარჯობა!
    <br><br>
    {{ $intro ?? 'ელფოსტის მისამართის დასადასტურებლად' }} გამოიყენეთ ქვემოთ მოცემული კოდი.
</div>

<!-- Code -->
<table width="100%" cellpadding="0" cellspacing="0" border="0" style="margin:32px 0;background-color:#DCEBE4;border-radius:16px;">
    <tr>
        <td align="center" style="padding:26px 10px;">
            <div class="code" style="font-size:42px;line-height:50px;font-weight:700;letter-spacing:12px;padding-left:12px;color:#133A6B;font-family:Consolas,Menlo,monospace;">{{ $code }}</div>
        </td>
    </tr>
</table>

<div style="font-size:14px;line-height:22px;color:#45505F;">
    კოდი მოქმედებს <strong style="color:#133A6B;">{{ $minutes ?? (int) config('security.sms_ttl_minutes') }} წუთის</strong> განმავლობაში.
</div>
<div style="margin-top:16px;font-size:13px;line-height:20px;color:#9AA6B4;">
    {{ $ignore ?? 'თუ დადასტურება არ მოგითხოვიათ, უბრალოდ უგულებელყავით ეს წერილი.' }}
</div>
@endsection
