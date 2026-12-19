<?php

declare(strict_types=1);

namespace App\Modules\Consent\Logos;

/** Turns an SVG that SvgInspector accepted into PNG bytes of the given size. */
interface SvgRasterizer
{
    /** @throws SvgRasterizerUnavailable when the renderer is missing or fails */
    public function rasterize(string $svg, int $width, int $height): string;
}
