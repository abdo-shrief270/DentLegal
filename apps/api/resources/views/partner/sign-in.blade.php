{{-- DentLegal's page for a doctor who comes from Dental Consent. Its words: SignInPageController::TEXT. --}}
<!doctype html>
<html lang="{{ $lang }}" dir="{{ $lang === 'ar' ? 'rtl' : 'ltr' }}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{{ $t['title'] }} — DentLegal</title>
<link rel="icon" href="/sign-in/dentlegal.svg">
@include('partner.style')
</head>
<body>
<main>
<div class="brand"><img src="/sign-in/dentlegal.svg" width="46" height="46" alt=""><div><b dir="ltr">DentLegal</b><span>{{ $t['tagline'] }}</span></div></div>
<div class="card">
<h1>{{ $t['title'] }}</h1>
<p class="to"><img src="/sign-in/dental-consent.png" width="36" height="36" alt=""><span>{{ $t['to'] }} <b dir="ltr">Dental Consent</b></span></p>
@if ($error !== null)
<p class="error" role="alert" id="error">{{ str_replace(':minutes', (string) $minutes, $t[$error]) }}</p>
@endif
<form method="post" action="/oauth/authorize" id="form">
@csrf
@foreach ($params as $name => $value)
<input type="hidden" name="{{ $name }}" value="{{ $value }}">
@endforeach
<input type="hidden" name="lang" value="{{ $lang }}">
<label for="login">{{ $t['login'] }}</label>
<div class="field"><input id="login" name="login" value="{{ $login }}" placeholder="05X XXX XXXX" maxlength="200" autocomplete="username" autocapitalize="none" autocorrect="off" spellcheck="false" required @if ($error !== null) aria-describedby="error" @else autofocus @endif></div>
<label for="password">{{ $t['password'] }}</label>
<div class="field"><input id="password" name="password" type="password" maxlength="200" autocomplete="current-password" required @if ($error !== null) aria-describedby="error" autofocus @endif><button class="eye" type="button" id="eye" aria-label="{{ $t['show'] }}" aria-pressed="false" hidden><svg width="22" height="16" viewBox="0 0 22 16" fill="none" stroke="currentColor" stroke-width="1.7" aria-hidden="true"><path d="M1 8C5-.5 17-.5 21 8 17 16.5 5 16.5 1 8Z"/><circle cx="11" cy="8" r="3" fill="currentColor"/></svg></button></div>
<button class="go" id="go">{{ $t['submit'] }}</button>
</form>
<p class="small">{{ $t['shares'] }}</p>
<p class="links"><a href="{{ $cancel }}">{{ $t['cancel'] }}</a></p>
</div>
<p class="lang"><a href="/oauth/authorize?{{ http_build_query([...$params, 'lang' => $lang === 'ar' ? 'en' : 'ar']) }}" lang="{{ $lang === 'ar' ? 'en' : 'ar' }}">{{ $t['other'] }}</a></p>
</main>
<script nonce="{{ $nonce }}">
(function(){var p=document.getElementById('password'),e=document.getElementById('eye'),g=document.getElementById('go');e.hidden=false;
e.addEventListener('click',function(){var s=p.type==='password';p.type=s?'text':'password';e.setAttribute('aria-pressed',String(s));p.focus()});
document.getElementById('form').addEventListener('submit',function(){p.type='password';g.disabled=true});
window.addEventListener('pageshow',function(){g.disabled=false})})();
</script>
</body>
</html>
