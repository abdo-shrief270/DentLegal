<?php

declare(strict_types=1);

namespace App\Modules\Cases\Support;

use App\Modules\Cases\Enums\CaseStage;
use App\Support\Masking\PatternMasker;

/**
 * The details only some stages ask for (`cases.stage_data`, encrypted), next to the common ones every stage keeps in
 * its own columns (authority: the body, court or insurer; complaint_no: the reference, case or policy number;
 * received_on). Free text is pattern-masked before it is stored, like the facts.
 */
final class StageData
{
    /** Free-text fields, masked. */
    private const TEXT = ['investigator_questions', 'judgment_summary', 'objection_grounds', 'claim_reason'];

    /** @var array<string, string> Arabic labels, for the case file the AI reads */
    private const LABELS = [
        'investigation_date' => 'تاريخ التحقيق',
        'investigator_questions' => 'أسئلة المحقق',
        'session_date' => 'موعد جلسة الصلح',
        'hearing_date' => 'موعد الجلسة',
        'judgment_date' => 'تاريخ الحكم أو القرار',
        'judgment_summary' => 'ملخص الحكم أو القرار',
        'objection_grounds' => 'أسباب الاعتراض كما يراها الطبيب',
        'policy_valid_until' => 'سريان وثيقة التأمين حتى',
        'claim_amount' => 'مبلغ المطالبة',
        'claim_reason' => 'سبب المطالبة',
    ];

    /**
     * Validation rules for the `stage_data` object of a request.
     *
     * @return array<string, list<string>>
     */
    public static function rules(CaseStage $stage, string $prefix = 'stage_data.'): array
    {
        $date = ['nullable', 'date_format:Y-m-d'];
        $rules = match (true) {
            $stage === CaseStage::InvestigationStatement => ['investigation_date' => [...$date, 'before_or_equal:today'], 'investigator_questions' => ['nullable', 'string', 'max:4000']],
            $stage === CaseStage::Settlement => ['session_date' => $date],
            $stage === CaseStage::CourtMemo => ['hearing_date' => $date],
            $stage->answersADecision() => [
                'judgment_date' => ['required', 'date_format:Y-m-d', 'before_or_equal:today'],
                'judgment_summary' => ['required', 'string', 'min:10', 'max:2000'],
                'objection_grounds' => ['nullable', 'string', 'max:4000'],
            ],
            $stage === CaseStage::InsuranceClaim => ['policy_valid_until' => $date, 'claim_amount' => ['nullable', 'string', 'max:40'], 'claim_reason' => ['nullable', 'string', 'max:2000']],
            default => [],
        };
        $out = [rtrim($prefix, '.') => ['nullable', 'array']];
        foreach ($rules as $key => $r) {
            $out[$prefix.$key] = $r;
        }

        return $out;
    }

    /**
     * Only this stage's fields, trimmed, blanks dropped, free text masked.
     *
     * @param  array<string, mixed>|null  $input
     * @return array<string, string>
     */
    public static function clean(CaseStage $stage, ?array $input, PatternMasker $masker): array
    {
        $out = [];
        foreach (array_keys(self::rules($stage, '')) as $key) {
            $value = trim((string) ($input[$key] ?? ''));
            if ($key === '' || $value === '') {
                continue;
            }
            $out[$key] = in_array($key, self::TEXT, true) ? $masker->mask($value)->text : $value;
        }

        return $out;
    }

    /**
     * Lines for the case file the AI reads.
     *
     * @param  array<string, string>  $data
     */
    public static function describe(array $data): string
    {
        $lines = [];
        foreach ($data as $key => $value) {
            $label = self::LABELS[$key] ?? $key;
            $lines[] = str_contains($value, "\n") ? "{$label}:\n{$value}" : "{$label}: {$value}";
        }

        return implode("\n", $lines);
    }
}
