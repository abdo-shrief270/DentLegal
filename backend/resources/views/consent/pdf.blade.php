{{-- The final consent PDF (docs/dental-consent-api.md §12.2). Data comes from ConsentPdf::data(); text is escaped by
     Blade, and the block bodies are already escaped by PdfMarkup. Self-contained: images are data: URIs. --}}
<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head>
<meta charset="utf-8">
<title>{{ $number }}</title>
<style>
@page {
    size: A4;
    margin: 15mm 15mm 17mm 15mm;
    @bottom-left { content: {!! $footer['left'] !!}; font-family: 'Tajawal', sans-serif; font-size: 7pt; color: #555; direction: ltr; }
    @bottom-center { content: "Page " counter(page) " of " counter(pages) "  ·  صفحة " counter(page) " من " counter(pages); font-family: 'Tajawal', sans-serif; font-size: 7pt; color: #555; }
    @bottom-right { content: {!! $footer['right'] !!}; font-family: 'Tajawal', sans-serif; font-size: 7pt; color: #555; direction: ltr; }
}
html { font-family: 'Tajawal', sans-serif; font-size: 10pt; line-height: 1.45; color: #111; }
body { margin: 0; }
.ar { direction: rtl; text-align: right; }
.en { direction: ltr; text-align: left; }
.brand { text-align: center; margin-bottom: 3mm; }
.brand img { max-width: 120mm; width: auto; height: auto; }
.brand .name-ar { font-size: 15pt; font-weight: bold; }
.brand .name-en { font-size: 11pt; direction: ltr; }
.clinic-names { text-align: center; font-size: 10pt; margin-top: 1mm; }
h1 { text-align: center; font-size: 15pt; margin: 3mm 0 1mm; }
h1 .en { display: block; text-align: center; font-size: 12pt; font-weight: normal; }
.parent { text-align: center; font-size: 9pt; margin-bottom: 2mm; }
table.facts { width: 100%; border-collapse: collapse; margin: 2mm 0; }
table.facts td { border: 0.3pt solid #bbb; padding: 1mm 2mm; vertical-align: top; }
table.facts td.label { width: 34%; color: #333; }
table.facts td.value { direction: ltr; text-align: left; font-weight: bold; unicode-bidi: plaintext; }
table.facts.small td { font-size: 8pt; padding: 0.6mm 2mm; }
table.facts.small td.value { font-weight: normal; }
h2 { font-size: 11pt; margin: 4mm 0 1.5mm; border-bottom: 0.5pt solid #888; padding-bottom: 0.5mm; }
ul { margin: 0.5mm 0; padding-inline-start: 5mm; }
p { margin: 0 0 1.2mm; }
table.procedures { width: 100%; border-collapse: collapse; }
table.procedures td { border: 0.3pt solid #bbb; padding: 1mm 2mm; vertical-align: top; width: 50%; }
table.block { width: 100%; border-collapse: collapse; break-inside: avoid; }
table.block tr { break-inside: avoid; }
table.block td { width: 50%; vertical-align: top; padding: 1mm 2mm; }
table.block td.en { border-right: 0.3pt solid #ddd; }
.seq { margin-bottom: 2mm; }
.signing { page-break-inside: avoid; margin-top: 5mm; border: 0.5pt solid #888; padding: 3mm; }
.signing .name { font-size: 12pt; font-weight: bold; margin-top: 1mm; }
.signing .signature { margin: 1mm 0 2mm; text-align: right; }
.signing .signature img { height: 22mm; max-width: 90mm; width: auto; }
.doctor-ack { page-break-inside: avoid; margin-top: 3mm; border: 0.5pt solid #888; padding: 3mm; }
.ltr { direction: ltr; unicode-bidi: embed; }
.watermark { position: fixed; top: 120mm; left: 0; right: 0; text-align: center; font-size: 30pt; color: rgba(200, 0, 0, 0.18); transform: rotate(-30deg); }
</style>
</head>
<body>
@if ($watermark)
<div class="watermark">مسودة غير معتمدة · DRAFT – NOT APPROVED</div>
@endif

<div class="brand">
@if ($logo !== null)
    <img src="{{ $logo['src'] }}" alt="" style="max-height: {{ $logo['height_mm'] }}mm;">
    <div class="clinic-names"><span class="ar">{{ $clinic_ar }}</span>@if ($clinic_en !== null) · <span class="en">{{ $clinic_en }}</span>@endif</div>
@else
    <div class="name-ar">{{ $clinic_ar }}</div>
    @if ($clinic_en !== null)<div class="name-en">{{ $clinic_en }}</div>@endif
@endif
</div>

<h1><span class="ar">{{ $title_ar }}</span><span class="en">{{ $title_en }}</span></h1>
<div class="parent ltr">{{ $number }}</div>
@if ($parent !== null)
<div class="parent">يتعلّق بالإقرار <span class="ltr">{{ $parent['number'] }}</span>@if ($parent['signed_at'] !== null) الموقّع في <span class="ltr">{{ $parent['signed_at'] }}</span>@endif · <span class="en">Relates to consent {{ $parent['number'] }}@if ($parent['signed_at'] !== null) signed at {{ $parent['signed_at'] }}@endif</span></div>
@endif

<table class="facts" id="patient">
@foreach ($patient_rows as [$labelAr, $labelEn, $value])
    <tr><td class="label">{{ $labelAr }} / <span class="en">{{ $labelEn }}</span></td><td class="value">{{ $value }}</td></tr>
@endforeach
</table>
@if ($identity !== [])
<table class="facts small" id="identity">
@foreach ($identity as [$labelAr, $labelEn, $value])
    <tr><td class="label">{{ $labelAr }} / <span class="en">{{ $labelEn }}</span></td><td class="value">{{ $value }}</td></tr>
@endforeach
</table>
@endif

<table class="facts" id="doctor">
@foreach ($doctor_rows as [$labelAr, $labelEn, $value])
    <tr><td class="label">{{ $labelAr }} / <span class="en">{{ $labelEn }}</span></td><td class="value">{{ $value }}</td></tr>
@endforeach
</table>

@if ($procedures !== [])
<h2>الإجراءات / <span class="en">Procedures</span></h2>
<table class="procedures">
@foreach ($procedures as $procedure)
    <tr>
        <td class="ar">{{ $procedure['name_ar'] }}@foreach ($procedure['details'] as [$ar, $en, $value]) — {{ $ar }} <span class="ltr">{{ $value }}</span>@endforeach</td>
        <td class="en">{{ $procedure['name_en'] }}@foreach ($procedure['details'] as [$ar, $en, $value]) — {{ $en }} {{ $value }}@endforeach</td>
    </tr>
@endforeach
</table>
@endif

<h2>نص الإقرار / <span class="en">Consent text</span></h2>
@if ($layout === 'sequential')
    <div class="ar" lang="ar">
    @foreach ($blocks as $block)
        @if ($block['ar'] !== '')<div class="seq" data-key="{{ $block['key'] }}">{!! $block['ar'] !!}</div>@endif
    @endforeach
    </div>
    <div class="en" lang="en">
    @foreach ($blocks as $block)
        @if ($block['en'] !== '')<div class="seq" data-key="{{ $block['key'] }}">{!! $block['en'] !!}</div>@endif
    @endforeach
    </div>
@else
    @foreach ($blocks as $block)
    <table class="block" dir="ltr" data-key="{{ $block['key'] }}"><tr>
        <td class="en" lang="en">{!! $block['en'] !!}</td>
        <td class="ar" lang="ar">{!! $block['ar'] !!}</td>
    </tr></table>
    @endforeach
@endif

<div class="signing" id="signing">
    <div class="role">{{ $signatory['role_ar'] }} / <span class="en">{{ $signatory['role_en'] }}</span></div>
    <div class="name">{{ $signatory['name'] }}</div>
    <div class="signature"><img src="{{ $signatory['signature'] }}" alt=""></div>
    <table class="facts">
        @if ($signatory['relation'] !== null)<tr><td class="label">صلة الموقّع بالمريض / <span class="en">Relation</span></td><td class="value">{{ $signatory['relation'] }}</td></tr>@endif
        @if ($signatory['id_last4'] !== null)<tr><td class="label">آخر 4 أرقام من الهوية / <span class="en">ID last 4</span></td><td class="value">{{ $signatory['id_last4'] }}</td></tr>@endif
        <tr><td class="label">وقت التأكيد / <span class="en">Confirmed at</span></td><td class="value">{{ $signatory['confirmed_at'] }}</td></tr>
        <tr><td class="label">رقم النسخة / <span class="en">Revision no.</span></td><td class="value">{{ $signatory['revision_no'] }}</td></tr>
    </table>
</div>

<div class="doctor-ack" id="doctor-ack">
    <p class="ar">اعتمد الطبيب هذا الإقرار بعد مراجعته.</p>
    <p class="en">The doctor reviewed and finalised this consent.</p>
    <table class="facts" id="doctor-ack-facts">
        <tr><td class="label">الطبيب / <span class="en">Doctor</span></td><td class="value">{{ $doctor_ack['name'] }}</td></tr>
        @if ($doctor_ack['licence_no'] !== null)<tr><td class="label">رقم الترخيص المهني / <span class="en">Licence no.</span></td><td class="value">{{ $doctor_ack['licence_no'] }}</td></tr>@endif
        <tr><td class="label">وقت الاعتماد / <span class="en">Finalised at</span></td><td class="value">{{ $doctor_ack['finalized_at'] }}</td></tr>
        <tr><td class="label">رمز التحقق / <span class="en">Verification code</span></td><td class="value">{{ $verification_code }}</td></tr>
    </table>
</div>
</body>
</html>
