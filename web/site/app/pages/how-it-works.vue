<script setup lang="ts">
usePageMeta(
  'كيف يعمل DentLegal',
  'رحلة طبيب الأسنان في DentLegal خطوة بخطوة: التفعيل، وتسجيل القضية ورفع المستندات، وترميز بيانات المريض والتحليل الذكي، ومسودة الرد، ثم اعتماد المحامي المرخّص.',
  '/how-it-works',
)

type Visual = 'code' | 'mask' | 'stamp' | 'notify' | undefined
interface Chapter { id: string; screen: string; device?: 'laptop'; label: string; title: string; story: string; text: string; points: string[]; visual?: Visual }

// The dentist in the story and every value on the screens are invented.
const chapters: Chapter[] = [
  {
    id: 'invite', screen: 'onboarding', label: 'الدعوة', visual: 'code',
    title: 'تصلك دعوة برمز تفعيل',
    story: 'د. سلمى طبيبة أسنان في جدة، انضمت عيادتها إلى DentLegal.',
    text: 'تضيفك إدارة المنصة طبيبًا معتمدًا، وتصلك منها رسالة فيها رابط التطبيق ورمز تفعيل لمرة واحدة.',
    points: ['الرمز صالح لأيام محدودة', 'لا يُستخدم إلا مع رقم جوالك'],
  },
  {
    id: 'activate', screen: 'login', label: 'التفعيل',
    title: 'فعّل حسابك واختر كلمة مرورك',
    story: 'حمّلت سلمى التطبيق واختارت «لديّ رمز تفعيل».',
    text: 'أدخل رقم جوالك ورمز التفعيل وكلمة مرور جديدة. بعدها تدخل برقم جوالك أو بريدك وكلمة المرور، ويحمي قفل التطبيق جلستك.',
    points: ['دخول برقم الجوال أو البريد', 'نسيت كلمة المرور؟ رمز جديد من الإدارة'],
  },
  {
    id: 'home', screen: 'home', label: 'الرئيسية',
    title: 'كل قضاياك في شاشة واحدة',
    story: 'أكملت ملفها المهني، فظهرت لها الرئيسية.',
    text: 'قضاياك النشطة وحالة كل منها، وآخر الردود الجاهزة، واختصارات لقضية جديدة أو استشارة أو متابعة.',
    points: ['حالة كل قضية لحظة بلحظة', 'تنبيه عند كل تحديث'],
  },
  {
    id: 'consult', screen: 'consult', label: 'الاستشارة',
    title: 'اسأل المستشار القانوني الذكي',
    story: 'قبل أي شكوى، سألت سلمى: هل يلزمني الإفصاح عن ملف المريض لشركة التأمين؟',
    text: 'إجابات مبنية على الأنظمة الصحية السعودية مع رقم المادة، واعتذار صريح عندما لا تكفي المصادر بدل التخمين.',
    points: ['مصدر مع كل إجابة', 'تقييم الإجابة بنقرة'],
  },
  {
    id: 'case', screen: 'new-case', label: 'القضية',
    title: 'وصلتك شكوى؟ سجّلها في دقائق',
    story: 'بعد أشهر وصل سلمى خطاب إحالة من الشؤون الصحية بشأن شكوى مريض.',
    text: 'معالج من أربع خطوات: نوع القضية، والجهة ورقم الخطاب والتواريخ، ثم الوقائع بلغتك، والإقرارات.',
    points: ['شكوى مريض أو إحالة أو استدعاء', 'تنبيه إن كتبت بيانات معرِّفة للمريض'],
  },
  {
    id: 'documents', screen: 'documents', label: 'المستندات',
    title: 'صوّر المستندات أو ارفعها',
    story: 'صوّرت خطاب الشكوى بكاميرا الجوال، ورفعت إقرار الموافقة والأشعة.',
    text: 'كل مستند يُشفَّر بمفتاح مستقل فور رفعه، ويُقرأ نصه حتى لو كان صورة ممسوحة.',
    points: ['مسح بالكاميرا أو PDF', 'تشفير لكل ملف على حدة'],
  },
  {
    id: 'analysis', screen: 'analysis', label: 'التحليل', visual: 'mask',
    title: 'ترميز البيانات ثم التحليل الذكي',
    story: 'قبل التحليل، استُبدل اسم المريض ورقمه برموز، فلم يصل أي منها إلى الذكاء الاصطناعي.',
    text: 'تقييم لقوة موقفك، ونقاط القوة والضعف، والإجراءات الموصى بها، مع المادة النظامية التي يستند إليها كل استنتاج.',
    points: ['ترميز تلقائي قبل التحليل', 'مادة نظامية مع كل استنتاج'],
  },
  {
    id: 'draft', screen: 'draft', label: 'المسودة',
    title: 'مسودة رد رسمي جاهزة للمراجعة',
    story: 'وجدت سلمى مسودة مرتبة: الوقائع، ثم الدفوع، ثم الطلبات.',
    text: 'مسودة بصياغة رسمية موجّهة إلى الجهة، مع الإشارة إلى مستنداتك ومواد النظام. ترسلها للمراجعة القانونية بضغطة.',
    points: ['الوقائع والدفوع والطلبات', 'ربط كل دفع بمستنده'],
  },
  {
    id: 'lawyer', screen: 'lawyer-review', device: 'laptop', label: 'المحامي', visual: 'stamp',
    title: 'محامٍ مرخّص يراجع ويعتمد',
    story: 'في بوابة المحامين، فتحت المحامية المراجِعة قضية سلمى.',
    text: 'يتحقق المحامي من كل استشهاد ومستند، وتنبهه فحوص الجودة الآلية لأي اقتباس غير مطابق، ويعدّل الصياغة عند الحاجة ثم يعتمد الرد.',
    points: ['فحوص جودة آلية', 'سجل لكل تعديل واعتماد'],
  },
  {
    id: 'approved', screen: 'approved', label: 'الرد المعتمد', visual: 'notify',
    title: 'ردّك المعتمد بين يديك',
    story: 'وصل سلمى إشعار: «اعتُمد الرد على قضيتك». شاركته مع الجهة في اليوم نفسه.',
    text: 'رد نهائي يحمل اعتماد المحامي، تحفظه أو تشاركه مباشرة، ويبقى في سجل قضيتك.',
    points: ['إشعار فوري', 'مشاركة أو حفظ PDF'],
  },
]

