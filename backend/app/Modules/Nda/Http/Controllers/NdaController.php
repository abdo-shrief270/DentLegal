<?php

declare(strict_types=1);

namespace App\Modules\Nda\Http\Controllers;

use App\Modules\Identity\Enums\Platform;
use App\Modules\Identity\Models\User;
use App\Modules\Nda\Actions\AcceptNda;
use App\Modules\Nda\Models\NdaAcceptance;
use App\Modules\Nda\Models\NdaVersion;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;
use Laravel\Sanctum\PersonalAccessToken;

/** The dentist's side of «اتفاقية عدم الإفصاح»: read the current text, accept it. Outside the `nda` middleware. */
final class NdaController
{
    public function show(Request $request): JsonResponse
    {
        $user = $this->user($request);
        $current = NdaVersion::current();
        $latest = NdaAcceptance::query()->where('user_id', $user->id)->orderByDesc('version')->first();
        $accepted = $current !== null && $latest !== null && $latest->nda_version_id === $current->id;

        return response()->json(['data' => [
            'required' => $current !== null && ! $accepted,
            'current' => $current === null ? null : self::version($current),
            'accepted' => $accepted,
            // The dentist's latest acceptance, which may be of an earlier version.
            'acceptance' => $latest?->toApi(),
        ]]);
    }

    public function accept(Request $request, AcceptNda $accept): JsonResponse
    {
        $data = $request->validate([
            'nda_version_id' => ['required', 'uuid'],
            'content_sha256' => ['required', 'string', 'size:64'],
            'platform' => ['nullable', Rule::enum(Platform::class)],
        ]);
        $user = $this->user($request);
        $token = $user->currentAccessToken();
        /** @phpstan-ignore instanceof.alwaysTrue */
        $tokenId = $token instanceof PersonalAccessToken ? $token->getKey() : null;
        $platform = $data['platform'] ?? ($tokenId === null ? null : $user->devices()->where('token_id', $tokenId)->first()?->platform->value);

        [$acceptance, $created] = $accept($user, $data['nda_version_id'], $data['content_sha256'], [
            'ip' => $request->ip(),
            'user_agent' => $request->userAgent(),
            'app_version' => $request->header('X-App-Version') ?: null,
            'platform' => $platform,
        ]);

        return response()->json(['data' => $acceptance->toApi()], $created ? 201 : 200);
    }

    /** @return array<string, mixed> */
    public static function version(NdaVersion $v): array
    {
        return [
            'id' => $v->id,
            'version' => $v->version,
            'title' => $v->title,
            'body_ar' => $v->body_ar,
            'body_en' => $v->body_en,
            'content_sha256' => $v->content_sha256,
            'published_at' => $v->published_at?->toIso8601ZuluString(),
        ];
    }

    private function user(Request $request): User
    {
        /** @var User $user */
        $user = $request->user();

        return $user;
    }
}
