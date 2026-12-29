@extends('mail.layout')

@section('title', 'Autopass · პაროლის აღდგენა')
@section('preheader', 'პაროლის აღდგენის ბმული თქვენი Autopass-ის ანგარიშისთვის.')
@section('eyebrow', 'Autopass')
@section('heading', 'პაროლის აღდგენა')
@section('subheading', 'დააყენეთ ახალი პაროლი ქვემოთ მოცემული ღილაკით.')

@section('content')
<div style="font-size:16px;line-height:26px;color:#45505F;">
    გამარჯობა!
    <br><br>
    მივიღეთ მოთხოვნა თქვენი ანგარიშის პაროლის აღდგენაზე. ახალი პაროლის დასაყენებლად დააჭირეთ ღილაკს.
</div>

<!-- Button -->
<table cellpadding="0" cellspacing="0" border="0" align="center" style="margin:32px auto;">
    <tr>
        <td align="center" bgcolor="#133A6B" style="border-radius:999px;">
            <a href="{{ $url }}" target="_blank" style="display:inline-block;padding:16px 36px;font-size:16px;font-weight:700;color:#FFFFFF;text-decoration:none;border-radius:999px;">
                პაროლის შეცვლა
            </a>
        </td>
    </tr>
</table>

<div style="font-size:14px;line-height:22px;color:#45505F;">
    ბმული მოქმედებს <strong style="color:#133A6B;">{{ $minutes }} წუთის</strong> განმავლობაში.
</div>
<div style="margin-top:16px;font-size:12px;line-height:18px;color:#9AA6B4;word-break:break-all;">
    თუ ღილაკი არ მუშაობს, გახსენით ეს ბმული:<br>
    <a href="{{ $url }}" style="color:#133A6B;">{{ $url }}</a>
</div>
<div style="margin-top:16px;font-size:13px;line-height:20px;color:#9AA6B4;">
    თუ პაროლის აღდგენა არ მოგითხოვიათ, უბრალოდ უგულებელყავით ეს წერილი. პაროლი არ შეიცვლება.
</div>
@endsection
