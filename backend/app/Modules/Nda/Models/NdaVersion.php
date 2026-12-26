<?php

declare(strict_types=1);

namespace App\Modules\Nda\Models;

use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Carbon;

/**
 * One text of «اتفاقية عدم الإفصاح». A draft (published_at null) can be edited; once published it never changes, and
 * the latest published version is the current one that every dentist must accept.
 *
 * @property string $id
 * @property int $version
 * @property string $title
 * @property string $body_ar
 * @property string|null $body_en
 * @property string|null $content_sha256
 * @property Carbon|null $published_at
 * @property string|null $published_by
 * @property string|null $created_by
 * @property Carbon $created_at
 * @property Carbon $updated_at
 */
class NdaVersion extends Model
{
    use HasUuids;

    protected $fillable = ['version', 'title', 'body_ar', 'body_en', 'content_sha256', 'published_at', 'published_by', 'created_by'];

    protected function casts(): array
    {
        return ['version' => 'integer', 'published_at' => 'datetime'];
    }

    /** @return HasMany<NdaAcceptance, $this> */
    public function acceptances(): HasMany
    {
        return $this->hasMany(NdaAcceptance::class);
    }

    /** The version every dentist must have accepted, or null while none is published. */
    public static function current(): ?self
    {
        return self::query()->whereNotNull('published_at')->orderByDesc('version')->first();
    }

    /** @param Builder<self> $query */
    public function scopePublished(Builder $query): void
    {
        $query->whereNotNull('published_at');
    }

    public function isDraft(): bool
    {
        return $this->published_at === null;
    }

    /**
     * What the dentist accepts, hashed: «v{version}\n{title}\n\n{body_ar}» plus «\n\n{body_en}» when there is an
     * English text. Clients never recompute it; they echo the value they were shown.
     */
    public function computeHash(): string
    {
        $text = "v{$this->version}\n{$this->title}\n\n{$this->body_ar}";
        if ($this->body_en !== null && $this->body_en !== '') {
            $text .= "\n\n{$this->body_en}";
        }

        return hash('sha256', $text);
    }
}
