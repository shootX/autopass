@extends('mail.layout')

@section('title', 'Autopass · დროებითი პაროლი')
@section('preheader', 'თქვენთვის შეიქმნა Autopass-ის ანგარიში. შესვლის მონაცემები წერილშია.')
@section('eyebrow', 'Autopass')
@section('heading', 'თქვენი ანგარიში მზადაა')
@section('subheading', 'შედით დროებითი პაროლით და პირველივე შესვლისას შეცვალეთ იგი.')

@section('content')
<div style="font-size:16px;line-height:26px;color:#45505F;">
    გამარჯობა, <strong style="color:#133A6B;">{{ $accountName }}</strong>!
    <br><br>
    თქვენთვის შეიქმნა Autopass-ის ანგარიში. შესასვლელად გამოიყენეთ ქვემოთ მოცემული მონაცემები.
</div>

<!-- Credentials -->
<table width="100%" cellpadding="0" cellspacing="0" border="0" style="margin:32px 0;background-color:#DCEBE4;border-radius:16px;">
    <tr><td style="padding:22px 24px;">
        <div style="font-size:13px;line-height:20px;color:#45505F;">შესვლის სახელი</div>
        <div style="font-size:18px;line-height:26px;font-weight:700;color:#133A6B;margin:4px 0 16px 0;word-break:break-all;">{{ $login }}</div>
        <div style="font-size:13px;line-height:20px;color:#45505F;">დროებითი პაროლი</div>
        <div class="code" style="font-size:26px;line-height:34px;font-weight:700;letter-spacing:3px;color:#133A6B;margin-top:4px;font-family:Consolas,Menlo,monospace;">{{ $temporaryPassword }}</div>
    </td></tr>
</table>

<div style="font-size:14px;line-height:22px;color:#45505F;">
    პაროლი მოქმედებს <strong style="color:#133A6B;">{{ $hours }} საათის</strong> განმავლობაში. პირველი შესვლის შემდეგ აუცილებლად შეცვალეთ იგი.
</div>
<div style="margin-top:16px;font-size:13px;line-height:20px;color:#9AA6B4;">
    თუ ეს წერილი შეცდომით მიიღეთ, უბრალოდ უგულებელყავით იგი.
</div>
@endsection