const active = ref(0)
const progress = ref(0)
const story = ref<HTMLElement | null>(null)
const current = computed(() => chapters[active.value]!)

onMounted(() => {
  const els = story.value?.querySelectorAll<HTMLElement>('[data-chapter]') ?? []
  const io = new IntersectionObserver((entries) => {
    for (const e of entries) if (e.isIntersecting) active.value = Number((e.target as HTMLElement).dataset.chapter)
  }, { rootMargin: '-45% 0px -45% 0px' })
  els.forEach((el) => io.observe(el))

  let raf = 0
  const onScroll = () => {
    cancelAnimationFrame(raf)
    raf = requestAnimationFrame(() => {
      const el = story.value
      if (!el) return
      const r = el.getBoundingClientRect()
      progress.value = Math.min(1, Math.max(0, (window.innerHeight * 0.5 - r.top) / r.height))
    })
  }
  onScroll()
  window.addEventListener('scroll', onScroll, { passive: true })
  onBeforeUnmount(() => { io.disconnect(); window.removeEventListener('scroll', onScroll); cancelAnimationFrame(raf) })
})

const go = (i: number) => document.getElementById(`ch-${chapters[i]!.id}`)?.scrollIntoView({ behavior: 'smooth', block: 'center' })
const base = useRuntimeConfig().app.baseURL
</script>

