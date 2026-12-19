<?php

declare(strict_types=1);

namespace App\Modules\Consent\Enums;

/** The steps `consent_events` records (DENTAL_CONSENT_PLAN.md §8.6). Phase 3 writes `created` and `preview_opened`. */
enum ConsentEventType: string
{
    case Created = 'created';
    // Revised brief (docs/dental-consent-api.md §9.2, §9.4): recorded when a consent is created, never with a value.
    case IdentityDocumentChecked = 'identity_document_checked';
    case ExamSheetCaptured = 'exam_sheet_captured';
    case PatientDataConfirmed = 'patient_data_confirmed';
    case ExamSheetLinked = 'exam_sheet_linked';
    case PatientSelected = 'patient_selected';
    case OcrCompleted = 'ocr_completed';
    case OcrCorrected = 'ocr_corrected';
    case TemplateSelected = 'template_selected';
    case Customised = 'customised';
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
