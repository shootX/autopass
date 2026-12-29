@extends('mail.layout')

@section('title', 'Autopass · მოწვევა კომპანიის ანგარიშზე')
@section('preheader', 'Autopass გიწვევთ: შეავსეთ კომპანიის მონაცემები და ანგარიში მაშინვე გააქტიურდება.')
@section('eyebrow', 'Autopass Business')
@section('heading', 'მოგიწვიეთ Autopass-ის კომპანიის პანელში')
@section('subheading', 'მართეთ თქვენი ავტოპარკის რეცხვა და ქიმწმენდა ერთ სივრცეში.')

@section('content')
<div style="font-size:16px;line-height:26px;color:#45505F;">
    გამარჯობა@if($companyName), <strong style="color:#133A6B;">{{ $companyName }}</strong>@endif!
    <br><br>
    Autopass გიწვევთ კორპორატიული ანგარიშის შესაქმნელად. დააჭირეთ ღილაკს, შეავსეთ კომპანიის მონაცემები და დააყენეთ პაროლი. ანგარიში რეგისტრაციისთანავე გააქტიურდება.
</div>

<!-- Button -->
<table cellpadding="0" cellspacing="0" border="0" align="center" style="margin:32px auto;">
    <tr>
        <td align="center" bgcolor="#133A6B" style="border-radius:999px;">
            <a href="{{ $url }}" target="_blank" style="display:inline-block;padding:16px 36px;font-size:16px;font-weight:700;color:#FFFFFF;text-decoration:none;border-radius:999px;">
                რეგისტრაციის დაწყება
            </a>
        </td>
    </tr>
</table>

<!-- Steps -->
<table width="100%" cellpadding="0" cellspacing="0" border="0" style="background-color:#DCEBE4;border-radius:16px;">
    <tr><td style="padding:20px 24px;">
        <div style="font-size:13px;font-weight:700;color:#133A6B;margin-bottom:10px;">როგორ მუშაობს</div>
        @foreach(['შეავსეთ კომპანიის რეკვიზიტები და საკონტაქტო პირი', 'დააყენეთ პანელის პაროლი', 'დაამატეთ ავტომობილები და მძღოლები'] as $i => $step)
            <table cellpadding="0" cellspacing="0" border="0" style="margin-top:{{ $i ? 8 : 0 }}px;">
                <tr>
                    <td valign="top" style="width:28px;">
                        <div style="width:22px;height:22px;line-height:22px;border-radius:11px;background-color:#133A6B;color:#FFFFFF;font-size:12px;font-weight:700;text-align:center;">{{ $i + 1 }}</div>
                    </td>
                    <td style="font-size:14px;line-height:22px;color:#45505F;">{{ $step }}</td>
                </tr>
            </table>
        @endforeach
    </td></tr>
</table>

<div style="margin-top:24px;font-size:14px;line-height:22px;color:#45505F;">
    ბმული მოქმედებს <strong style="color:#133A6B;">{{ $days }} დღე</strong> და მხოლოდ ერთხელ გამოიყენება. შესვლის სახელი იქნება კომპანიის საიდენტიფიკაციო კოდი.
</div>
<div style="margin-top:16px;font-size:12px;line-height:18px;color:#9AA6B4;word-break:break-all;">
    თუ ღილაკი არ მუშაობს, გახსენით ეს ბმული:<br>
    <a href="{{ $url }}" style="color:#133A6B;">{{ $url }}</a>
</div>
<div style="margin-top:16px;font-size:13px;line-height:20px;color:#9AA6B4;">
    თუ ეს წერილი შეცდომით მიიღეთ, უბრალოდ უგულებელყავით იგი.
</div>

@endsection
