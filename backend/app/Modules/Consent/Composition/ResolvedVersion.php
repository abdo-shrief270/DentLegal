<?php

declare(strict_types=1);

namespace App\Modules\Consent\Composition;

use App\Modules\Consent\Enums\TemplateVersionStatus;
use App\Modules\Consent\Models\ConsentTemplate;
use App\Modules\Consent\Models\TemplateSection;
use App\Modules\Consent\Models\TemplateVersion;
use Illuminate\Support\Collection;

/** The template version a block comes from: the template's current published one, or a demo clinic's draft. */
final class ResolvedVersion
{
    public function __construct(
        public readonly ConsentTemplate $template,
        public readonly TemplateVersion $version,
    ) {}

    public function isDraft(): bool
    {
        return $this->version->status !== TemplateVersionStatus::Published;
    }

    /** @return Collection<int, TemplateSection> In their order. */
    public function sections(): Collection
    {
        return $this->version->sections->sortBy('ordinal')->values();
    }
}
