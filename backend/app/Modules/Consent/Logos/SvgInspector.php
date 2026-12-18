<?php

declare(strict_types=1);

namespace App\Modules\Consent\Logos;

use DOMDocument;
use DOMElement;

/**
 * Decides whether an uploaded SVG is safe to rasterise, and reads its intrinsic size. Anything that could run code
 * or reach outside the file is refused rather than cleaned: a DOCTYPE or entity, a script, an event handler, an
 * embedded document, animation, and any reference that isn't to the file itself or an inline raster image. The
 * parser never loads a DTD, never expands entities and never touches the network.
 */
final class SvgInspector
{
    private const SVG_NS = 'http://www.w3.org/2000/svg';

    private const XHTML_NS = 'http://www.w3.org/1999/xhtml';

    private const DENIED_ELEMENTS = [
        'script', 'foreignobject', 'iframe', 'embed', 'object', 'audio', 'video', 'canvas', 'handler', 'listener',
        'set', 'animate', 'animatemotion', 'animatetransform', 'animatecolor', 'discard',
    ];

    /** A reference may point inside the file, or be an inline PNG, JPEG, GIF or WebP image. */
    private const SAFE_REFERENCE = '~^(#|data:image/(png|jpeg|gif|webp);base64,)~i';

    /** @return array{width: float, height: float} */
    public function inspect(string $svg): array
    {
        if (preg_match('/<!DOCTYPE|<!ENTITY|<\?xml-stylesheet/i', $svg) === 1) {
            throw LogoInvalid::because(LogoInvalid::SVG_UNSAFE);
        }
        $doc = new DOMDocument;
        $previous = libxml_use_internal_errors(true);
        $loaded = $doc->loadXML($svg, LIBXML_NONET | LIBXML_NOERROR | LIBXML_NOWARNING);
        libxml_clear_errors();
        libxml_use_internal_errors($previous);
        $root = $doc->documentElement;
        if (! $loaded || $root === null || strtolower($root->localName ?? '') !== 'svg' || $root->namespaceURI !== self::SVG_NS) {
            throw LogoInvalid::because(LogoInvalid::UNSUPPORTED_TYPE);
        }
        if ($doc->doctype !== null) {
            throw LogoInvalid::because(LogoInvalid::SVG_UNSAFE);
        }

        foreach ($doc->getElementsByTagName('*') as $element) {
            $this->checkElement($element);
        }

        return $this->size($root);
    }

    private function checkElement(DOMElement $element): void
    {
        $name = strtolower($element->localName ?? '');
        if (in_array($name, self::DENIED_ELEMENTS, true) || $element->namespaceURI === self::XHTML_NS) {
            throw LogoInvalid::because(LogoInvalid::SVG_UNSAFE);
        }
        if ($name === 'style' && ! $this->safeCss($element->textContent)) {
            throw LogoInvalid::because(LogoInvalid::SVG_UNSAFE);
        }
        foreach ($element->attributes ?? [] as $attribute) {
            $attr = strtolower($attribute->localName ?? $attribute->nodeName);
            $value = trim($attribute->value);
            $unsafe = str_starts_with($attr, 'on')
                || ($attr === 'href' && preg_match(self::SAFE_REFERENCE, $value) !== 1)
                || preg_match('/javascript:|vbscript:/i', $value) === 1
                || ! $this->safeCss($value);
            if ($unsafe) {
                throw LogoInvalid::because(LogoInvalid::SVG_UNSAFE);
            }
        }
    }

    /** CSS may only reference the file itself (`url(#id)`) or an inline image, and may not import. */
    private function safeCss(string $css): bool
    {
        if (stripos($css, '@import') !== false) {
            return false;
        }
        preg_match_all('/url\s*\(\s*[\'"]?\s*([^\'")\s]*)/i', $css, $matches);
        foreach ($matches[1] as $target) {
            if (preg_match(self::SAFE_REFERENCE, $target) !== 1) {
                return false;
            }
        }

        return true;
    }

    /** @return array{width: float, height: float} */
    private function size(DOMElement $root): array
    {
        $box = preg_split('/[\s,]+/', trim($root->getAttribute('viewBox')));
        if (is_array($box) && count($box) === 4 && is_numeric($box[2]) && is_numeric($box[3]) && (float) $box[2] > 0 && (float) $box[3] > 0) {
            return ['width' => (float) $box[2], 'height' => (float) $box[3]];
        }
        $width = $this->length($root->getAttribute('width'));
        $height = $this->length($root->getAttribute('height'));
        if ($width === null || $height === null) {
            throw LogoInvalid::because(LogoInvalid::SVG_NO_SIZE);
        }

        return ['width' => $width, 'height' => $height];
    }

    /** "120", "120.5" or "120px"; percentages and font-relative units say nothing about the size. */
    private function length(string $value): ?float
    {
        if (preg_match('/^\s*(\d+(?:\.\d+)?)\s*(px)?\s*$/i', $value, $m) !== 1 || (float) $m[1] <= 0) {
            return null;
        }

        return (float) $m[1];
    }
}
