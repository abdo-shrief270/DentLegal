<script setup lang="ts">
usePageMeta(
  'الحماية القانونية لأطباء الأسنان',
  'DentLegal يساعد طبيب الأسنان في السعودية على فهم موقفه النظامي في الشكاوى والإحالات: تحليل ذكي مبني على الأنظمة الصحية مع ذكر المصدر، ومسودة رد يعتمدها محامٍ مرخّص.',
  '/',
)
const { email, whatsappUrl } = useSite()

const sources = [
  'نظام مزاولة المهن الصحية',
  'اللائحة التنفيذية لنظام مزاولة المهن الصحية',
  'اللائحة التنظيمية لخدمات طب الأسنان',
  'الوصف الوظيفي لطبيب الأسنان العام',
  'الموافقة المستنيرة',
  'السرية والإفصاح',
  'التأمين ضد الأخطاء المهنية',
] as const

const journey = [
  { icon: 'phone', title: 'فعّل حسابك', text: 'برمز تفعيل يصلك من إدارة المنصة، ثم كلمة مرورك.' },
  { icon: 'upload', title: 'سجّل قضيتك', text: 'بيانات الشكوى أو الإحالة ومستنداتها في خطوات قصيرة.' },
  { icon: 'sparkles', title: 'تحليل بالمصادر', text: 'تقييم لموقفك ونقاط القوة والضعف ومسودة رد رسمي.' },
  { icon: 'check', title: 'اعتماد محامٍ', text: 'يراجع المحامي المسودة ويعتمدها، ويصلك إشعار بالرد.' },
] as const

const screens = [
  { screen: 'home', title: 'الرئيسية', text: 'قضاياك النشطة والخدمات السريعة في مكان واحد.' },
  { screen: 'new-case', title: 'قضية جديدة', text: 'معالج من أربع خطوات لتسجيل الشكوى أو الإحالة.' },
  { screen: 'documents', title: 'المستندات', text: 'كل ملف مشفّر بمفتاح مستقل.' },
  { screen: 'analysis', title: 'التحليل الذكي', text: 'تقييم الموقف ونقاط القوة والضعف مع مادة كل استنتاج.' },
  { screen: 'draft', title: 'مسودة الرد', text: 'الوقائع والدفوع والطلبات بصياغة رسمية.' },
  { screen: 'approved', title: 'الرد المعتمد', text: 'بختم المحامي المرخّص، جاهز للمشاركة.' },
  { screen: 'consult', title: 'المستشار القانوني', text: 'إجابات تستشهد بالمادة النظامية.' },
  { screen: 'cases', title: 'قضاياي', text: 'حالة كل قضية من التحليل حتى الاعتماد.' },
] as const

const features = [
  { icon: 'chat', title: 'المستشار القانوني الذكي', text: 'اسأل عن السرية والإفصاح والموافقة المستنيرة والتأمين والتظلم، واحصل على إجابة تستشهد بالمادة، أو اعتذار صريح عندما لا تكفي المصادر.' },
  { icon: 'file', title: 'تحليل القضية ومسودة الرد', text: 'قراءة المستندات حتى المصوّرة منها، وتحليل منظّم، ومسودة رد بالوقائع والدفوع والطلبات.' },
  { icon: 'scale', title: 'مراجعة المحامي', text: 'محامٍ مرخّص يراجع المسودة ويعدّلها عند الحاجة قبل اعتمادها.' },
  { icon: 'lock', title: 'الخصوصية والتشفير', text: 'ترميز هوية المريض، وتشفير كل ملف بمفتاح مستقل، وسجل تدقيق لكل اطلاع.' },
] as const