<template>
  <div>
    <div class="story-progress" :style="{ transform: `scaleX(${progress})` }" aria-hidden="true" />

    <section class="hero">
      <div class="hero-grid" aria-hidden="true" />
      <span class="orb h-80 w-80 bg-teal-500 top-10 end-10" aria-hidden="true" />
      <div class="container-page relative py-14 text-center sm:py-28">
        <span v-reveal class="eyebrow eyebrow-dark">كيف يعمل</span>
        <h1 v-reveal="100" class="mx-auto mt-5 max-w-3xl text-[2.1rem] leading-[1.3] sm:text-6xl !text-white">
          قصة شكوى <span class="text-gradient">من أول رسالة إلى ردّ معتمد</span>
        </h1>
        <p v-reveal="200" class="mx-auto mt-6 max-w-2xl text-base text-teal-100 sm:text-lg">
          تابع د. سلمى، طبيبة أسنان (شخصية افتراضية)، وهي تستخدم DentLegal في عشر محطات. مرّر للأسفل لترى كل شاشة في وقتها.
        </p>
        <ol v-reveal="300" class="mx-auto mt-8 flex max-w-3xl sm:mt-10 flex-wrap justify-center gap-2" aria-label="المحطات">
          <li v-for="(c, i) in chapters" :key="c.id">
            <button type="button" class="chip" @click="go(i)"><b>{{ i + 1 }}</b> {{ c.label }}</button>
          </li>
        </ol>
        <div class="scroll-cue mx-auto mt-12" aria-hidden="true"><span /></div>
      </div>
    </section>

    <section ref="story" class="story container-page relative py-6 sm:py-16 lg:grid lg:grid-cols-[1fr_minmax(0,420px)] lg:gap-16" aria-label="رحلة الطبيب">
      <!-- Chapters -->
      <div>
        <article v-for="(c, i) in chapters" :id="`ch-${c.id}`" :key="c.id" :data-chapter="i" class="chapter" :class="{ 'is-active': active === i }">
          <div class="chapter-rail" aria-hidden="true"><span class="chapter-dot">{{ i + 1 }}</span></div>
          <div class="min-w-0">
            <span class="eyebrow">{{ i + 1 }} · {{ c.label }}</span>
            <h2 class="mt-3 text-[1.7rem] sm:text-4xl">{{ c.title }}</h2>
            <p class="story-line mt-4">{{ c.story }}</p>
            <p class="mt-3 text-base text-muted sm:text-lg">{{ c.text }}</p>
            <ul class="mt-5 flex flex-wrap gap-2">
              <li v-for="p in c.points" :key="p" class="point"><AppIcon name="check" :size="15" /> {{ p }}</li>
            </ul>

            <div v-if="c.visual" class="mt-7 max-w-md">
              <div v-if="c.visual === 'code'" class="bubble-wrap">
                <div class="bubble">
                  <p class="text-sm">مرحبًا د. سلمى، تمت دعوتك إلى DentLegal. حمّل التطبيق واختر «لديّ رمز تفعيل»:</p>
                  <p class="mt-2 font-mono text-2xl font-bold tracking-[.2em] text-teal-700" dir="ltr">K7QM-3XPA</p>
                  <span class="bubble-time">10:42 ✓✓</span>
                </div>
              </div>
              <MaskDemo v-else-if="c.visual === 'mask'" />
              <div v-else-if="c.visual === 'stamp'" class="stamp-card card">
                <p class="text-sm text-muted">الرد على الشكوى 02871/1448</p>
                <p class="mt-1 font-bold">راجعته واعتمدته: المحامية المراجِعة</p>
                <span class="stamp" :class="{ 'is-on': active === i }">معتمد</span>
              </div>
              <div v-else-if="c.visual === 'notify'" class="notify" :class="{ 'is-on': active === i }">
                <img :src="`${base}favicon.svg`" width="36" height="36" alt="" class="rounded-lg" />
                <div>
                  <p class="text-sm font-bold">DentLegal <span class="font-normal text-muted">· الآن</span></p>
                  <p class="text-sm">اعتُمد الرد على قضيتك <bdi class="whitespace-nowrap">DL-2026-0152</bdi>. اضغط لعرضه.</p>
                </div>
              </div>
            </div>

            <!-- Small screens: the device sits inside each chapter. -->
            <div class="chapter-device mt-8 flex justify-center lg:hidden">
              <div v-if="c.device === 'laptop'" class="laptop w-full"><img :src="`${base}screens/${c.screen}.webp`" alt="بوابة المحامي: مراجعة مسودة الرد واعتمادها" loading="lazy" width="1440" height="834" /></div>
              <PhoneFrame v-else :screen="c.screen" :alt="`شاشة ${c.label} في تطبيق DentLegal`" />
            </div>
          </div>
        </article>
      </div>

      <!-- Large screens: one sticky stage that swaps screens as chapters pass. -->
      <div class="hidden lg:block">
        <div class="stage">
          <div class="stage-glow" aria-hidden="true" />
          <div class="device-swap" :class="{ 'show-laptop': current.device === 'laptop' }">
            <figure class="phone stage-phone">
              <div class="phone-screen" :style="{ '--bar': statusBarColor(current.screen) }">
                <span class="phone-notch" aria-hidden="true" />
                <div class="phone-viewport">
                  <img v-for="(c, i) in chapters.filter((x) => !x.device)" :key="c.id" :src="`${base}screens/${c.screen}.webp`"
                    :alt="current.screen === c.screen ? `شاشة ${c.label} في تطبيق DentLegal` : ''" :aria-hidden="current.screen !== c.screen"
                    width="390" height="844" :loading="i < 2 ? 'eager' : 'lazy'" class="phone-swap" :class="{ 'is-on': current.screen === c.screen }" />
                </div>
              </div>
            </figure>
            <div class="laptop stage-laptop">
              <img :src="`${base}screens/lawyer-review.webp`" alt="بوابة المحامي: مراجعة مسودة الرد واعتمادها" width="1440" height="834" loading="lazy" />
            </div>
          </div>
          <div class="stage-caption" aria-live="polite">
            <span class="text-teal-700 font-bold">{{ active + 1 }}/{{ chapters.length }}</span> {{ current.label }}
          </div>
        </div>
      </div>
    </section>

    <section class="container-page pb-14 sm:pb-20">
      <div v-reveal class="relative overflow-hidden rounded-[28px] px-5 py-12 sm:rounded-[32px] sm:py-14 text-center text-white sm:px-12 cta">
        <div class="hero-grid" aria-hidden="true" />
        <h2 class="relative text-3xl sm:text-4xl !text-white">جاهز لتكون قصتك التالية أهدأ؟</h2>
        <p class="relative mx-auto mt-4 max-w-xl text-lg text-teal-100">حمّل التطبيق واطلب رمز التفعيل من إدارة المنصة.</p>
        <div class="relative mt-8 flex justify-center"><StoreBadges /></div>
      </div>
    </section>
  </div>
