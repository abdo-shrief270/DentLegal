<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Controllers;

use App\Modules\Consent\Customization\ChangeApplier;
use App\Modules\Consent\Customization\ConsentCustomizations;
use App\Modules\Consent\Customization\TemplateProposals;
use App\Modules\Consent\Enums\CustomizationMode;
use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Library\ContentRules;
use App\Modules\Consent\Records\ConsentDirectory;
use App\Modules\Consent\Support\ConsentScope;
use App\Modules\Consent\Support\ValidationMessages;
use App\Support\Api\FieldErrors;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

/**
 * Customisation of a consent's text (docs/dental-consent-api.md §10, plan story C6): revisions, their diff, reset,
 * and proposals for the library. Scope as §8; an employee needs `consents.prepare` on every route.
 */
final class CustomizationController
{
    public function __construct(private readonly ConsentCustomizations $customizations) {}

    public function index(Request $request, string $consent): JsonResponse
    {
        return response()->json(['data' => $this->customizations->list($this->consents($request), strtolower($consent))]);
    }

    public function store(Request $request, string $consent): JsonResponse
    {
        $consents = $this->consents($request);
        $max = ChangeApplier::MAX_TEXT;
        $data = $request->validate([
            'base_revision_no' => ['required', 'integer', 'min:1'],
            'mode' => ['required', Rule::enum(CustomizationMode::class)],
            'changes' => ['required', 'array', 'min:1', 'max:50'],
            'changes.*' => ['array'],
            'changes.*.op' => ['required', 'in:add_block,append,replace,remove_block'],
            'changes.*.key' => ['required_unless:changes.*.op,add_block', 'string', 'max:40'],
            'changes.*.after_key' => ['required_if:changes.*.op,add_block', 'string', 'max:40'],
            'changes.*.lang' => ['required_if:changes.*.op,append,replace', 'in:ar,en'],
            'changes.*.text' => ['nullable', 'string', "max:{$max}"],
            'changes.*.body_ar' => ['nullable', 'string', "max:{$max}"],
            'changes.*.body_en' => ['nullable', 'string', "max:{$max}"],
            'changes.*.reason' => ['sometimes', 'nullable', 'string', 'max:500'],
        ], ValidationMessages::with());

        $changes = array_values($data['changes']);
        $this->checkTexts($changes);

        $result = $this->customizations->customise($consents, strtolower($consent), (int) $data['base_revision_no'], CustomizationMode::from($data['mode']), $changes);

        return response()->json(['data' => $result], 201);
    }

    public function diff(Request $request, string $consent): JsonResponse
    {
        $consents = $this->consents($request);
        $data = $request->validate([
            'from' => ['sometimes', 'nullable', 'integer', 'min:1'],
            'to' => ['sometimes', 'nullable', 'integer', 'min:1'],
        ], ValidationMessages::with());

        return response()->json(['data' => $this->customizations->diff(
            $consents, strtolower($consent),
            isset($data['from']) ? (int) $data['from'] : null,
            isset($data['to']) ? (int) $data['to'] : null,
        )]);
    }

    public function reset(Request $request, string $consent): JsonResponse
    {
        $consents = $this->consents($request);
        $data = $request->validate(['base_revision_no' => ['sometimes', 'nullable', 'integer', 'min:1']], ValidationMessages::with());
        $base = isset($data['base_revision_no']) ? (int) $data['base_revision_no'] : null;

        return response()->json(['data' => $this->customizations->reset($consents, strtolower($consent), $base)], 201);
    }

    public function submitForReview(Request $request, string $consent, TemplateProposals $proposals): JsonResponse
    {
        $consents = $this->consents($request);
        $data = $request->validate([
            'block_keys' => ['required', 'array', 'min:1', 'max:30'],
            'block_keys.*' => ['required', 'string', 'max:40', 'distinct'],
            'note' => ['sometimes', 'nullable', 'string', 'max:500'],
        ], ValidationMessages::with());
        $note = trim((string) ($data['note'] ?? ''));
        $proposal = $proposals->submit($consents, strtolower($consent), array_values($data['block_keys']), $note === '' ? null : $note);

        return response()->json(['data' => ['proposal_id' => $proposal->id]], 201);
    }

    private function consents(Request $request): ConsentDirectory
    {
        return ConsentDirectory::forAnyOf(ConsentScope::from($request), StaffPermission::ConsentsPrepare);
    }

    /**
     * The doctor's text stays inside the template subset (paragraphs, bullets, bold, no HTML); an add_block needs
     * text in at least one language, and append and replace need text.
     *
     * @param  list<array<string, mixed>>  $changes
     */
    private function checkTexts(array $changes): void
    {
        $errors = FieldErrors::make();
        foreach ($changes as $i => $change) {
            $fields = $change['op'] === 'add_block' ? ['body_ar', 'body_en'] : (in_array($change['op'], ['append', 'replace'], true) ? ['text'] : []);
            $empty = true;
            foreach ($fields as $field) {
                $text = ChangeApplier::text($change[$field] ?? null);
                $empty = $empty && $text === '';
                foreach (ContentRules::freeText($text) as $e) {
                    $errors->add("changes.{$i}.{$field}", $e['code'], $e['message']);
                }
            }
            if ($fields !== [] && $empty) {
                $errors->add("changes.{$i}.".($fields[0] === 'text' ? 'text' : 'body_ar'), 'required', 'هذا الحقل مطلوب.');
            }
        }
        $errors->throwIfAny();
    }
}
