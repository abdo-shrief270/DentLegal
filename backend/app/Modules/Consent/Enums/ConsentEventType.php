<?php

declare(strict_types=1);

namespace App\Modules\Consent\Enums;

/**
 * The steps `consent_events` records (DENTAL_CONSENT_PLAN.md §8.6, docs/dental-consent-api.md §9.6). Phase 3 writes
 * `created` and `preview_opened`; customisation (§10) adds `customised`, `customization_reset` and `proposal_submitted`;
 * the signing session (§11) writes `presented` to `sent_back`; finalisation (§12) the rest.
 */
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
    case CustomizationReset = 'customization_reset';
    case ProposalSubmitted = 'proposal_submitted';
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
    case Superseded = 'superseded';
    // Withdrawal, addendum and corrected consent (docs/dental-consent-api.md §12.3): on the parent, with the child's id.
    case WithdrawalCreated = 'withdrawal_created';
    case AddendumCreated = 'addendum_created';
    case CorrectionCreated = 'correction_created';

    // Finalisation, evidence and lifecycle (docs/dental-consent-api.md §12.1, §12.6).
    case SignatureImageDeleted = 'signature_image_deleted';
    case SessionCancelled = 'session_cancelled';

    // Optional witnesses (docs/dental-consent-api.md §11.1).
    case WitnessAdded = 'witness_added';
    case WitnessRemoved = 'witness_removed';
}
