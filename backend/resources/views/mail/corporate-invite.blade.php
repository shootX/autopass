<!DOCTYPE html>
<html lang="ka">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <meta http-equiv="X-UA-Compatible" content="IE=edge">
    <meta name="color-scheme" content="light">
    <title>Autopass · მოწვევა კომპანიის ანგარიშზე</title>
    <style>
        body { margin:0; padding:0; background-color:#f4f6f8; font-family:Arial, Helvetica, sans-serif; color:#14482F; }
        table { border-spacing:0; border-collapse:collapse; }
        a { color:#14482F; }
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
<div style="display:none;max-height:0;overflow:hidden;opacity:0;color:#f4f6f8;">
    Autopass გიწვევთ: შეავსეთ კომპანიის მონაცემები და ანგარიში მაშინვე გააქტიურდება.
</div>

<table width="100%" cellpadding="0" cellspacing="0" border="0" style="background-color:#f4f6f8;padding:40px 10px;">
    <tr>
        <td align="center">
            <table class="container" width="600" cellpadding="0" cellspacing="0" border="0" style="width:600px;max-width:600px;background-color:#ffffff;border-radius:12px;overflow:hidden;">

                <!-- Logo -->
                <tr>
                    <td align="center" style="padding:32px 20px 28px 20px;">
                        @isset($message)
                            <img src="{{ $message->embed(public_path('brand/logo-email.png')) }}" width="184" height="40" alt="autopass" style="display:block;border:0;width:184px;height:40px;">
                        @else
                            <img src="{{ rtrim((string) config('app.url'), '/') }}/brand/logo-email.png" width="184" height="40" alt="autopass" style="display:block;border:0;width:184px;height:40px;">
                        @endisset
                    </td>
                </tr>

                <!-- Hero -->
                <tr>
                    <td class="hero" style="background-color:#14482F;padding:40px 50px;border-bottom:4px solid #B5DD3A;">
                        <div style="font-size:12px;line-height:18px;letter-spacing:2px;text-transform:uppercase;color:#B5DD3A;font-weight:700;">
                            Autopass Business
                        </div>
                        <div class="hero-title" style="margin-top:10px;font-size:28px;line-height:36px;font-weight:700;color:#ffffff;">
                            მოგიწვიეთ Autopass-ის კომპანიის პანელში
                        </div>
                        <div style="margin-top:12px;font-size:15px;line-height:24px;color:#d6e3db;">
                            მართეთ თქვენი ავტოპარკის რეცხვა და ქიმწმენდა ერთ სივრცეში.
                        </div>
                    </td>
                </tr>

                <!-- Content -->
                <tr>
                    <td class="content" style="padding:36px 50px 40px 50px;">
                        <div style="font-size:16px;line-height:26px;color:#5f6b78;">
                            გამარჯობა@if($companyName), <strong style="color:#14482F;">{{ $companyName }}</strong>@endif!
                            <br><br>
                            Autopass გიწვევთ კორპორატიული ანგარიშის შესაქმნელად. დააჭირეთ ღილაკს, შეავსეთ კომპანიის მონაცემები და დააყენეთ პაროლი. ანგარიში რეგისტრაციისთანავე გააქტიურდება.
                        </div>

                        <!-- Button -->
                        <table cellpadding="0" cellspacing="0" border="0" align="center" style="margin:32px auto;">
                            <tr>
                                <td align="center" bgcolor="#B5DD3A" style="border-radius:10px;">
                                    <a href="{{ $url }}" target="_blank" style="display:inline-block;padding:16px 36px;font-size:16px;font-weight:700;color:#14482F;text-decoration:none;border-radius:10px;">
                                        რეგისტრაციის დაწყება
                                    </a>
                                </td>
                            </tr>
                        </table>

                        <!-- Steps -->
                        <table width="100%" cellpadding="0" cellspacing="0" border="0" style="background-color:#f6f9f4;border-radius:10px;">
                            <tr><td style="padding:20px 24px;">
                                <div style="font-size:13px;font-weight:700;color:#14482F;margin-bottom:10px;">როგორ მუშაობს</div>
                                @foreach(['შეავსეთ კომპანიის რეკვიზიტები და საკონტაქტო პირი', 'დააყენეთ პანელის პაროლი', 'დაამატეთ ავტომობილები და მძღოლები'] as $i => $step)
                                    <table cellpadding="0" cellspacing="0" border="0" style="margin-top:{{ $i ? 8 : 0 }}px;">
                                        <tr>
                                            <td valign="top" style="width:28px;">
                                                <div style="width:22px;height:22px;line-height:22px;border-radius:11px;background-color:#14482F;color:#B5DD3A;font-size:12px;font-weight:700;text-align:center;">{{ $i + 1 }}</div>
                                            </td>
                                            <td style="font-size:14px;line-height:22px;color:#5f6b78;">{{ $step }}</td>
                                        </tr>
                                    </table>
                                @endforeach
                            </td></tr>
                        </table>

                        <div style="margin-top:24px;font-size:14px;line-height:22px;color:#7a8694;">
                            ბმული მოქმედებს <strong style="color:#14482F;">{{ $days }} დღე</strong> და მხოლოდ ერთხელ გამოიყენება. შესვლის სახელი იქნება კომპანიის საიდენტიფიკაციო კოდი.
                        </div>
                        <div style="margin-top:16px;font-size:12px;line-height:18px;color:#9aa3ad;word-break:break-all;">
                            თუ ღილაკი არ მუშაობს, გახსენით ეს ბმული:<br>
                            <a href="{{ $url }}" style="color:#14482F;">{{ $url }}</a>
                        </div>
                        <div style="margin-top:16px;font-size:13px;line-height:20px;color:#9aa3ad;">
                            თუ ეს წერილი შეცდომით მიიღეთ, უბრალოდ უგულებელყავით იგი.
                        </div>
                    </td>
                </tr>

                <!-- Footer -->
                <tr>
                    <td align="center" style="background-color:#14482F;border-top:4px solid #B5DD3A;padding:26px 30px;">
                        <div style="font-size:12px;line-height:18px;color:#9fb1c5;">
                            © {{ date('Y') }} Autopass · <a href="https://autopass.ge" style="color:#B5DD3A;text-decoration:none;">autopass.ge</a>
                        </div>
                    </td>
                </tr>
            </table>
        </td>
    </tr>
</table>
</body>
</html>