const faq = [
  { q: 'هل يغني DentLegal عن المحامي؟', a: 'لا. التحليل الذكي يساعدك على فهم موقفك وإعداد ردّك، ولا يُعتمد أي رد رسمي قبل مراجعة محامٍ مرخّص واعتماده.' },
  { q: 'ما الأنظمة التي يستند إليها التحليل؟', a: 'نظام مزاولة المهن الصحية ولائحته التنفيذية، واللائحة التنظيمية لخدمات طب الأسنان، والوصف الوظيفي لطبيب الأسنان العام. ويُذكر المصدر مع كل استنتاج.' },
  { q: 'كيف تُحمى بيانات المرضى؟', a: 'تُرمَّز بيانات المريض المعرِّفة (الاسم والهوية والجوال وغيرها) قبل أي تحليل، فلا تصل إلى أنظمة الذكاء الاصطناعي. والمستندات الأصلية مشفّرة ولا يطّلع عليها إلا أنت والمحامي الذي يراجع قضيتك.' },
  { q: 'من يمكنه استخدام التطبيق؟', a: 'أطباء الأسنان المدعوّون حاليًا. حمّل التطبيق، ثم اطلب رمز التفعيل من إدارة المنصة واختر «لديّ رمز تفعيل» لتعيين كلمة المرور. بعدها تدخل برقم جوالك أو بريدك وكلمة المرور.' },
  { q: 'نسيت كلمة المرور، ماذا أفعل؟', a: 'اطلب رمز دخول جديدًا من إدارة المنصة عبر صفحة الدعم، ثم اختر «لديّ رمز تفعيل» في التطبيق وعيّن كلمة مرور جديدة.' },
  { q: 'كيف أحذف حسابي؟', a: 'من «حسابي» داخل التطبيق ← «حذف الحساب»، أو عبر صفحة الدعم. تُحذف قضاياك ومستنداتك خلال 30 يومًا.' },
] as const

// Screens gallery: arrows scroll the row by one card.
const rail = ref<HTMLElement | null>(null)
const slide = (dir: 1 | -1) => {
  const el = rail.value
  if (!el) return
  const card = el.querySelector<HTMLElement>('[data-card]')
  // RTL: positive "next" moves towards the left.
  el.scrollBy({ left: -dir * ((card?.offsetWidth ?? 280) + 24), behavior: 'smooth' })
}

// Hover tilt for the feature cards and the download phone (skipped for reduced motion and touch).
const tilt = (e: PointerEvent) => {
  if (e.pointerType !== 'mouse' || window.matchMedia('(prefers-reduced-motion: reduce)').matches) return
  const el = e.currentTarget as HTMLElement
  const r = el.getBoundingClientRect()
  el.style.setProperty('--ry', `${((e.clientX - r.left) / r.width - 0.5) * 10}deg`)
  el.style.setProperty('--rx', `${-((e.clientY - r.top) / r.height - 0.5) * 8}deg`)
}
const untilt = (e: PointerEvent) => {
  const el = e.currentTarget as HTMLElement
  el.style.setProperty('--ry', '0deg')
  el.style.setProperty('--rx', '0deg')
}
</script>

