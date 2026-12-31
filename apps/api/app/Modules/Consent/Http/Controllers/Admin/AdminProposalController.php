<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Controllers\Admin;

use App\Modules\Consent\Customization\TemplateProposals;
use App\Modules\Consent\Enums\ProposalStatus;
use App\Modules\Consent\Models\TemplateChangeProposal;
use App\Modules\Consent\Support\ValidationMessages;
use App\Modules\Identity\Models\User;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

/**
 * The admin queue of proposed library changes (docs/dental-consent-api.md §10, plan story C6.4). Accepting creates a
 * new draft version of the template; publishing stays the normal two-reviewer step of §6.
 */
final class AdminProposalController
{
    public function __construct(private readonly TemplateProposals $proposals) {}

    public function index(Request $request): JsonResponse
    {
        $data = $request->validate([
            'status' => ['sometimes', 'nullable', Rule::enum(ProposalStatus::class)],
            'per_page' => ['sometimes', 'integer', 'min:1', 'max:100'],
        ], ValidationMessages::with());
        $page = TemplateChangeProposal::query()->with(['template', 'version', 'proposer:id,name', 'decider:id,name'])->withCount('items')
            ->when($data['status'] ?? null, fn (Builder $q, string $v) => $q->where('status', $v))
            ->orderByDesc('created_at')->orderByDesc('id')
            ->cursorPaginate((int) ($data['per_page'] ?? 50));

        return response()->json([
            'data' => collect($page->items())->map(fn (TemplateChangeProposal $p): array => TemplateProposals::summary($p))->values(),
            'meta' => ['next_cursor' => $page->nextCursor()?->encode()],
        ]);
    }

    public function show(string $proposal): JsonResponse
    {
        return response()->json(['data' => TemplateProposals::detail($this->find($proposal))]);
    }

    public function accept(Request $request, string $proposal): JsonResponse
    {
        [$accepted, $problems] = $this->proposals->accept(strtolower($proposal), $this->note($request), $this->admin($request));

        return response()->json(['data' => TemplateProposals::detail($this->find($accepted->id)), 'meta' => ['content_problems' => $problems]]);
    }

    public function reject(Request $request, string $proposal): JsonResponse
    {
        $rejected = $this->proposals->reject(strtolower($proposal), $this->note($request), $this->admin($request));

        return response()->json(['data' => TemplateProposals::detail($this->find($rejected->id))]);
    }

    private function find(string $id): TemplateChangeProposal
    {
        return TemplateChangeProposal::query()->with(['template', 'version', 'proposer:id,name', 'decider:id,name', 'items'])->findOrFail(strtolower($id));
    }

    private function note(Request $request): ?string
    {
        $data = $request->validate(['note' => ['sometimes', 'nullable', 'string', 'max:500']], ValidationMessages::with());
        $note = trim((string) ($data['note'] ?? ''));

        return $note === '' ? null : $note;
    }

    private function admin(Request $request): User
    {
        $user = $request->user();
        assert($user instanceof User);

        return $user;
    }
}
