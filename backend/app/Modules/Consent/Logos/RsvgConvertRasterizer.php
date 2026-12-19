<?php

declare(strict_types=1);

namespace App\Modules\Consent\Logos;

use Symfony\Component\Process\Process;
use Throwable;

/**
 * Rasterises with librsvg's `rsvg-convert` (Debian package librsvg2-bin). The SVG goes in on stdin, so there is no
 * base file and librsvg can't resolve any reference outside the document; it never fetches from the network and
 * doesn't run scripts. SvgInspector has already refused external references, so this is the second line.
 */
final class RsvgConvertRasterizer implements SvgRasterizer
{
    private const TIMEOUT_SECONDS = 15;

    public function __construct(private readonly string $binary = 'rsvg-convert') {}

    public function rasterize(string $svg, int $width, int $height): string
    {
        $process = new Process([$this->binary, '--format=png', '--width='.$width, '--height='.$height, '--keep-aspect-ratio']);
        $process->setInput($svg)->setTimeout(self::TIMEOUT_SECONDS);
        try {
            $process->run();
        } catch (Throwable $e) {
            throw new SvgRasterizerUnavailable('rsvg-convert failed to run', previous: $e);
        }
        if (! $process->isSuccessful() || $process->getOutput() === '') {
            throw new SvgRasterizerUnavailable('rsvg-convert exited with '.$process->getExitCode());
        }

        return $process->getOutput();
    }
}