<template>
  <div>
    <!-- Hero with the 3D scene -->
    <section class="hero">
      <div class="hero-grid" aria-hidden="true" />
      <span class="orb h-72 w-72 bg-teal-500 top-24 -start-16" aria-hidden="true" />
      <span class="orb h-80 w-80 bg-gold-500 bottom-0 end-1/3" style="animation-delay: -6s" aria-hidden="true" />
      <div class="container-page relative grid gap-4 pb-10 pt-8 sm:gap-6 sm:pb-24 sm:pt-10 lg:grid-cols-[1.05fr_1fr] lg:items-center lg:pt-16">
        <div class="relative z-10">
          <span v-reveal class="eyebrow eyebrow-dark">لأطباء الأسنان في المملكة العربية السعودية</span>
          <h1 v-reveal="100" class="mt-5 text-[2.15rem] leading-[1.3] sm:text-6xl sm:leading-[1.25] !text-white">
            حين تصلك شكوى،<br><span class="text-gradient">موقفك النظامي واضح</span>
          </h1>
          <p v-reveal="200" class="mt-4 max-w-xl text-base text-teal-100 sm:mt-6 sm:text-xl">
            DentLegal يحلّل قضيتك بالأنظمة الصحية السعودية مع ذكر المادة، ويُعدّ مسودة ردّك، ثم يعتمدها محامٍ مرخّص.
          </p>
          <div v-reveal="300" class="mt-6 sm:mt-8"><StoreBadges /></div>
          <div v-reveal="400" class="mt-3 flex flex-wrap gap-3 sm:mt-5">
            <NuxtLink to="/how-it-works" class="btn btn-ghost w-full justify-center sm:w-auto">شاهد القصة كاملة ←</NuxtLink>
          </div>
        </div>

        <div class="relative -mx-2 h-[300px] sm:mx-0 sm:h-[480px] lg:h-[560px]">
          <HeroScene />
          <div class="float-card top-[4%] start-[2%] sm:top-[8%]" style="animation-delay: -1s">
            <span class="grid h-9 w-9 place-items-center rounded-xl bg-teal-500/30 text-teal-100"><AppIcon name="sparkles" :size="18" /></span>
            <span>قوة الموقف <b class="text-teal-300" dir="ltr">72%</b></span>
          </div>
          <div class="float-card bottom-[6%] end-[2%] sm:bottom-[14%] sm:start-[0%] sm:end-auto" style="animation-delay: -3s">
            <span class="grid h-9 w-9 place-items-center rounded-xl bg-gold-500/30 text-gold-100"><AppIcon name="scale" :size="18" /></span>
            <span>معتمد من محامٍ مرخّص</span>
          </div>
          <div class="float-card top-[38%] end-[0%] hidden sm:flex" style="animation-delay: -4.5s">
            <span class="grid h-9 w-9 place-items-center rounded-xl bg-white/15"><AppIcon name="lock" :size="18" /></span>
            <span dir="ltr" class="font-mono text-sm">[مريض-1]</span>
          </div>
        </div>
      </div>

      <!-- Sources marquee -->
      <div class="relative border-t border-white/10 bg-white/[.03] py-3 text-sm sm:py-4 sm:text-base overflow-hidden" aria-label="المصادر النظامية">
        <div class="marquee-track flex w-max gap-10 whitespace-nowrap text-teal-100/80" style="animation: marquee 40s linear infinite">
          <span v-for="(s, i) in [...sources, ...sources]" :key="i" class="flex items-center gap-3" :aria-hidden="i >= sources.length">
            <span class="h-1.5 w-1.5 rounded-full bg-gold-300" aria-hidden="true" />{{ s }}
          </span>
        </div>
      </div>
    </section>

    <!-- Journey teaser -->
    <section id="how" class="container-page py-14 sm:py-20" aria-labelledby="how-title">
      <div class="text-center">
        <span v-reveal class="eyebrow">كيف يعمل</span>
        <h2 id="how-title" v-reveal="100" class="mt-4 text-3xl sm:text-4xl">من الشكوى إلى رد معتمد في أربع محطات</h2>
      </div>
      <ol class="relative mt-10 grid gap-7 sm:mt-14 sm:gap-8 md:grid-cols-4">
        <span class="journey-line hidden md:block" aria-hidden="true" />
        <li v-for="(s, i) in journey" :key="s.title" v-reveal="i * 150" class="journey-step relative grid grid-cols-[64px_1fr] items-start gap-4 md:block md:text-center">
          <span class="journey-node grid h-16 w-16 md:mx-auto place-items-center rounded-2xl bg-white text-teal-700 shadow-lg ring-1 ring-line">
            <AppIcon :name="s.icon" :size="26" />
            <span class="absolute -top-2 -end-2 grid h-7 w-7 place-items-center rounded-full bg-teal-600 text-xs font-bold text-white">{{ i + 1 }}</span>
          </span>
          <div>
            <h3 class="mt-1 text-xl md:mt-5">{{ s.title }}</h3>
            <p class="mt-1 text-muted md:mt-2">{{ s.text }}</p>
          </div>
        </li>
      </ol>
      <div v-reveal class="mt-10 text-center sm:mt-12">
        <NuxtLink to="/how-it-works" class="btn btn-primary w-full justify-center sm:w-auto">شاهد رحلة الطبيب خطوة بخطوة</NuxtLink>
      </div>
    </section>

    <!-- Screens gallery -->
    <section id="screens" class="relative overflow-hidden bg-navy-900 py-14 text-white sm:py-20" aria-labelledby="screens-title">
      <span class="orb h-96 w-96 bg-teal-600 -top-24 end-0" aria-hidden="true" />
      <div class="container-page relative">
        <div class="flex flex-wrap items-end justify-between gap-6">
          <div>
            <span v-reveal class="eyebrow eyebrow-dark">من داخل التطبيق</span>
            <h2 id="screens-title" v-reveal="100" class="mt-4 text-3xl sm:text-4xl !text-white">شاشات صُمّمت للطبيب المشغول</h2>
            <p v-reveal="200" class="mt-3 max-w-xl text-teal-100">عربية بالكامل، واضحة، وكل خطوة فيها تخبرك بما سيحدث بعدها. البيانات الظاهرة في الصور أمثلة توضيحية مختلقة.</p>
          </div>
          <p class="text-sm text-teal-100/80 sm:hidden" aria-hidden="true">← اسحب لرؤية المزيد</p>
          <div class="hidden gap-2 sm:flex">
            <button type="button" class="rail-btn" aria-label="الشاشة السابقة" @click="slide(-1)">→</button>
            <button type="button" class="rail-btn" aria-label="الشاشة التالية" @click="slide(1)">←</button>
          </div>
        </div>
      </div>
      <div ref="rail" class="rail mt-8 sm:mt-12" tabindex="0" aria-label="شاشات التطبيق">
        <article v-for="(s, i) in screens" :key="s.screen" v-reveal="Math.min(i, 4) * 120" data-card class="rail-card">
          <PhoneFrame :screen="s.screen" :alt="`شاشة ${s.title} في تطبيق DentLegal`" />
          <h3 class="mt-5 text-lg !text-white sm:mt-6">{{ s.title }}</h3>
          <p class="mt-1 text-sm text-teal-100">{{ s.text }}</p>
        </article>
      </div>
    </section>

    <!-- Privacy -->
    <section class="container-page grid gap-10 py-14 sm:gap-12 sm:py-20 lg:grid-cols-2 lg:items-center" aria-labelledby="privacy-title">
      <div>
        <span v-reveal class="eyebrow">الخصوصية أولًا</span>
        <h2 id="privacy-title" v-reveal="100" class="mt-4 text-3xl sm:text-4xl">بيانات المريض لا تغادر إلى الذكاء الاصطناعي</h2>
        <p v-reveal="200" class="mt-4 text-base text-muted sm:text-lg">
          قبل أي تحليل، تُستبدل الأسماء وأرقام الهوية والجوالات برموز. والمستندات الأصلية مشفّرة بمفتاح مستقل لكل ملف، ولا يطّلع عليها إلا أنت والمحامي المراجِع، مع سجل تدقيق لكل اطلاع.
        </p>
        <ul class="mt-6 grid gap-3">
          <li v-for="(t, i) in ['ترميز تلقائي للبيانات المعرِّفة', 'تشفير كل مستند بمفتاح مستقل', 'سجل تدقيق لا يُعدَّل', 'حذف الحساب وبياناته عند الطلب']" :key="t" v-reveal="250 + i * 100" class="flex items-center gap-3 text-ink-2">
            <span class="grid h-7 w-7 place-items-center rounded-full bg-teal-50 text-teal-700"><AppIcon name="check" :size="16" /></span>{{ t }}
          </li>
        </ul>
      </div>
      <div v-reveal="200" class="relative">
        <div class="absolute -inset-3 sm:-inset-6 rounded-[32px] bg-gradient-to-br from-teal-50 to-gold-100 -z-10" aria-hidden="true" />
        <MaskDemo />
        <div class="mt-5 grid grid-cols-3 gap-2 text-center sm:gap-3">
          <div class="card stat"><b class="block text-[13px] text-teal-700 sm:text-xl" dir="ltr">XChaCha20</b><span class="text-xs text-muted">تشفير المستندات</span></div>
          <div class="card stat"><b class="block text-lg text-teal-700 sm:text-2xl">لكل ملف</b><span class="text-xs text-muted">مفتاح مستقل</span></div>
          <div class="card stat"><b class="block text-lg text-teal-700 sm:text-2xl" dir="ltr">2FA</b><span class="text-xs text-muted">للمحامين والإدارة</span></div>
        </div>
      </div>
    </section>

    <!-- Features -->
    <section class="border-y border-line bg-white" aria-labelledby="features-title">
      <div class="container-page py-14 sm:py-20">
        <h2 id="features-title" v-reveal class="text-center text-3xl sm:text-4xl">كل ما تحتاجه عند الشكوى</h2>
        <div class="mt-8 grid gap-4 sm:mt-12 sm:grid-cols-2 sm:gap-5">
          <article v-for="(f, i) in features" :key="f.title" v-reveal="i * 100" class="card tilt flex gap-4 !p-5 hover:shadow-xl sm:!p-6" @pointermove="tilt" @pointerleave="untilt">
            <span class="h-fit shrink-0 rounded-2xl bg-gradient-to-br from-teal-500 to-teal-700 p-3 text-white shadow-md"><AppIcon :name="f.icon" /></span>
            <div>
              <h3 class="text-lg">{{ f.title }}</h3>
              <p class="mt-1 text-muted">{{ f.text }}</p>
            </div>
          </article>
        </div>
      </div>
    </section>

    <!-- Download -->
    <section id="download" class="container-page py-14 sm:py-20" aria-labelledby="download-title">
      <div class="download relative overflow-hidden rounded-[28px] px-5 pt-10 text-white sm:rounded-[32px] sm:px-12 sm:pt-12 lg:py-0">
        <div class="hero-grid" aria-hidden="true" />
        <div class="relative grid items-center gap-8 lg:grid-cols-[1.2fr_1fr] lg:gap-10">
          <div>
            <h2 id="download-title" v-reveal class="text-3xl sm:text-4xl !text-white">حمّل التطبيق وابدأ بثقة</h2>
            <p v-reveal="100" class="mt-4 max-w-lg text-base text-teal-100 sm:text-lg">متاح لأطباء الأسنان المدعوّين. بعد التحميل اطلب رمز التفعيل من إدارة المنصة، واختر «لديّ رمز تفعيل».</p>
            <div v-reveal="200" class="mt-6 sm:mt-8"><StoreBadges /></div>
          </div>
          <div v-reveal="200" class="tilt flex h-[250px] justify-center sm:h-[340px] lg:h-auto lg:pt-12" @pointermove="tilt" @pointerleave="untilt">
            <PhoneFrame screen="onboarding" alt="شاشة البداية في تطبيق DentLegal" class="download-phone" />
          </div>
        </div>
      </div>
    </section>

    <!-- FAQ -->
    <section id="faq" class="container-page max-w-3xl pb-14 sm:pb-20" aria-labelledby="faq-title">
      <h2 id="faq-title" v-reveal class="text-center text-3xl sm:text-4xl">الأسئلة الشائعة</h2>
      <div class="mt-8 grid gap-3 sm:mt-10">
        <details v-for="(item, i) in faq" :key="item.q" v-reveal="i * 60" class="card group !p-4 sm:!p-5">
          <summary class="flex min-h-8 cursor-pointer list-none items-center justify-between gap-4 font-bold text-ink">
            {{ item.q }} <span class="text-xl text-teal-600 transition-transform group-open:rotate-45" aria-hidden="true">+</span>
          </summary>
          <p class="mt-3 text-muted">{{ item.a }}</p>
        </details>
      </div>
    </section>

    <section class="container-page pb-14 sm:pb-20">
      <div v-reveal class="card !px-5 !py-8 border-teal-100 bg-teal-50 text-center sm:!p-10">
        <h2 class="text-2xl">تواصل معنا</h2>
        <p class="mt-2 text-muted">لديك سؤال أو تريد الانضمام؟ يسعدنا تواصلك.</p>
        <div class="mt-6 flex flex-wrap justify-center gap-3">
          <a v-if="email" :href="`mailto:${email}`" class="btn btn-primary"><AppIcon name="mail" :size="18" /> راسلنا بالبريد</a>
          <a v-if="whatsappUrl" :href="whatsappUrl" class="btn btn-primary" rel="noopener"><AppIcon name="phone" :size="18" /> واتساب</a>
          <NuxtLink v-if="!email && !whatsappUrl" to="/support" class="btn btn-primary">صفحة الدعم</NuxtLink>
        </div>
      </div>
    </section>
  </div>
