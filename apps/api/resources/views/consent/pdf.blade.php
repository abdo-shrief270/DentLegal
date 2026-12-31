{{-- The final consent PDF (docs/dental-consent-api.md §12.2), laid out like the client's own consent forms: the clinic
     header, a title bar, the patient table, "Declaration & Consent" in English and Arabic side by side, the signatures
     and the tooth charts. Data comes from ConsentPdf::data(); text is escaped by Blade, and the block bodies are already
     escaped by PdfMarkup. Self-contained: images are data: URIs. --}}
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
html { font-family: 'Tajawal', sans-serif; font-size: 9.5pt; line-height: 1.45; color: #1b2430; }
body { margin: 0; }
.ar { direction: rtl; text-align: right; }
.en { direction: ltr; text-align: left; }
.ltr { direction: ltr; unicode-bidi: embed; }
span.en { unicode-bidi: isolate; }
p { margin: 0 0 1.2mm; }
ul { margin: 0.5mm 0; padding-inline-start: 5mm; }
li { margin-bottom: 0.6mm; }
strong { color: #10243e; }

/* Clinic header: Arabic details on the right, English on the left, the logo in the middle. */
table.head { width: 100%; border-collapse: collapse; border-bottom: 1.2pt solid #12467a; margin-bottom: 3mm; }
table.head td { vertical-align: middle; padding: 0 0 2mm; font-size: 8.5pt; color: #333; }
table.head td.mid { width: 34%; text-align: center; }
table.head .label { font-weight: bold; color: #10243e; }
.brand img { max-width: 120mm; width: auto; height: auto; }
.brand .name-ar { font-size: 12pt; font-weight: bold; color: #12467a; }
.brand .name-en { font-size: 10pt; font-weight: bold; color: #12467a; direction: ltr; }
.tooth-mark { display: inline-block; width: 13mm; height: 13mm; border: 1.2pt solid #12467a; border-radius: 50%; }

/* Title bar. */
.title { background: #12467a; color: #fff; border-radius: 2.5mm; padding: 2.2mm 4mm; text-align: center; margin-bottom: 1.5mm; }
.title .t-ar { font-size: 14pt; font-weight: bold; display: block; }
.title .t-en { font-size: 10.5pt; font-weight: bold; display: block; direction: ltr; }
.meta { text-align: center; font-size: 8pt; color: #555; margin-bottom: 2.5mm; }

/* Fact tables (patient, physician): label cells tinted, values plain. */
table.facts { width: 100%; border-collapse: collapse; margin: 0 0 2.5mm; }
table.facts td { border: 0.5pt solid #c9d6e6; padding: 1.4mm 2mm; vertical-align: middle; }
table.facts td.label { background: #eef3fa; color: #12467a; font-weight: bold; width: 23%; font-size: 8.3pt; line-height: 1.25; }
table.facts:not(.small) td.label .en { display: block; font-size: 7.6pt; }
table.facts td.value { direction: ltr; text-align: center; unicode-bidi: plaintext; width: 27%; }
table.facts.small td { font-size: 7.8pt; padding: 0.8mm 2mm; }
table.facts.small td.label { font-weight: normal; color: #333; width: 34%; }
table.facts.small td.value { text-align: left; width: auto; }

/* Section bars: the English title on the left, the Arabic on the right. */
table.bar { width: 100%; border-collapse: collapse; margin-top: 3mm; }
table.bar td { background: #1e3a5f; color: #fff; font-weight: bold; padding: 1.6mm 3mm; font-size: 9.5pt; }
table.bar.light { page-break-after: avoid; }
table.bar.light td { background: #e3eaf3; color: #12467a; text-align: center; }

/* Declaration rows and consent blocks: English left, Arabic right, one bordered row each. */
table.decl, table.block { width: 100%; border-collapse: collapse; break-inside: avoid; }
table.block tr { break-inside: avoid; }
table.decl td, table.block td { width: 50%; vertical-align: top; padding: 1.8mm 2.5mm; border: 0.5pt solid #c9d6e6; border-top: none; }
table.decl .q { color: #12467a; font-weight: bold; }
.opt { display: inline-block; margin-inline-end: 3mm; white-space: nowrap; }
.cb { display: inline-block; width: 2.6mm; height: 2.6mm; border: 0.8pt solid #1b2430; vertical-align: -0.4mm; margin-inline-end: 1mm; background: #fff; }
.cb.on { background: #12467a; border-color: #12467a; }
.seq { margin-bottom: 2mm; }
/* A procedure's template fields, under it in the "1-" row: bold label, then every option with its box. */
.pf { margin: 0.4mm 0 0.8mm; padding-inline-start: 4mm; font-size: 8.5pt; line-height: 1.6; }
.pf-label { font-weight: bold; color: #10243e; margin-inline-end: 2mm; }
.pf .opt { margin-inline-end: 2.5mm; }
.pf-text { unicode-bidi: isolate; }
.pf-text.ltr { direction: ltr; }
.pf-blank { display: inline-block; min-width: 30mm; border-bottom: 0.5pt dotted #1b2430; }
/* A general consent's template fields, in its declaration area: the same marks, without the procedure indent. */
.gf .pf { padding-inline-start: 0; }

/* Signatures: the signatory on the right, the physician's confirmation on the left. */
table.sign { width: 100%; border-collapse: collapse; page-break-inside: avoid; }
table.sign > tbody > tr > td, table.sign > tr > td { width: 50%; vertical-align: top; border: 0.5pt solid #c9d6e6; border-top: none; padding: 2mm 3mm; }
.sign-title { font-weight: bold; color: #10243e; margin-bottom: 1mm; }
#signing .name { font-size: 11pt; font-weight: bold; margin-top: 1mm; }
#signing .signature { margin: 1mm 0 2mm; text-align: right; }
#signing .signature img { height: 20mm; max-width: 80mm; width: auto; }
table.inner { width: 100%; border-collapse: collapse; }
table.inner td { border: none; border-top: 0.4pt dotted #b7c3d3; padding: 0.8mm 0; font-size: 8pt; vertical-align: top; }
table.inner td.value { direction: ltr; text-align: left; unicode-bidi: plaintext; font-weight: bold; }

/* Tooth charts (FDI), from the patient's view: the patient's right (R) on the left of the page. */
.chart { border: 1pt solid #12467a; border-radius: 2.5mm; padding: 2mm 3mm 2.5mm; margin-top: 3mm; page-break-inside: avoid; }
.chart.primary { border-color: #1f86c8; }
.chart h3 { margin: 0; text-align: center; font-size: 10.5pt; color: #12467a; }
.chart .hint { text-align: center; font-size: 7.5pt; color: #555; margin-bottom: 1.5mm; }
table.teeth { width: 100%; border-collapse: collapse; direction: ltr; }
table.teeth td { text-align: center; padding: 0.8mm 0; }
table.teeth td.quad { font-size: 7.8pt; font-weight: bold; color: #12467a; padding: 0.5mm 0 1mm; }
table.teeth td.mid { width: 3mm; border-left: 0.8pt dashed #12467a; }
table.teeth tr.jaw td { border-bottom: 0.8pt solid #12467a; padding-bottom: 1.6mm; }
table.teeth tr.jaw td.side { border-bottom: none; }
table.teeth td.side { width: 7mm; }
.t { display: inline-block; min-width: 6.6mm; padding: 0.5mm 0; border: 0.6pt solid #12467a; border-radius: 1.2mm; font-size: 8pt; font-weight: bold; color: #12467a; background: #fff; }
.t.on { background: #12467a; color: #fff; }
td.tooth-cell { line-height: 1; padding: 0.6mm 0; }
svg.tooth { margin: 0.6mm 0; }
.primary .t { border-color: #1f86c8; color: #1f86c8; background: #eaf5fc; }
.primary .t.on { background: #1f86c8; color: #fff; }
.lr { display: inline-block; background: #12467a; color: #fff; font-size: 7.5pt; font-weight: bold; border-radius: 1mm; padding: 0.3mm 1.5mm; }
.primary .lr { background: #1f86c8; }
.chosen { margin-top: 1.5mm; border: 0.5pt solid #c9d6e6; border-radius: 1.5mm; padding: 1mm 2mm; font-size: 8.5pt; }

.watermark { position: fixed; top: 120mm; left: 0; right: 0; text-align: center; font-size: 30pt; color: rgba(200, 0, 0, 0.18); transform: rotate(-30deg); }
</style>
</head>
<body>
@if ($watermark)
<div class="watermark">مسودة غير معتمدة · DRAFT – NOT APPROVED</div>
@endif

@php
    $role = $signatory['role_en'];
    $box = fn (bool $on): string => $on ? '<span class="cb on"></span>' : '<span class="cb"></span>';
    $isPatient = $role === 'Patient';
    $isGuardian = $role === 'Guardian';
    $isOther = ! $isPatient && ! $isGuardian;
@endphp

<table class="head" dir="ltr">
<tr>
    <td class="en">
        <div><span class="label">Official Center / Clinic Details:</span> {{ $clinic_en ?? $clinic_ar }}</div>
        @if ($clinic_city !== null || $clinic_licence !== null)
        <div>@if ($clinic_city !== null)<span class="label">City / Branch:</span> {{ $clinic_city }}@endif @if ($clinic_licence !== null)&nbsp; <span class="label">License:</span> {{ $clinic_licence }}@endif</div>
        @endif
    </td>
    <td class="mid brand">
    @if ($logo !== null)
        <img src="{{ $logo['src'] }}" alt="" style="max-height: {{ $logo['height_mm'] }}mm;">
    @else
        <div class="name-ar">{{ $clinic_ar }}</div>
        @if ($clinic_en !== null)<div class="name-en">{{ $clinic_en }}</div>@endif
    @endif
    </td>
    <td class="ar">
        <div><span class="label">البيانات الرسمية للمركز / العيادة:</span> {{ $clinic_ar }}</div>
        @if ($clinic_city !== null || $clinic_licence !== null)
        <div>@if ($clinic_city !== null)<span class="label">المدينة / الفرع:</span> {{ $clinic_city }}@endif @if ($clinic_licence !== null)&nbsp; <span class="label">الترخيص:</span> <span class="ltr">{{ $clinic_licence }}</span>@endif</div>
        @endif
    </td>
</tr>
</table>

<div class="title"><span class="t-ar">{{ $title_ar }}</span><span class="t-en">{{ $title_en }}</span></div>
<div class="meta"><span class="ltr">{{ $number }}</span>
@if ($parent !== null)
 · يتعلّق بالإقرار <span class="ltr">{{ $parent['number'] }}</span>@if ($parent['signed_at'] !== null) الموقّع في <span class="ltr">{{ $parent['signed_at'] }}</span>@endif · <span class="en">Relates to consent {{ $parent['number'] }}@if ($parent['signed_at'] !== null) signed at {{ $parent['signed_at'] }}@endif</span>
@endif
</div>

@php
    $facts = $patient_rows;
    if ($teeth !== null) {
        $facts[] = ['رقم السن', 'Tooth No.', $teeth['list']];
    }
@endphp
<table class="facts" id="patient">
@foreach (array_chunk($facts, 2) as $pair)
    <tr>
    @foreach ($pair as $fact)
        <td class="label">{{ $fact[0] }} <span class="en">{{ $fact[1] }}</span></td>
        @if (isset($fact[3]))
        {{-- Both options as on the paper form, the chosen one ticked. --}}
        <td class="value choice">@foreach ($fact[3] as [$optAr, $optEn, $on])<span class="opt">{!! $box($on) !!}{{ $optAr }} / {{ $optEn }}</span> @endforeach</td>
        @else
        <td class="value">{{ $fact[2] }}</td>
        @endif
    @endforeach
    @if (count($pair) === 1)<td class="label"></td><td class="value"></td>@endif
    </tr>
@endforeach
</table>

<table class="facts" id="doctor">
@foreach (array_chunk($doctor_rows, 2) as $pair)
    <tr>
    @foreach ($pair as [$labelAr, $labelEn, $value])
        <td class="label">{{ $labelAr }} <span class="en">{{ $labelEn }}</span></td><td class="value">{{ $value }}</td>
    @endforeach
    @if (count($pair) === 1)<td class="label"></td><td class="value"></td>@endif
    </tr>
@endforeach
</table>

@if ($identity !== [])
<table class="facts small" id="identity">
@foreach ($identity as [$labelAr, $labelEn, $value])
    <tr><td class="label">{{ $labelAr }} / <span class="en">{{ $labelEn }}</span></td><td class="value">{{ $value }}</td></tr>
@endforeach
</table>
@endif

<table class="bar" dir="ltr"><tr><td class="en">Declaration &amp; Consent in English</td><td class="ar">البيان والإقرار باللغة العربية</td></tr></table>

<table class="decl" dir="ltr" id="undersigned">
<tr>
    <td class="en" lang="en">
        <div class="q">I, The Undersigned:</div>
        <span class="opt">{!! $box($isPatient) !!}Patient</span>
        <span class="opt">{!! $box($isGuardian) !!}Legal Guardian</span>
        <span class="opt">{!! $box($isOther) !!}{{ $isOther ? $role : 'Legal representative' }}@if ($signatory['relation'] !== null) ({{ $signatory['relation'] }})@endif</span>
    </td>
    <td class="ar" lang="ar">
        <div class="q">أنا الموقع أدناه:</div>
        <span class="opt">{!! $box($isPatient) !!}المريض</span>
        <span class="opt">{!! $box($isGuardian) !!}ولي الأمر</span>
        <span class="opt">{!! $box($isOther) !!}{{ $isOther ? $signatory['role_ar'] : 'الممثل النظامي' }}@if ($signatory['relation'] !== null) ({{ $signatory['relation'] }})@endif</span>
    </td>
</tr>
@if ($procedures !== [])
<tr>
    <td class="en" lang="en">
        <div class="q">1- My Physician Has Scheduled Me For This Procedure:</div>
        @foreach ($procedures as $procedure)
        <div>{!! $box(true) !!}<strong>{{ $procedure['name_en'] }}</strong>@foreach ($procedure['details'] as [$ar, $en, $value]) — {{ $en }} {{ $value }}@endforeach</div>
        @foreach ($procedure['fields'] as $field)
        <div class="pf">
            <span class="pf-label">{{ $field['label_en'] }}:</span>
            @if ($field['type'] === 'text')
            @if ($field['text'] !== null)<span class="ltr">{{ $field['text'] }}</span>@else<span class="pf-blank"></span>@endif
            @else
            @foreach ($field['options'] as [$ar, $en, $on])
            <span class="opt">{!! $box($on) !!}{{ $en }}</span>
            @endforeach
            @if ($field['other'] !== null)<span class="opt">{!! $box(true) !!}Other ({{ $field['other'] }})</span>@endif
            @endif
        </div>
        @endforeach
        @endforeach
    </td>
    <td class="ar" lang="ar">
        <div class="q">1- أعلم أن الطبيب أمر بالإجراء التالي:</div>
        @foreach ($procedures as $procedure)
        <div>{!! $box(true) !!}<strong>{{ $procedure['name_ar'] }}</strong>@foreach ($procedure['details'] as [$ar, $en, $value]) — {{ $ar }} <span class="ltr">{{ $value }}</span>@endforeach</div>
        @foreach ($procedure['fields'] as $field)
        <div class="pf">
            <span class="pf-label">{{ $field['label_ar'] }}:</span>
            @if ($field['type'] === 'text')
            @if ($field['text'] !== null)<span class="pf-text{{ preg_match('/\p{Arabic}/u', $field['text']) ? '' : ' ltr' }}">{{ $field['text'] }}</span>@else<span class="pf-blank"></span>@endif
            @else
            @foreach ($field['options'] as [$ar, $en, $on])
            <span class="opt">{!! $box($on) !!}{{ $ar }}</span>
            @endforeach
            @if ($field['other'] !== null)<span class="opt">{!! $box(true) !!}أخرى (<span class="pf-text{{ preg_match('/\p{Arabic}/u', $field['other']) ? '' : ' ltr' }}">{{ $field['other'] }}</span>)</span>@endif
            @endif
        </div>
        @endforeach
        @endforeach
    </td>
</tr>
@endif
@if ($fields !== [])
<tr class="gf">
    <td class="en" lang="en">
        @foreach ($fields as $field)
        <div class="pf">
            <span class="pf-label">{{ $field['label_en'] }}:</span>
            @if ($field['type'] === 'text')
            @if ($field['text'] !== null)<span class="ltr">{{ $field['text'] }}</span>@else<span class="pf-blank"></span>@endif
            @else
            @foreach ($field['options'] as [$ar, $en, $on])
            <span class="opt">{!! $box($on) !!}{{ $en }}</span>
            @endforeach
            @if ($field['other'] !== null)<span class="opt">{!! $box(true) !!}Other ({{ $field['other'] }})</span>@endif
            @endif
        </div>
        @endforeach
    </td>
    <td class="ar" lang="ar">
        @foreach ($fields as $field)
        <div class="pf">
            <span class="pf-label">{{ $field['label_ar'] }}:</span>
            @if ($field['type'] === 'text')
            @if ($field['text'] !== null)<span class="pf-text{{ preg_match('/\p{Arabic}/u', $field['text']) ? '' : ' ltr' }}">{{ $field['text'] }}</span>@else<span class="pf-blank"></span>@endif
            @else
            @foreach ($field['options'] as [$ar, $en, $on])
            <span class="opt">{!! $box($on) !!}{{ $ar }}</span>
            @endforeach
            @if ($field['other'] !== null)<span class="opt">{!! $box(true) !!}أخرى (<span class="pf-text{{ preg_match('/\p{Arabic}/u', $field['other']) ? '' : ' ltr' }}">{{ $field['other'] }}</span>)</span>@endif
            @endif
        </div>
        @endforeach
    </td>
</tr>
@endif
</table>

@if ($layout === 'sequential')
    <table class="decl" dir="ltr"><tr><td class="ar" lang="ar" colspan="2" style="width: 100%;">
    @foreach ($blocks as $block)
        @if ($block['ar'] !== '')<div class="seq" data-key="{{ $block['key'] }}">{!! $block['ar'] !!}</div>@endif
    @endforeach
    </td></tr><tr><td class="en" lang="en" colspan="2" style="width: 100%;">
    @foreach ($blocks as $block)
        @if ($block['en'] !== '')<div class="seq" data-key="{{ $block['key'] }}">{!! $block['en'] !!}</div>@endif
    @endforeach
    </td></tr></table>
@else
    @foreach ($blocks as $block)
    <table class="block" dir="ltr" data-key="{{ $block['key'] }}"><tr>
        <td class="en" lang="en">{!! $block['en'] !!}</td>
        <td class="ar" lang="ar">{!! $block['ar'] !!}</td>
    </tr></table>
    @endforeach
@endif

@if ($witnesses !== [])
<table class="bar light" dir="ltr"><tr><td>Signatures, Confirmation &amp; Witnesses &nbsp;|&nbsp; التواقيع والاعتماد والشهود</td></tr></table>
@else
<table class="bar light" dir="ltr"><tr><td>Signatures &amp; Confirmation &nbsp;|&nbsp; التواقيع والاعتماد</td></tr></table>
@endif
<table class="sign">
<tr>
    <td id="signing">
        <div class="role sign-title">{{ $signatory['role_ar'] }} / <span class="en">{{ $signatory['role_en'] }}</span></div>
        <div class="name">{{ $signatory['name'] }}</div>
        <div class="signature"><img src="{{ $signatory['signature'] }}" alt=""></div>
        <table class="inner">
            @if ($signatory['relation'] !== null)<tr><td class="label">صلة الموقّع بالمريض / <span class="en">Relation</span></td><td class="value">{{ $signatory['relation'] }}</td></tr>@endif
            @if ($signatory['id_last4'] !== null)<tr><td class="label">آخر 4 أرقام من الهوية / <span class="en">ID last 4</span></td><td class="value">{{ $signatory['id_last4'] }}</td></tr>@endif
            <tr><td class="label">وقت التأكيد / <span class="en">Confirmed at</span></td><td class="value">{{ $signatory['confirmed_at'] }}</td></tr>
            <tr><td class="label">رقم النسخة / <span class="en">Revision no.</span></td><td class="value">{{ $signatory['revision_no'] }}</td></tr>
        </table>
    </td>
    <td id="doctor-ack">
        <div class="sign-title ar">أؤكد بأنني قمت بإبلاغ المريض أو الوصي عليه بجميع ما سبق.</div>
        <div class="sign-title en">I confirm that I have informed the above signed person.</div>
        <table class="inner" id="doctor-ack-facts">
            <tr><td class="label">الطبيب / <span class="en">Physician Name</span></td><td class="value">{{ $doctor_ack['name'] }}</td></tr>
            @if ($doctor_ack['licence_no'] !== null)<tr><td class="label">رقم الترخيص المهني / <span class="en">Licence no.</span></td><td class="value">{{ $doctor_ack['licence_no'] }}</td></tr>@endif
            <tr><td class="label">وقت الاعتماد / <span class="en">Finalised at</span></td><td class="value">{{ $doctor_ack['finalized_at'] }}</td></tr>
            <tr><td class="label">رمز التحقق / <span class="en">Verification code</span></td><td class="value">{{ $verification_code }}</td></tr>
        </table>
    </td>
</tr>
</table>

@if ($witnesses !== [])
{{-- The optional witnesses (§11.1), as in the «الشهود / Witnesses» table of the clinic's paper forms. --}}
<style>
table.witnesses { width: 100%; border-collapse: collapse; margin-top: 2.5mm; page-break-inside: avoid; }
table.witnesses td { border: 0.5pt solid #c9d6e6; padding: 1.2mm 2mm; vertical-align: middle; }
table.witnesses tr.head td { background: #eef3fa; color: #12467a; font-weight: bold; font-size: 8.3pt; line-height: 1.25; text-align: center; }
table.witnesses td.n { width: 7%; text-align: center; font-weight: bold; color: #12467a; }
table.witnesses td.name { width: 33%; font-weight: bold; unicode-bidi: plaintext; }
table.witnesses td.sig { width: 33%; text-align: center; }
table.witnesses td.sig img { height: 12mm; max-width: 55mm; width: auto; }
table.witnesses td.at { width: 27%; text-align: center; font-size: 8pt; }
</style>
<table class="witnesses" dir="ltr" id="witnesses">
    <tr class="head">
        <td class="n">#</td>
        <td>Witness Name / الاسم</td>
        <td>Signature / التوقيع</td>
        <td>Date/Time / التاريخ والوقت</td>
    </tr>
    @foreach ($witnesses as $i => $witness)
    <tr>
        <td class="n">{{ $i + 1 }}</td>
        <td class="name">{{ $witness['name'] }}</td>
        <td class="sig">@if ($witness['signature'] !== null)<img src="{{ $witness['signature'] }}" alt="">@endif</td>
        <td class="at">{{ $witness['signed_at'] }}</td>
    </tr>
    @endforeach
</table>
@endif

@if ($teeth !== null)
@php
    $charts = [];
    if ($teeth['permanent'] !== []) {
        $charts[] = ['class' => '', 'id' => 'chart-permanent', 'ar' => 'الرسم البياني للأسنان الدائمة', 'en' => 'Permanent Teeth Chart',
            'rows' => [[[18, 17, 16, 15, 14, 13, 12, 11], [21, 22, 23, 24, 25, 26, 27, 28]], [[48, 47, 46, 45, 44, 43, 42, 41], [31, 32, 33, 34, 35, 36, 37, 38]]],
            'marked' => $teeth['permanent'], 'ink' => '#12467a'];
    }
    if ($teeth['primary'] !== []) {
        $charts[] = ['class' => 'primary', 'id' => 'chart-primary', 'ar' => 'الرسم البياني للأسنان اللبنية', 'en' => 'Primary Teeth Chart',
            'rows' => [[[55, 54, 53, 52, 51], [61, 62, 63, 64, 65]], [[85, 84, 83, 82, 81], [71, 72, 73, 74, 75]]],
            'marked' => $teeth['primary'], 'ink' => '#1f86c8'];
    }
@endphp
@foreach ($charts as $chart)
<div class="chart {{ $chart['class'] }}" id="{{ $chart['id'] }}">
    <h3>{{ $chart['ar'] }} &nbsp;|&nbsp; <span class="ltr">{{ $chart['en'] }}</span></h3>
    <div class="hint">الأسنان المحددة للعلاج مظللة · <span class="ltr">Teeth marked for treatment are shaded</span></div>
    <table class="teeth">
        <tr>
            <td class="side"></td>
            <td class="quad" colspan="{{ count($chart['rows'][0][0]) }}">Upper Right | العلوي الأيمن</td>
            <td class="mid"></td>
            <td class="quad" colspan="{{ count($chart['rows'][0][1]) }}">Upper Left | العلوي الأيسر</td>
            <td class="side"></td>
        </tr>
        @foreach ($chart['rows'] as $i => [$right, $left])
        <tr class="{{ $i === 0 ? 'jaw' : '' }}">
            <td class="side">@if ($i === 0)<span class="lr">R</span>@endif</td>
            @foreach ([...$right, 0, ...$left] as $n)
                @if ($n === 0)<td class="mid"></td>@continue @endif
                @php
                    $on = in_array($n, $chart['marked'], true);
                    $chip = '<span class="t'.($on ? ' on' : '').'">'.$n.'</span>';
                    // Colours as SVG attributes: the PDF renderer doesn't apply the page's CSS inside inline SVG.
                    [$fill, $stroke, $neck] = $on ? [$chart['ink'], $chart['ink'], '#9fbfe0'] : ['#ffffff', '#4a5a6e', '#c9d6e6'];
                    $glyph = '<svg class="tooth'.($on ? ' on' : '').'" viewBox="0 0 24 36" width="6.4mm" height="9.6mm">'
                        .'<path d="'.\App\Modules\Consent\Finalization\ToothGlyph::outline($n).'" fill="'.$fill.'" stroke="'.$stroke.'" stroke-width="1.3" stroke-linejoin="round"/>'
                        .'<path d="'.\App\Modules\Consent\Finalization\ToothGlyph::neck($n).'" fill="none" stroke="'.$neck.'" stroke-width="1"/></svg>';
                    $back = in_array(\App\Modules\Consent\Finalization\ToothGlyph::kind($n), ['premolar', 'molar'], true);
                    $mark = '<svg class="occl" viewBox="0 0 12 12" width="3.2mm" height="3.2mm"><circle cx="6" cy="6" r="5" fill="#ffffff" stroke="#4a5a6e" stroke-width="0.9"/>'
                        .'<path d="'.($back ? 'M3.2,3.2 L8.8,8.8 M8.8,3.2 L3.2,8.8' : 'M1.5,6 L10.5,6').'" fill="none" stroke="#4a5a6e" stroke-width="0.9"/></svg>';
                @endphp
                <td class="tooth-cell">{!! $i === 0 ? $chip.'<br>'.$glyph.'<br>'.$mark : $mark.'<br>'.$glyph.'<br>'.$chip !!}</td>
            @endforeach
            <td class="side">@if ($i === 0)<span class="lr">L</span>@endif</td>
        </tr>
        @endforeach
        <tr>
            <td class="side"></td>
            <td class="quad" colspan="{{ count($chart['rows'][1][0]) }}">Lower Right | السفلي الأيمن</td>
            <td class="mid"></td>
            <td class="quad" colspan="{{ count($chart['rows'][1][1]) }}">Lower Left | السفلي الأيسر</td>
            <td class="side"></td>
        </tr>
    </table>
    <div class="chosen">رقم السن المختار من الرسم / <span class="ltr">Selected Tooth No.:</span> <strong class="ltr">{{ implode(', ', $chart['marked']) }}</strong></div>
</div>
@endforeach
@endif
</body>
</html>
