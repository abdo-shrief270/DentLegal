<!doctype html>
<html lang="{{ $lang }}" dir="{{ $lang === 'ar' ? 'rtl' : 'ltr' }}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>DentLegal</title>
<link rel="icon" href="/sign-in/dentlegal.svg">
@include('partner.style')
</head>
<body>
<main>
<div class="brand"><img src="/sign-in/dentlegal.svg" width="46" height="46" alt=""><div><b dir="ltr">DentLegal</b><span>{{ $t['tagline'] }}</span></div></div>
<div class="card"><h1>{{ $t['broken'] }}</h1><p class="small">{{ $t['broken_help'] }}</p></div>
</main>
</body>
</html>
