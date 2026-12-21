<?php

namespace Database\Seeders;

use App\Modules\Consent\Library\Import\TemplateImporter;
use App\Modules\Consent\Models\ConsentTemplate;
use App\Modules\Consent\Models\DentalSpecialty;
use App\Modules\Consent\Models\Procedure;
use Illuminate\Database\Seeder;
use RuntimeException;

/**
 * Dental Consent reference data (DENTAL_CONSENT_PLAN.md Appendix B), safe in every environment: the 14 specialties,
 * the procedure catalogue with its local anaesthesia and radiography defaults, and the general local anaesthesia
 * and radiography modules (kind `module`, never selectable) as draft placeholders, and the client's own consent forms
 * (`consent-templates/library`) as drafts.
 *
 * Re-running only adds what is missing: names edited in the portal and published module versions are never
 * overwritten. Radiology holds modules only.
 */
class ConsentLibrarySeeder extends Seeder
{
    public const MODULES_DIR = __DIR__.'/consent-templates/modules';

    /** The client's own consent forms, transcribed as drafts: usable for real patients only once published (§6.6). */
    public const LIBRARY_DIR = __DIR__.'/consent-templates/library';

    /**
     * code => [name_ar, name_en, procedures: [code => [name_ar, name_en, la_default, radiography_default]]]
     *
     * @var array<string, array{0: string, 1: string, 2: array<string, array{0: string, 1: string, 2: bool, 3: bool}>}>
     */
    public const CATALOGUE = [
        'general' => ['طب الأسنان العام', 'General Dentistry', [
            'GEN-EXAM' => ['الفحص ووضع خطة العلاج', 'Examination and treatment planning', false, true],
            'GEN-SCALING' => ['إزالة الجير والتلميع', 'Scaling and polishing', false, false],
            'GEN-COMPOSITE' => ['حشوة بلون السن', 'Tooth-coloured filling', true, false],
            'GEN-AMALGAM' => ['حشوة الأملغم', 'Amalgam filling', true, false],
            'GEN-TEMP-FILLING' => ['حشوة مؤقتة', 'Temporary filling', false, false],
            'GEN-REFILL' => ['استبدال حشوة قديمة', 'Replacement of an old filling', true, false],
            'GEN-EXTRACTION' => ['خلع بسيط', 'Simple extraction', true, true],
            'GEN-FLUORIDE' => ['تطبيق الفلورايد', 'Fluoride application', false, false],
        ]],
        'endodontics' => ['علاج جذور الأسنان', 'Endodontics', [
            'ENDO-RCT' => ['علاج قناة الجذر', 'Root canal treatment', true, true],
            'ENDO-RETREAT' => ['إعادة علاج قناة الجذر', 'Root canal retreatment', true, true],
            'ENDO-EMERGENCY' => ['علاج اللب الإسعافي', 'Emergency pulp treatment', true, true],
            'ENDO-APICAL-SURGERY' => ['جراحة قمة الجذر', 'Apical surgery', true, true],
            'ENDO-INTERNAL-BLEACH' => ['التبييض الداخلي', 'Internal bleaching', false, true],
            'ENDO-POST-CORE' => ['الوتد والقلب', 'Post and core', true, true],
            'ENDO-APEXIFICATION' => ['إغلاق القمة والعلاج التجديدي', 'Apexification and regenerative treatment', true, true],
        ]],
        'oral_surgery' => ['جراحة الفم', 'Oral Surgery', [
            'OS-SURGICAL-EXTRACTION' => ['الخلع الجراحي', 'Surgical extraction', true, true],
            'OS-WISDOM' => ['إزالة ضرس العقل المدفون', 'Impacted wisdom tooth removal', true, true],
            'OS-MULTIPLE-EXTRACTIONS' => ['خلع أسنان متعددة', 'Multiple extractions', true, true],
            'OS-BIOPSY' => ['أخذ خزعة', 'Biopsy', true, false],
            'OS-CYST' => ['استئصال كيس', 'Cyst removal', true, true],
            'OS-FRENECTOMY' => ['قطع اللجام', 'Frenectomy', true, false],
            'OS-PREPROSTHETIC' => ['جراحة العظم قبل التركيبات', 'Pre-prosthetic bone surgery', true, true],
            'OS-INCISION-DRAINAGE' => ['شق الخراج وتصريفه', 'Incision and drainage', true, false],
            'OS-EXPOSURE' => ['كشف سن مطمور', 'Exposure of an impacted tooth', true, true],
        ]],
        'implants' => ['زراعة الأسنان', 'Dental Implants', [
            'IMP-PLACEMENT' => ['زراعة غرسة سنية', 'Implant placement', true, true],
            'IMP-IMMEDIATE' => ['الزراعة الفورية', 'Immediate implant', true, true],
            'IMP-BONE-GRAFT' => ['الطعم العظمي', 'Bone graft', true, true],
            'IMP-SINUS-LIFT' => ['رفع الجيب الأنفي', 'Sinus lift', true, true],
            'IMP-GBR' => ['التجديد العظمي الموجَّه', 'Guided bone regeneration', true, true],
            'IMP-CROWN-BRIDGE' => ['تاج أو جسر على الغرسة', 'Implant crown or bridge', false, true],
            'IMP-OVERDENTURE' => ['طقم مثبت على الغرسات', 'Implant overdenture', false, true],
            'IMP-REMOVAL-PERI' => ['إزالة الغرسة وعلاج التهاب ما حولها', 'Implant removal and peri-implantitis treatment', true, true],
        ]],
        'orthodontics' => ['تقويم الأسنان', 'Orthodontics', [
            'ORTHO-FIXED' => ['التقويم الثابت', 'Fixed braces', false, true],
            'ORTHO-ALIGNERS' => ['المصففات الشفافة', 'Clear aligners', false, true],
            'ORTHO-REMOVABLE' => ['الجهاز المتحرك', 'Removable appliance', false, true],
            'ORTHO-FUNCTIONAL' => ['الجهاز الوظيفي', 'Functional appliance', false, true],
            'ORTHO-MINISCREWS' => ['المسامير التقويمية الصغيرة', 'Mini-screws', true, true],
            'ORTHO-EXTRACTIONS' => ['الخلع لأسباب تقويمية', 'Extractions for orthodontic reasons', true, true],
            'ORTHO-RETAINERS' => ['المثبتات ومرحلة التثبيت', 'Retainers and retention', false, false],
        ]],
        'periodontics' => ['أمراض اللثة', 'Periodontics', [
            'PERIO-DEEP-CLEANING' => ['التنظيف العميق للجذور', 'Deep cleaning', true, true],
            'PERIO-GINGIVECTOMY' => ['قص اللثة', 'Gingivectomy', true, false],
            'PERIO-CROWN-LENGTHENING' => ['إطالة التاج', 'Crown lengthening', true, true],
            'PERIO-FLAP' => ['جراحة الشريحة اللثوية', 'Flap surgery', true, true],
            'PERIO-GUM-GRAFT' => ['ترقيع اللثة', 'Gum graft', true, false],
            'PERIO-REGENERATION' => ['التجديد اللثوي', 'Periodontal regeneration', true, true],
            'PERIO-SUPPORTIVE' => ['العناية الداعمة للثة', 'Supportive periodontal care', false, false],
        ]],
        'prosthodontics' => ['التركيبات السنية', 'Prosthodontics', [
            'PROS-CROWN' => ['التاج', 'Crown', true, true],
            'PROS-BRIDGE' => ['الجسر', 'Bridge', true, true],
            'PROS-INLAY-ONLAY' => ['الترميم الداخلي والخارجي (إنلاي وأونلاي)', 'Inlay and onlay', true, false],
            'PROS-COMPLETE-DENTURE' => ['الطقم الكامل', 'Complete denture', false, false],
            'PROS-PARTIAL-DENTURE' => ['الطقم الجزئي المتحرك', 'Removable partial denture', false, false],
            'PROS-IMMEDIATE-DENTURE' => ['الطقم الفوري', 'Immediate denture', true, true],
            'PROS-RELINE-REPAIR' => ['تبطين الطقم وإصلاحه', 'Denture reline and repair', false, false],
            'PROS-FULL-MOUTH' => ['إعادة التأهيل الشامل للفم', 'Full-mouth rehabilitation', true, true],
        ]],
        'cosmetic' => ['تجميل الأسنان', 'Cosmetic Dentistry', [
            'COS-OFFICE-WHITENING' => ['التبييض في العيادة', 'In-office whitening', false, false],
            'COS-HOME-WHITENING' => ['التبييض المنزلي', 'Home whitening', false, false],
            'COS-PORCELAIN-VENEERS' => ['القشور الخزفية', 'Porcelain veneers', true, false],
            'COS-COMPOSITE-BONDING' => ['القشور والترميم التجميلي بالكومبوزيت', 'Composite veneers and bonding', true, false],
            'COS-SMILE-MAKEOVER' => ['تصميم الابتسامة', 'Smile makeover', true, true],
            'COS-ENAMEL-RECONTOURING' => ['إعادة تشكيل المينا', 'Enamel recontouring', false, false],
            'COS-GUM-CONTOURING' => ['تجميل اللثة', 'Cosmetic gum contouring', true, false],
        ]],
        'pediatric' => ['طب أسنان الأطفال', 'Pediatric Dentistry', [
            'PED-EXAM' => ['الفحص والوقاية', 'Examination and prevention', false, true],
            'PED-SEALANTS' => ['سد الشقوق والميازيب', 'Fissure sealants', false, false],
            'PED-FLUORIDE-VARNISH' => ['ورنيش الفلورايد', 'Fluoride varnish', false, false],
            'PED-PULPOTOMY' => ['بتر اللب', 'Pulpotomy', true, true],
            'PED-PULPECTOMY' => ['استئصال لب السن اللبني', 'Pulpectomy of a primary tooth', true, true],
            'PED-SSC' => ['التاج المعدني (الستانلس ستيل)', 'Stainless-steel crown', true, false],
            'PED-EXTRACTION' => ['خلع السن اللبني', 'Primary tooth extraction', true, true],
            'PED-SPACE-MAINTAINER' => ['حافظ المسافة', 'Space maintainer', false, true],
            'PED-BEHAVIOUR' => ['توجيه السلوك والتثبيت الوقائي', 'Behaviour guidance and protective stabilisation', false, false],
        ]],
        'pediatric_sedation' => ['تهدئة الأطفال', 'Pediatric Sedation', [
            'SED-NITROUS' => ['التهدئة بأكسيد النيتروز', 'Nitrous oxide sedation', false, false],
            'SED-ORAL' => ['التهدئة بالفم', 'Oral sedation', false, false],
            'SED-IV' => ['التهدئة الوريدية', 'Intravenous sedation', false, false],
            'SED-INSTRUCTIONS' => ['تعليمات ما قبل التهدئة وما بعدها', 'Pre- and post-sedation instructions', false, false],
        ]],
        'radiology' => ['الأشعة السنية', 'Dental Radiology', []],
        'oral_medicine' => ['طب الفم', 'Oral Medicine', [
            'OM-LESION-ASSESSMENT' => ['تقييم آفات الفم', 'Oral lesion assessment', false, true],
            'OM-MUCOSAL' => ['علاج القرح وأمراض الغشاء المخاطي', 'Treatment of ulcers and mucosal disease', false, false],
            'OM-DRY-BURNING' => ['علاج جفاف الفم وحرقته', 'Dry mouth and burning mouth care', false, false],
            'OM-MEDICALLY-COMPLEX' => ['رعاية المرضى ذوي الحالات الطبية المعقدة', 'Care for medically complex patients', false, false],
            'OM-INTRALESIONAL' => ['الحقن داخل الآفة', 'Intralesional injection', true, false],
        ]],
        'tmj' => ['المفصل الصدغي الفكي والإطباق', 'TMJ and Occlusion', [
            'TMJ-SPLINT' => ['جبيرة الإطباق', 'Occlusal splint', false, false],
            'TMJ-OCCLUSAL-ADJUSTMENT' => ['تعديل الإطباق', 'Occlusal adjustment', false, false],
            'TMJ-CONSERVATIVE' => ['العلاج التحفظي للمفصل الصدغي الفكي', 'Conservative TMJ therapy', false, false],
            'TMJ-INJECTION-LAVAGE' => ['حقن المفصل وغسله', 'Joint injection and lavage', true, true],
            'TMJ-BOTULINUM' => ['حقن البوتولينوم لعضلات المضغ', 'Botulinum toxin for the chewing muscles', false, false],
        ]],
        'emergency' => ['طوارئ الأسنان', 'Emergency Dentistry', [
            'EMG-PAIN-RELIEF' => ['تسكين الألم الإسعافي', 'Emergency pain relief', true, true],
            'EMG-EXTRACTION' => ['الخلع الإسعافي', 'Emergency extraction', true, true],
            'EMG-TRAUMA' => ['علاج إصابات الأسنان', 'Dental trauma care', true, true],
            'EMG-ABSCESS' => ['تصريف الخراج', 'Abscess drainage', true, true],
            'EMG-PULP' => ['علاج اللب الإسعافي', 'Emergency pulp treatment', true, true],
            'EMG-DRY-SOCKET' => ['النزيف بعد الخلع والسنخ الجاف', 'Post-extraction bleeding and dry socket', true, false],
        ]],
    ];

