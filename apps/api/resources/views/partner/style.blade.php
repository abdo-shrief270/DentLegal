<style nonce="{{ $nonce }}">
@font-face{font-family:Tajawal;src:url(/sign-in/tajawal-400.ttf);font-weight:400;font-display:swap}
@font-face{font-family:Tajawal;src:url(/sign-in/tajawal-700.ttf);font-weight:700;font-display:swap}
*{box-sizing:border-box;margin:0}
html{background:#0a2e3b}
body{font-family:Tajawal,"Segoe UI",Tahoma,system-ui,sans-serif;color:#10242c;min-height:100vh;padding:32px 16px;background:linear-gradient(160deg,#061f28,#0a2e3b 55%,#0d6b5d)}
main{width:100%;max-width:430px;margin:0 auto}
.brand{display:flex;gap:12px;align-items:center;justify-content:center;color:#fff;margin-bottom:22px}
.brand b{display:block;font-size:24px;line-height:1.2}.brand span{font-size:14px;color:#a9c3ca}
.card{background:#fff;border-radius:22px;padding:24px 22px;box-shadow:0 18px 50px rgba(10,46,59,.16)}
h1{font-size:21px}
.to{display:flex;align-items:center;gap:10px;background:#ebf7f4;border-radius:12px;padding:10px 12px;margin:14px 0 18px;font-size:15px}
.to b{white-space:nowrap}
.error{background:#fdecec;color:#a92f2f;border-radius:12px;padding:11px 13px;font-weight:700;font-size:14.5px;line-height:1.5;margin-bottom:14px}
label{display:block;font-size:14.5px;font-weight:700;margin-bottom:6px}
.field{position:relative;margin-bottom:14px}
input{width:100%;height:50px;border:1.5px solid #b9c7cc;border-radius:12px;padding:0 14px;font:400 17px Tajawal,system-ui,sans-serif;color:inherit;background:#fff;direction:ltr;text-align:left}
#password{padding-right:54px}
input:focus-visible,button:focus-visible,a:focus-visible{outline:3px solid #16a08a;outline-offset:2px}
.eye{position:absolute;right:3px;top:3px;width:44px;height:44px;border:0;background:none;border-radius:10px;cursor:pointer;color:#5d7079}.eye[aria-pressed=true]{color:#12806f}
.go{width:100%;height:54px;border:0;border-radius:14px;background:#12806f;color:#fff;font:700 17px Tajawal,system-ui,sans-serif;cursor:pointer}.go:hover{background:#0d6b5d}.go[disabled]{opacity:.65}
.small{font-size:14px;color:#5d7079;line-height:1.55;text-align:center;margin-top:14px}
.links{display:flex;flex-direction:column;align-items:center;gap:2px;margin-top:8px}.links a{color:#0d6b5d;font-weight:700;font-size:15px;text-decoration:none;padding:10px}.links a:hover{text-decoration:underline}
.lang{text-align:center;margin-top:12px}.lang a{color:#d3efe9;padding:10px;display:inline-block}
</style>
