<?php

declare(strict_types=1);

namespace App\Modules\Nda\Models;

use App\Modules\Identity\Models\User;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

/**
 * A dentist's acceptance of one NDA version: append-only (database trigger), with the server time, the request's
 * IP, user agent and app version, and the hash of the exact text accepted.
 *
 * @property int $id
 * @property string $user_id
 * @property string $nda_version_id
 * @property int $version
 * @property string $content_sha256
 * @property string|null $signer_name
 * @property Carbon $accepted_at
 * @property string|null $ip
 * @property string|null $user_agent
 * @property string|null $app_version
 * @property string|null $platform
 * @property-read User|null $user
 */
class NdaAcceptance extends Model
{
    public $timestamps = false;

    protected $fillable = ['user_id', 'nda_version_id', 'version', 'content_sha256', 'signer_name', 'accepted_at', 'ip', 'user_agent', 'app_version', 'platform'];

    protected function casts(): array
    {
        return ['version' => 'integer', 'accepted_at' => 'datetime'];
    }

    /** @return BelongsTo<User, $this> */
    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class)->withTrashed();
    }

    /** @return BelongsTo<NdaVersion, $this> */
    public function ndaVersion(): BelongsTo
    {
        return $this->belongsTo(NdaVersion::class);
    }

    /** @return array<string, mixed> */
    public function toApi(): array
    {
        return [
            'id' => $this->id,
            'version' => $this->version,
            'nda_version_id' => $this->nda_version_id,
            'content_sha256' => $this->content_sha256,
            'accepted_at' => $this->accepted_at->toIso8601ZuluString(),
        ];
    }
}
