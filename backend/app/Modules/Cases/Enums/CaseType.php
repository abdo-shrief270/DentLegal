<?php

declare(strict_types=1);

namespace App\Modules\Cases\Enums;

enum CaseType: string
{
    case Complaint = 'complaint';
    case OfficialNotice = 'official_notice';
    case ShariaBoard = 'sharia_board';
    case Preventive = 'preventive';

    /**
     * The response the pipeline drafts: a complaint or an official notice gets the dentist's إفادة (the client's
     * template); a sharia-board case or a preventive consultation keeps the general reply.
     */
    public function responseType(): string
    {
        return match ($this) {
            self::Complaint, self::OfficialNotice => 'statement',
            self::ShariaBoard, self::Preventive => 'general',
        };
    }
}
