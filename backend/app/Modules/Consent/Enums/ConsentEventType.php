<?php

declare(strict_types=1);

namespace App\Modules\Consent\Enums;

/**
 * The steps `consent_events` records (DENTAL_CONSENT_PLAN.md §8.6, docs/dental-consent-api.md §9.6). Phase 3 writes
 * `created` and `preview_opened`; the signing session (§11) writes `presented` to `sent_back`.
 */
enum ConsentEventType: string
{
    case Created = 'created';
    case PatientSelected = 'patient_selected';
    case OcrCompleted = 'ocr_completed';
    case OcrCorrected = 'ocr_corrected';
    case TemplateSelected = 'template_selected';
    case Customised = 'customised';
    case PreviewOpened = 'preview_opened';
    case Presented = 'presented';
    case ReviewCompleted = 'review_completed';
    case SignatureCaptured = 'signature_captured';
    case ConsentConfirmed = 'consent_confirmed';
    case Declined = 'declined';
    case SentBack = 'sent_back';
    case Finalised = 'finalised';
    case PdfGenerated = 'pdf_generated';
    case PdfDownloaded = 'pdf_downloaded';
    case DocumentRetrieved = 'document_retrieved';
    case Withdrawn = 'withdrawn';
    case AddendumCreated = 'addendum_created';
    case Superseded = 'superseded';
}
