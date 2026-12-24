<!DOCTYPE html>
<html lang="ka">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <meta http-equiv="X-UA-Compatible" content="IE=edge">
    <meta name="color-scheme" content="light">
    <title>Autopass · მოწვევა კომპანიის ანგარიშზე</title>
    <style>
        body { margin:0; padding:0; background-color:#F1F4F7; font-family:FiraGO, Arial, Helvetica, sans-serif; color:#133A6B; }
        table { border-spacing:0; border-collapse:collapse; }
        a { color:#133A6B; }
        @media only screen and (max-width:600px) {
            .container { width:100% !important; }
            .content { padding:30px 20px !important; }
            .hero { padding:30px 20px !important; }
            .hero-title { font-size:24px !important; line-height:32px !important; }
        }
    </style>
</head>
<body>
{{-- Preheader: the line mail apps show next to the subject. --}}
<div style="display:none;max-height:0;overflow:hidden;opacity:0;color:#F1F4F7;">
    Autopass გიწვევთ: შეავსეთ კომპანიის მონაცემები და ანგარიში მაშინვე გააქტიურდება.
</div>

<table width="100%" cellpadding="0" cellspacing="0" border="0" style="background-color:#F1F4F7;padding:40px 10px;">
    <tr>
        <td align="center">
            <table class="container" width="600" cellpadding="0" cellspacing="0" border="0" style="width:600px;max-width:600px;background-color:#ffffff;border-radius:12px;overflow:hidden;">

                <!-- Logo -->
                <tr>
                    <td align="center" style="padding:32px 20px 28px 20px;">
                        @isset($message)
                            <img src="{{ $message->embed(public_path('brand/logo-email.png')) }}" width="184" height="44" alt="autopass" style="display:block;border:0;width:184px;height:44px;">
                        @else
                            <img src="{{ rtrim((string) config('app.url'), '/') }}/brand/logo-email.png" width="184" height="44" alt="autopass" style="display:block;border:0;width:184px;height:44px;">
                        @endisset
                    </td>
                </tr>

                <!-- Hero -->
                <tr>
                    <td class="hero" style="background-color:#133A6B;padding:40px 50px;border-bottom:4px solid #9CCBB8;">
                        <div style="font-size:12px;line-height:18px;letter-spacing:2px;text-transform:uppercase;color:#9CCBB8;font-weight:700;">
                            Autopass Business
                        </div>
                        <div class="hero-title" style="margin-top:10px;font-size:28px;line-height:36px;font-weight:700;color:#ffffff;">
                            მოგიწვიეთ Autopass-ის კომპანიის პანელში
                        </div>
                        <div style="margin-top:12px;font-size:15px;line-height:24px;color:#C3D2E3;">
                            მართეთ თქვენი ავტოპარკის რეცხვა და ქიმწმენდა ერთ სივრცეში.
                        </div>
                    </td>
                </tr>

                <!-- Content -->
                <tr>
                    <td class="content" style="padding:36px 50px 40px 50px;">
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
                    </td>
                </tr>

                <!-- Footer -->
                <tr>
                    <td align="center" style="background-color:#0B2545;border-top:4px solid #9CCBB8;padding:26px 30px;">
                        <div style="font-size:12px;line-height:18px;color:#C3D2E3;">
                            © {{ date('Y') }} Autopass · <a href="https://autopass.ge" style="color:#9CCBB8;text-decoration:none;">autopass.ge</a>
                        </div>
                    </td>
                </tr>
            </table>
        </td>
    </tr>
</table>
</body>
</html>
