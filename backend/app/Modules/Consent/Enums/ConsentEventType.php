<?php

declare(strict_types=1);

namespace App\Modules\Consent\Enums;

/** The steps `consent_events` records (DENTAL_CONSENT_PLAN.md §8.6). Phase 3 writes `created` and `preview_opened`; customisation (§10) adds `customised`, `customization_reset` and `proposal_submitted`. */
enum ConsentEventType: string
{
    case Created = 'created';
    case PatientSelected = 'patient_selected';
    case OcrCompleted = 'ocr_completed';
    case OcrCorrected = 'ocr_corrected';
    case TemplateSelected = 'template_selected';
    case Customised = 'customised';
    case CustomizationReset = 'customization_reset';
    case ProposalSubmitted = 'proposal_submitted';
    case PreviewOpened = 'preview_opened';
    case Presented = 'presented';
    case Acknowledged = 'acknowledged';
    case FingerprintCompleted = 'fingerprint_completed';
    case SignatureCompleted = 'signature_completed';
    case Declined = 'declined';
    case Finalised = 'finalised';
    case PdfGenerated = 'pdf_generated';
    case PdfDownloaded = 'pdf_downloaded';
    case DocumentRetrieved = 'document_retrieved';
    case Withdrawn = 'withdrawn';
    case AddendumCreated = 'addendum_created';
    case Superseded = 'superseded';
}