    public function run(TemplateImporter $importer): void
    {
        $ordinal = 0;
        foreach (self::CATALOGUE as $code => [$nameAr, $nameEn, $procedures]) {
            $specialty = DentalSpecialty::query()->firstOrCreate(
                ['code' => $code],
                ['name_ar' => $nameAr, 'name_en' => $nameEn, 'ordinal' => ++$ordinal * 10, 'active' => true],
            );
            foreach ($procedures as $procedureCode => [$procAr, $procEn, $la, $radiography]) {
                Procedure::query()->firstOrCreate(['code' => $procedureCode], [
                    'specialty_id' => $specialty->id, 'name_ar' => $procAr, 'name_en' => $procEn,
                    'local_anaesthesia_default' => $la, 'radiography_default' => $radiography, 'active' => true,
                ]);
            }
        }

        self::importOnce($importer, self::MODULES_DIR);
        self::importOnce($importer, self::LIBRARY_DIR);
    }

    /** Imports each file whose template doesn't exist yet; a template already in the library is left alone. */
    public static function importOnce(TemplateImporter $importer, string $dir): void
    {
        $files = glob($dir.'/*.txt') ?: [];
        sort($files);
        foreach ($files as $file) {
            $text = (string) file_get_contents($file);
            if (preg_match('/^code:\s*(\S+)\s*$/m', $text, $m) === 1 && ConsentTemplate::query()->where('code', $m[1])->exists()) {
                continue;
            }
            $report = $importer->import($text);
            if (! $report->ok()) {
                $first = $report->errors[0];

                throw new RuntimeException(basename($file).":{$first['line']}: {$first['message']}");
            }
        }
    }
}