</template>

<style scoped>
.story { overflow-x: clip; overflow-clip-margin: 0; }
.story-progress { position: fixed; top: 0; inset-inline: 0; height: 3px; z-index: 60; background: linear-gradient(90deg, var(--color-gold-300), var(--color-teal-500)); transform-origin: right; transition: transform .1s linear; }
.chip { display: inline-flex; gap: 6px; align-items: center; border-radius: 999px; padding: 6px 14px; font-size: 14px; color: var(--color-teal-100); background: rgba(255, 255, 255, .08); border: 1px solid rgba(255, 255, 255, .15); transition: background-color .2s ease; }
.chip:hover { background: rgba(255, 255, 255, .18); color: #fff; }
.chip b { color: var(--color-gold-300); }
.scroll-cue { width: 26px; height: 42px; border-radius: 999px; border: 2px solid rgba(255, 255, 255, .4); display: grid; justify-items: center; padding-top: 6px; }
.scroll-cue span { width: 4px; height: 8px; border-radius: 4px; background: #fff; animation: cue 1.8s ease-in-out infinite; }
@keyframes cue { 0% { opacity: 0; transform: translateY(0); } 40% { opacity: 1; } 100% { opacity: 0; transform: translateY(14px); } }

.chapter { display: grid; grid-template-columns: 44px 1fr; gap: 20px; padding-block: 56px; opacity: .35; transition: opacity .6s ease; }
@media (min-width: 1024px) { .chapter { min-height: 78vh; align-items: center; } }
.chapter.is-active { opacity: 1; }
.chapter-rail { position: relative; display: flex; justify-content: center; }
.chapter-rail::before { content: ''; position: absolute; top: -56px; bottom: -56px; width: 2px; background: var(--color-line); }
.chapter:first-child .chapter-rail::before { top: 50%; }
.chapter:last-child .chapter-rail::before { bottom: 50%; }
.chapter-dot { position: relative; align-self: center; display: grid; place-items: center; width: 40px; height: 40px; border-radius: 999px; background: #fff; border: 2px solid var(--color-line); font-weight: 800; color: var(--color-muted); transition: all .4s ease; }
.chapter.is-active .chapter-dot { background: var(--color-teal-600); border-color: var(--color-teal-600); color: #fff; box-shadow: 0 0 0 8px rgba(22, 160, 138, .15); transform: scale(1.1); }
.story-line { font-size: 1.15rem; font-weight: 700; color: var(--color-teal-700); border-inline-start: 3px solid var(--color-gold-300); padding-inline-start: 14px; }
.point { display: inline-flex; align-items: center; gap: 6px; border-radius: 999px; padding: 4px 12px; font-size: 14px; background: #fff; border: 1px solid var(--color-line); color: var(--color-ink-2); }
.point :deep(svg) { color: var(--color-teal-600); }

.stage { position: sticky; top: 110px; height: calc(100vh - 140px); min-height: 560px; display: grid; place-items: center; }
.stage-glow { position: absolute; width: 360px; height: 360px; border-radius: 999px; background: radial-gradient(circle, rgba(22, 160, 138, .35), transparent 70%); filter: blur(20px); }
.device-swap { position: relative; width: 100%; display: grid; place-items: center; perspective: 1400px; }
.stage-phone { max-width: 300px; transition: transform .8s cubic-bezier(.2, .7, .2, 1), opacity .6s ease; }
.phone-screen { transition: background-color .55s ease; }
.phone-swap { opacity: 0; transform: translateY(18px) scale(.97); transition: opacity .55s ease, transform .7s cubic-bezier(.2, .7, .2, 1); }
.phone-swap.is-on { opacity: 1; transform: none; }
.laptop.stage-laptop { position: absolute; top: 50%; left: 50%; width: 140%; max-width: 600px; opacity: 0; transform: translate(-56%, -50%) rotateY(-25deg) translateX(-30px) scale(.9); transition: transform .8s cubic-bezier(.2, .7, .2, 1), opacity .6s ease; pointer-events: none; }
.show-laptop .stage-phone { opacity: 0; transform: rotateY(35deg) translateX(40px) scale(.9); }
.show-laptop .laptop.stage-laptop { opacity: 1; transform: translate(-56%, -50%); }
.stage-caption { position: absolute; bottom: 0; border-radius: 999px; background: #fff; padding: 6px 16px; font-size: 14px; box-shadow: 0 10px 30px -15px rgba(10, 46, 59, .4); }

.laptop { border-radius: 16px; padding: 10px 10px 18px; background: linear-gradient(145deg, #1b3a45, #061f28); box-shadow: 0 40px 80px -30px rgba(6, 31, 40, .55); position: relative; }
.laptop img { display: block; width: 100%; border-radius: 8px; }
.laptop::after { content: ''; position: absolute; bottom: -10px; inset-inline: -6%; height: 12px; border-radius: 0 0 14px 14px; background: linear-gradient(#c9d3d6, #8ea0a6); }

.bubble-wrap { padding: 18px; border-radius: 20px; background: #e9f5ef; }
.bubble { position: relative; max-width: 90%; border-radius: 16px 16px 16px 4px; background: #fff; padding: 12px 14px 22px; box-shadow: 0 2px 4px rgba(0, 0, 0, .06); animation: slide-up .8s both; }
.bubble-time { position: absolute; bottom: 4px; inset-inline-end: 10px; font-size: 11px; color: #4fb6ec; }
.stamp-card { position: relative; overflow: hidden; }
.stamp { position: absolute; inset-inline-end: 18px; top: 50%; margin-top: -26px; border: 3px solid var(--color-gold-500); color: var(--color-gold-500); border-radius: 10px; padding: 4px 16px; font-size: 24px; font-weight: 800; opacity: 0; transform: rotate(-12deg); }
.stamp.is-on { animation: stamp .7s cubic-bezier(.2, .7, .2, 1) .3s both; }
.notify { display: flex; gap: 12px; align-items: center; border-radius: 18px; padding: 12px 14px; background: rgba(255, 255, 255, .92); border: 1px solid var(--color-line); box-shadow: 0 20px 40px -20px rgba(10, 46, 59, .45); opacity: 0; transform: translateY(-20px); transition: all .7s cubic-bezier(.2, .7, .2, 1) .2s; }
.notify.is-on { opacity: 1; transform: none; }
.cta { background: radial-gradient(700px 400px at 20% 0%, rgba(22, 160, 138, .45), transparent 60%), linear-gradient(135deg, #0a2e3b, #0d6b5d); }

@media (max-width: 1023px) {
  /* One column: no rail, a divider between chapters, smaller devices. */
  .chapter { opacity: 1; display: block; padding-block: 40px; }
  .chapter + .chapter { border-top: 1px solid var(--color-line); }
  .chapter-rail { display: none; }
  .chapter-device :deep(.phone) { max-width: 240px; }
  .notify { opacity: 1; transform: none; }
  .stamp { opacity: 1; }
}
@media (max-width: 639px) {
  .story-line { font-size: 1.05rem; }
  .stamp-card { padding-inline-end: 124px; }
  .stamp { font-size: 20px; padding: 2px 12px; margin-top: -22px; inset-inline-end: 14px; }
  .bubble-wrap { padding: 12px; }
  .chip { padding: 5px 11px; font-size: 13px; }
}
@media (prefers-reduced-motion: reduce) {
  .chapter, .phone-swap, .stage-phone, .stage-laptop, .notify, .story-progress { transition: none; }
  .scroll-cue span, .bubble, .stamp.is-on { animation: none; }
  .stamp { opacity: 1; }
  .notify { opacity: 1; transform: none; }
}
</style>