</template>

<style scoped>
.journey-line { position: absolute; top: 32px; inset-inline: 12%; height: 2px; background: linear-gradient(90deg, var(--color-gold-300), var(--color-teal-500)); transform-origin: right; animation: draw-line 1.6s cubic-bezier(.2, .7, .2, 1) both; animation-timeline: view(); animation-range: entry 20% cover 40%; }
.journey-node { position: relative; transition: transform .3s ease; }
li:hover .journey-node { transform: translateY(-4px) rotate(-4deg); }
.rail { display: flex; gap: 24px; overflow-x: auto; scroll-snap-type: x mandatory; padding: 8px max(20px, calc((100vw - 1160px) / 2 + 20px)) 24px; scrollbar-width: none; }
.rail::-webkit-scrollbar { display: none; }
.rail-card { flex: 0 0 200px; scroll-snap-align: center; transition: transform .4s cubic-bezier(.2, .7, .2, 1); }
.rail-card:hover { transform: translateY(-10px); }
.rail-card :deep(.phone) { max-width: 240px; }
@media (min-width: 640px) { .rail-card { flex-basis: 240px; } .rail { gap: 24px; } }
@media (max-width: 639px) { .rail { gap: 16px; } }
/* Phones: the four steps become a vertical timeline. */
@media (max-width: 767px) {
  .journey-step:not(:last-child)::before { content: ''; position: absolute; inset-inline-start: 31px; top: 72px; bottom: -24px; width: 2px; background: linear-gradient(var(--color-teal-500), var(--color-gold-300)); opacity: .5; }
}
.rail-btn { display: grid; place-items: center; width: 46px; height: 46px; border-radius: 999px; border: 1px solid rgba(255, 255, 255, .25); color: #fff; font-size: 20px; transition: background-color .2s ease; }
.rail-btn:hover { background: rgba(255, 255, 255, .12); }
.stat { padding: 12px 6px; overflow-wrap: anywhere; }
@media (min-width: 640px) { .stat { padding: 16px; } }
.download-phone { max-width: 230px; transform: translateY(24px); align-self: flex-start; }
@media (min-width: 640px) { .download-phone { max-width: 260px; } }
@media (min-width: 1024px) { .download-phone { max-width: 280px; transform: translateY(40px); } }
.download { background: radial-gradient(700px 400px at 80% 0%, rgba(22, 160, 138, .45), transparent 60%), linear-gradient(135deg, #0a2e3b, #0d6b5d); }
@media (prefers-reduced-motion: reduce) {
  .journey-line { animation: none; }
  .rail-card, .journey-node { transition: none; }
}
</style>
