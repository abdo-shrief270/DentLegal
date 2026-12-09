<?php

declare(strict_types=1);

namespace App\Modules\Ai\Http\Controllers;

use App\Modules\Ai\AiSettings;
use App\Modules\Audit\AuditLogger;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

/** «إعدادات الذكاء الاصطناعي»: the Claude model and effort for each use. Applies from the next request. */
final class AdminAiSettingsController
{
    public function __construct(private readonly AuditLogger $audit) {}

    public function index(): JsonResponse
    {
        $defaults = (array) config('dentlegal.ai.uses');
        $uses = [];
        foreach (AiSettings::all() as $use => $s) {
            $uses[] = ['use' => $use, ...$s, 'default_model' => $defaults[$use]['model'], 'default_effort' => $defaults[$use]['effort']];
        }
        $models = [];
        foreach ((array) config('dentlegal.ai.models') as $id => $m) {
            $models[] = ['id' => $id, ...$m];
        }

        return response()->json(['data' => ['uses' => $uses, 'models' => $models, 'efforts' => config('dentlegal.ai.efforts')]]);
    }

    public function update(Request $request, string $use): JsonResponse
    {
        abort_unless(in_array($use, AiSettings::uses(), true), 404);
        $data = $request->validate([
            'model' => ['required', 'string', Rule::in(array_keys((array) config('dentlegal.ai.models')))],
            'effort' => ['required', 'string', Rule::in((array) config('dentlegal.ai.efforts'))],
        ]);
        $before = AiSettings::for($use);
        AiSettings::set($use, $data['model'], $data['effort'], $request->user()?->getKey());
        $this->audit->record('ai.settings_updated', null, null, ['use' => $use, 'before' => $before, 'after' => $data]);

        return response()->json(['data' => ['use' => $use, ...AiSettings::all()[$use]]]);
    }
}
