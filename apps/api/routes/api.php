<?php

use App\Modules\Admin\Http\Controllers\AdminAiRunController;
use App\Modules\Admin\Http\Controllers\AdminEvalCandidateController;
use App\Modules\Admin\Http\Controllers\AdminEvalRunController;
use App\Modules\Admin\Http\Controllers\AdminInsightsController;
use App\Modules\Admin\Http\Controllers\AdminKnowledgeController;
use App\Modules\Admin\Http\Controllers\AdminLoadTestController;
use App\Modules\Admin\Http\Controllers\AdminTeamController;
use App\Modules\Admin\Http\Controllers\AdminUserController;
use App\Modules\Ai\Http\Controllers\AdminAiSettingsController;
use App\Modules\Cases\Http\Controllers\CaseController;
use App\Modules\Citations\Http\Controllers\CitationSampleController;
use App\Modules\Consent\Http\Controllers\Admin\AdminCatalogueController;
use App\Modules\Consent\Http\Controllers\Admin\AdminOversightController;
use App\Modules\Consent\Http\Controllers\Admin\AdminProposalController;
use App\Modules\Consent\Http\Controllers\Admin\AdminTemplateController;
use App\Modules\Consent\Http\Controllers\BrandingController;
use App\Modules\Consent\Http\Controllers\ClinicController;
use App\Modules\Consent\Http\Controllers\ConsentController;
use App\Modules\Consent\Http\Controllers\ContextController;
use App\Modules\Consent\Http\Controllers\CustomizationController;
use App\Modules\Consent\Http\Controllers\EntitlementController;
use App\Modules\Consent\Http\Controllers\ExamSheetFileController;
use App\Modules\Consent\Http\Controllers\FinalizationController;
use App\Modules\Consent\Http\Controllers\GrantController;
use App\Modules\Consent\Http\Controllers\LibraryController;
use App\Modules\Consent\Http\Controllers\LinkedConsentController;
use App\Modules\Consent\Http\Controllers\MemberController;
use App\Modules\Consent\Http\Controllers\OcrJobController;
use App\Modules\Consent\Http\Controllers\PasswordCheckController;
use App\Modules\Consent\Http\Controllers\PatientController;
use App\Modules\Consent\Http\Controllers\SigningController;
use App\Modules\Consent\Http\Controllers\StaffActivationController;
use App\Modules\Consultations\Http\Controllers\ConsultationController;
use App\Modules\Credits\Http\Controllers\AdminAddonPackController;
use App\Modules\Credits\Http\Controllers\AdminDentistController;
use App\Modules\Credits\Http\Controllers\CreditController;
use App\Modules\Documents\Http\Controllers\DocumentController;
use App\Modules\Documents\Http\Controllers\DocumentViewController;
use App\Modules\Feedback\Http\Controllers\AdminFeedbackController;
use App\Modules\Feedback\Http\Controllers\AdminStatsController;
use App\Modules\Feedback\Http\Controllers\DentistFeedbackController;
use App\Modules\Identity\Enums\AdminPermission;
use App\Modules\Identity\Http\Controllers\MeController;
use App\Modules\Identity\Http\Controllers\OtpController;
use App\Modules\Identity\Http\Controllers\PasswordAuthController;
use App\Modules\Knowledge\Http\Controllers\ChunkController;
use App\Modules\Nda\Http\Controllers\AdminNdaController;
use App\Modules\Nda\Http\Controllers\NdaController;
use App\Modules\Partner\Http\Controllers\DoctorListController;
use App\Modules\Partner\Http\Controllers\DoctorSignInController;
use App\Modules\Pipeline\Http\Controllers\AnalysisController;
use App\Modules\Pipeline\Http\Controllers\DraftController;
use App\Modules\Review\Http\Controllers\ReviewController;
use App\Modules\Security\Http\Controllers\AdminSecurityController;
use App\Modules\Security\Http\Controllers\DeepHealthController;
use Illuminate\Support\Facades\Route;

/*
| /api/v1 — PROJECT1_PLAN.md §4.2. Mobile routes require X-App-Version; dentist routes require a token with the
| `dentist` ability and the dentist role. Lawyer and admin routes use the dashboard cookie session + two-factor.
*/

Route::prefix('v1')->middleware('app.version')->group(function (): void {
    // Password sign-in and activation codes (no SMS or email provider). The OTP routes answer 404 unless AUTH_OTP=true.
    Route::post('auth/login', [PasswordAuthController::class, 'login'])->middleware('throttle:otp')->name('auth.login');
    Route::post('auth/activate', [PasswordAuthController::class, 'activate'])->middleware('throttle:otp')->name('auth.activate');
    Route::post('auth/otp/request', [OtpController::class, 'request'])->middleware('throttle:otp')->name('auth.otp.request');
    Route::post('auth/otp/verify', [OtpController::class, 'verify'])->middleware('throttle:otp')->name('auth.otp.verify');

    Route::middleware(['auth:sanctum', 'abilities:dentist', 'role:dentist', 'throttle:api'])->group(function (): void {
        Route::post('auth/logout', [MeController::class, 'logout'])->name('auth.logout');

        Route::get('me', [MeController::class, 'show'])->name('me.show');
        Route::put('me/profile', [MeController::class, 'updateProfile'])->name('me.profile');
        Route::post('me/consents', [MeController::class, 'consents'])->name('me.consents');
        Route::put('me/devices/current', [MeController::class, 'updateDevice'])->name('me.device');
        Route::delete('me', [MeController::class, 'destroy'])->name('me.destroy');
        // «اتفاقية عدم الإفصاح»: readable and acceptable while the gate below holds everything else back.
        Route::get('nda', [NdaController::class, 'show'])->name('nda.show');
        Route::post('nda/accept', [NdaController::class, 'accept'])->name('nda.accept');
    });

    // Dentist features: 403 `nda_required` while a published NDA waits for the dentist's acceptance (none published:
    // no effect).
    Route::middleware(['auth:sanctum', 'abilities:dentist', 'role:dentist', 'throttle:api', 'nda'])->group(function (): void {
        Route::get('me/credits', [CreditController::class, 'show'])->name('me.credits');
        Route::get('me/credits/history', [CreditController::class, 'history'])->name('me.credits.history');

        Route::get('consultations/suggested-questions', [ConsultationController::class, 'suggestedQuestions'])->name('consultations.suggested');
        Route::get('consultations', [ConsultationController::class, 'index'])->name('consultations.index');
        Route::post('consultations', [ConsultationController::class, 'store'])->name('consultations.store');
        Route::get('consultations/{consultation}', [ConsultationController::class, 'show'])->name('consultations.show');
        Route::post('consultations/{consultation}/messages', [ConsultationController::class, 'ask'])->name('consultations.ask');
        // The app polls this every 0.4 s while an answer is being written, so it has its own, higher limit.
        Route::get('consultation-messages/{message}', [ConsultationController::class, 'message'])
            ->withoutMiddleware('throttle:api')->middleware('throttle:answer-poll')->name('consultations.message');

        Route::get('cases', [CaseController::class, 'index'])->name('cases.index');
        Route::post('cases', [CaseController::class, 'store'])->name('cases.store');
        Route::get('cases/{case}', [CaseController::class, 'show'])->name('cases.show');
        Route::post('cases/{case}/stages', [CaseController::class, 'addStage'])->name('cases.stages.store');
        Route::put('cases/{case}/outcome', [CaseController::class, 'outcome'])->name('cases.outcome');
        Route::post('cases/{case}/documents', [DocumentController::class, 'store'])->middleware('throttle:uploads')->name('documents.store');
        Route::delete('cases/{case}/documents/{document}', [DocumentController::class, 'destroy'])->name('documents.destroy');
        Route::get('documents/{document}/view-url', [DocumentViewController::class, 'forDentist'])->whereUuid('document')->name('documents.view-url');
        Route::post('cases/{case}/analysis', [AnalysisController::class, 'start'])->name('analysis.start');
        Route::get('cases/{case}/analysis/status', [AnalysisController::class, 'status'])->name('analysis.status');
        Route::get('cases/{case}/analysis', [AnalysisController::class, 'show'])->name('analysis.show');
        Route::get('cases/{case}/draft', [DraftController::class, 'show'])->name('draft.show');
        Route::post('cases/{case}/draft/gaps', [DraftController::class, 'fillGaps'])->name('draft.gaps');
        Route::get('cases/{case}/questions', [ConsultationController::class, 'caseThread'])->name('cases.questions');
        Route::post('cases/{case}/questions', [ConsultationController::class, 'askAboutCase'])->name('cases.questions.ask');
        Route::post('cases/{case}/submit-review', [DraftController::class, 'submitReview'])->name('draft.submit');

        Route::post('ratings', [DentistFeedbackController::class, 'rate'])->name('ratings.store');
        Route::post('feedback', [DentistFeedbackController::class, 'feedback'])->middleware('throttle:uploads')->name('feedback.store');

        Route::get('knowledge/chunks/{chunk}', [ChunkController::class, 'show'])->whereNumber('chunk')->name('knowledge.chunks.show');
    });

    // Dental Consent (DENTAL_CONSENT_PLAN.md §5): doctors and clinic employees. `dc.scope` resolves the acting doctor
    // and clinic; routes that create, customise, sign or finalise add `dc.entitled`, read routes never do.
    Route::prefix('dc')->middleware(['dc.here', 'auth:sanctum', 'ability:dentist,clinic_staff', 'role:dentist|clinic_staff', 'throttle:api'])->group(function (): void {
        Route::middleware('dc.scope')->group(function (): void {
            Route::get('entitlement', [EntitlementController::class, 'show'])->name('dc.entitlement');
        });

        // Not about one doctor's work: no X-Clinic-Id / X-Doctor-Id. Clinic routes take the clinic from the URL and
        // check the caller's membership there (ClinicAccess).
        Route::middleware('dc.scope:none')->group(function (): void {
            Route::get('me/context', [ContextController::class, 'show'])->name('dc.me.context');
            // Sign-out for both apps' tokens: `/auth/logout` stays dentist-only, so clinic employees sign out here.
            Route::post('auth/logout', [MeController::class, 'logout'])->name('dc.auth.logout');
            // The signed-in account for either app's token (`/me` stays dentist-only), used to restore a session.
            Route::get('me', [MeController::class, 'show'])->name('dc.me.show');
            // The staff app lock's password fallback (§12.1); five wrong passwords a minute per user.
            Route::post('me/verify-password', PasswordCheckController::class)->name('dc.me.verify-password');

            Route::get('clinics', [ClinicController::class, 'index'])->name('dc.clinics.index');
            Route::post('clinics', [ClinicController::class, 'store'])->middleware('dc.entitled')->name('dc.clinics.store');
            Route::get('clinics/{clinic}', [ClinicController::class, 'show'])->name('dc.clinics.show');
            Route::patch('clinics/{clinic}', [ClinicController::class, 'update'])->name('dc.clinics.update');

            Route::get('clinics/{clinic}/members', [MemberController::class, 'index'])->name('dc.members.index');
            Route::post('clinics/{clinic}/members', [MemberController::class, 'store'])->name('dc.members.store');
            Route::patch('clinics/{clinic}/members/{member}', [MemberController::class, 'update'])->name('dc.members.update');
            Route::delete('clinics/{clinic}/members/{member}', [MemberController::class, 'destroy'])->name('dc.members.destroy');
            Route::post('clinics/{clinic}/members/{member}/access-code', [MemberController::class, 'accessCode'])->name('dc.members.access-code');

            Route::get('clinics/{clinic}/grants', [GrantController::class, 'index'])->name('dc.grants.index');
            Route::put('clinics/{clinic}/grants', [GrantController::class, 'put'])->name('dc.grants.put');

            Route::get('clinics/{clinic}/branding', [BrandingController::class, 'show'])->name('dc.branding.show');
            Route::patch('clinics/{clinic}/branding', [BrandingController::class, 'update'])->name('dc.branding.update');
            Route::post('clinics/{clinic}/branding/logo', [BrandingController::class, 'upload'])->middleware('throttle:uploads')->name('dc.branding.logo');
        });
    });

    // Dental Consent patients (docs/dental-consent-api.md §4): always one doctor in one clinic (`dc.scope:clinic`).
    Route::prefix('dc/patients')->middleware(['dc.here', 'auth:sanctum', 'ability:dentist,clinic_staff', 'role:dentist|clinic_staff', 'throttle:api', 'dc.scope:clinic'])->group(function (): void {
        Route::post('match', [PatientController::class, 'match'])->name('dc.patients.match');
        Route::get('search', [PatientController::class, 'search'])->name('dc.patients.search');
        Route::post('/', [PatientController::class, 'store'])->middleware('dc.entitled')->name('dc.patients.store');
        Route::get('{patient}', [PatientController::class, 'show'])->whereUuid('patient')->name('dc.patients.show');
        Route::get('{patient}/exam-sheets', [PatientController::class, 'examSheets'])->whereUuid('patient')->name('dc.patients.exam-sheets');
        Route::get('{patient}/consents', [ConsentController::class, 'forPatient'])->whereUuid('patient')->name('dc.patients.consents');
    });
    // Dental Consent records, composer and preview (docs/dental-consent-api.md §8): one doctor in one clinic.
    // `{consent}` is a plain id looked up through ConsentDirectory, never route-model bound.
    Route::prefix('dc/consents')->middleware(['dc.here', 'auth:sanctum', 'ability:dentist,clinic_staff', 'role:dentist|clinic_staff', 'throttle:api', 'dc.scope:clinic'])->group(function (): void {
        Route::get('/', [ConsentController::class, 'index'])->name('dc.consents.index');
        Route::post('/', [ConsentController::class, 'store'])->middleware('dc.entitled')->name('dc.consents.store');
        Route::get('{consent}', [ConsentController::class, 'show'])->whereUuid('consent')->name('dc.consents.show');
        Route::post('{consent}/preview', [ConsentController::class, 'preview'])->whereUuid('consent')->name('dc.consents.preview');
        // The patient signing session (§11).
        Route::post('{consent}/present', [SigningController::class, 'present'])->whereUuid('consent')->name('dc.consents.present');
        Route::post('{consent}/review-complete', [SigningController::class, 'reviewComplete'])->whereUuid('consent')->name('dc.consents.review-complete');
        Route::post('{consent}/signature', [SigningController::class, 'signature'])->whereUuid('consent')->middleware('throttle:uploads')->name('dc.consents.signature');
        Route::post('{consent}/confirm', [SigningController::class, 'confirm'])->whereUuid('consent')->name('dc.consents.confirm');
        Route::post('{consent}/decline', [SigningController::class, 'decline'])->whereUuid('consent')->name('dc.consents.decline');
        Route::post('{consent}/send-back', [SigningController::class, 'sendBack'])->whereUuid('consent')->name('dc.consents.send-back');
        Route::get('{consent}/signing-evidence', [SigningController::class, 'evidence'])->whereUuid('consent')->name('dc.consents.signing-evidence');
        Route::post('{consent}/cancel-session', [SigningController::class, 'cancelSession'])->whereUuid('consent')->name('dc.consents.cancel-session');
        // Optional witnesses (§11.1), between the confirmation and the finalisation.
        Route::post('{consent}/witnesses', [SigningController::class, 'addWitness'])->whereUuid('consent')->middleware('throttle:uploads')->name('dc.consents.witnesses.store');
        Route::delete('{consent}/witnesses/{witness}', [SigningController::class, 'removeWitness'])->whereUuid(['consent', 'witness'])->name('dc.consents.witnesses.destroy');
        // Finalisation and evidence (§12.1).
        Route::post('{consent}/finalize', [FinalizationController::class, 'finalize'])->whereUuid('consent')->middleware('dc.entitled')->name('dc.consents.finalize');
        Route::get('{consent}/document', [FinalizationController::class, 'document'])->whereUuid('consent')->name('dc.consents.document');
        Route::get('{consent}/files', [FinalizationController::class, 'files'])->whereUuid('consent')->name('dc.consents.files');
        Route::get('{consent}/verification', [FinalizationController::class, 'verification'])->whereUuid('consent')->name('dc.consents.verification');
        // Customisation (docs/dental-consent-api.md §10): writing a revision needs `dc.entitled`, reading does not.
        Route::get('{consent}/customizations', [CustomizationController::class, 'index'])->whereUuid('consent')->name('dc.consents.customizations.index');
        Route::post('{consent}/customizations', [CustomizationController::class, 'store'])->whereUuid('consent')->middleware('dc.entitled')->name('dc.consents.customizations.store');
        Route::get('{consent}/customizations/diff', [CustomizationController::class, 'diff'])->whereUuid('consent')->name('dc.consents.customizations.diff');
        Route::post('{consent}/customizations/reset', [CustomizationController::class, 'reset'])->whereUuid('consent')->middleware('dc.entitled')->name('dc.consents.customizations.reset');
        Route::post('{consent}/customizations/submit-for-review', [CustomizationController::class, 'submitForReview'])->whereUuid('consent')->name('dc.consents.customizations.submit');
        // Withdrawal, addendum and corrected consent (docs/dental-consent-api.md §12.3): each creates a record.
        Route::post('{consent}/withdrawal', [LinkedConsentController::class, 'withdrawal'])->whereUuid('consent')->middleware('dc.entitled')->name('dc.consents.withdrawal');
        Route::post('{consent}/addendum', [LinkedConsentController::class, 'addendum'])->whereUuid('consent')->middleware('dc.entitled')->name('dc.consents.addendum');
        Route::post('{consent}/correction', [LinkedConsentController::class, 'correction'])->whereUuid('consent')->middleware('dc.entitled')->name('dc.consents.correction');
    });
    // A clinic employee's first sign-in with the clinic's access code; throttled like /auth/activate.
    Route::post('dc/staff/activate', StaffActivationController::class)->middleware(['dc.here', 'throttle:otp'])->name('dc.staff.activate');
    // Dental Consent template library, read-only (docs/dental-consent-api.md §5): no `dc.entitled`.
    Route::prefix('dc')->middleware(['dc.here', 'auth:sanctum', 'ability:dentist,clinic_staff', 'role:dentist|clinic_staff', 'throttle:api', 'dc.scope'])->group(function (): void {
        Route::get('specialties', [LibraryController::class, 'specialties'])->name('dc.specialties.index');
        Route::get('procedures', [LibraryController::class, 'procedures'])->name('dc.procedures.index');
        Route::get('templates', [LibraryController::class, 'templates'])->name('dc.templates.index');
        Route::get('templates/{template}', [LibraryController::class, 'show'])->whereUuid('template')->name('dc.templates.show');
        Route::get('templates/{template}/versions', [LibraryController::class, 'versions'])->whereUuid('template')->name('dc.templates.versions');
    });
});

// A clinic logo behind a 5-minute signed link (issued with every Clinic and Logo in /dc).
Route::get('v1/dc/logos/{logo}/file', [BrandingController::class, 'file'])->whereUuid('logo')
    ->middleware(['dc.here', 'signed', 'throttle:api'])->name('dc.logos.file');

// A temporary signature behind a 5-minute signed link bound to the viewer (issued by signing-evidence, §11).
Route::get('v1/dc/signatures/{file}/file', [SigningController::class, 'file'])->whereUuid('file')
    ->middleware(['dc.here', 'signed', 'throttle:api'])->name('dc.signatures.file');
// A consent's stored file (final PDF, JSON export, logo snapshot, examination sheet) behind a 5-minute signed link
// bound to the viewer (issued, recorded and audited by /dc/consents/{consent}/files and /document, §12.1).
Route::get('v1/dc/consent-files/{file}/file', [FinalizationController::class, 'file'])->whereUuid('file')
    ->middleware(['dc.here', 'signed', 'throttle:api'])->name('dc.consent-files.file');
// A confirmed examination sheet behind a 5-minute signed link (issued and audited by /dc/patients/{patient}/exam-sheets).
Route::get('v1/dc/exam-sheets/{file}/file', ExamSheetFileController::class)->whereUuid('file')
    ->middleware(['dc.here', 'signed', 'throttle:api'])->name('dc.exam-sheets.file');

// Dental Consent examination-sheet OCR (docs/dental-consent-api.md §7): one doctor in one clinic (`dc.scope:clinic`);
// employees need `patients.manage` (checked in the controller). Uploads are throttled like other uploads.
Route::prefix('v1/dc/ocr/jobs')->middleware(['dc.here', 'app.version', 'auth:sanctum', 'ability:dentist,clinic_staff', 'role:dentist|clinic_staff', 'throttle:api', 'dc.scope:clinic'])->group(function (): void {
    Route::post('/', [OcrJobController::class, 'store'])->middleware(['dc.entitled', 'throttle:uploads'])->name('dc.ocr.jobs.store');
    Route::get('{job}', [OcrJobController::class, 'show'])->whereUuid('job')->name('dc.ocr.jobs.show');
    Route::post('{job}/confirm', [OcrJobController::class, 'confirm'])->whereUuid('job')->name('dc.ocr.jobs.confirm');
});

// The original file behind a 5-minute signed link (issued by the view-url routes above and below).
Route::get('v1/documents/{document}/file', [DocumentViewController::class, 'file'])->whereUuid('document')
    ->middleware(['signed', 'throttle:uploads'])->name('documents.file');

// Lawyer: dashboard cookie session (no X-App-Version) with two-factor checked in this session.
Route::prefix('v1/lawyer')->middleware(['auth:sanctum', 'two_factor', 'role:lawyer', 'throttle:dashboard'])->group(function (): void {
    Route::get('reviews', [ReviewController::class, 'index'])->name('lawyer.reviews.index');
    Route::get('reviews/counts', [ReviewController::class, 'counts'])->name('lawyer.reviews.counts');
    Route::get('reviews/{draft}', [ReviewController::class, 'show'])->name('lawyer.reviews.show');
    Route::post('reviews/{draft}/claim', [ReviewController::class, 'claim'])->name('lawyer.reviews.claim');
    Route::post('reviews/{draft}/versions', [ReviewController::class, 'saveVersion'])->name('lawyer.reviews.versions');
    Route::post('reviews/{draft}/notes', [ReviewController::class, 'addNote'])->name('lawyer.reviews.notes');
    Route::post('reviews/{draft}/approve', [ReviewController::class, 'approve'])->name('lawyer.reviews.approve');
    Route::get('citation-samples', [CitationSampleController::class, 'index'])->name('lawyer.citations.index');
    Route::post('citation-samples/{citation}/verdict', [CitationSampleController::class, 'verdict'])->whereNumber('citation')->name('lawyer.citations.verdict');
    Route::get('documents/{document}/view-url', [DocumentViewController::class, 'forLawyer'])->whereUuid('document')->name('lawyer.documents.view-url');
});

// Admin: dashboard cookie session with two-factor checked in this session. Every admin role has `admin.access`;
// each route also requires the permission of its area (AdminPermission, docs/admin-guide-ar.md «المشرفون والصلاحيات»).
Route::prefix('v1/admin')->middleware(['auth:sanctum', 'two_factor', AdminPermission::Access->middleware(), 'throttle:dashboard'])->group(function (): void {
    Route::get('dentists', [AdminUserController::class, 'dentists'])->name('admin.dentists.index')->middleware(AdminPermission::AccountsView->middleware());
    Route::post('dentists', [AdminUserController::class, 'inviteDentist'])->name('admin.dentists.invite')->middleware(AdminPermission::AccountsManage->middleware());
    Route::get('lawyers', [AdminUserController::class, 'lawyers'])->name('admin.lawyers.index')->middleware(AdminPermission::AccountsView->middleware());
    Route::post('lawyers', [AdminUserController::class, 'inviteLawyer'])->name('admin.lawyers.invite')->middleware(AdminPermission::AccountsManage->middleware());
    Route::get('dentists/{id}', [AdminDentistController::class, 'show'])->whereUuid('id')->name('admin.dentists.show')->middleware(AdminPermission::AccountsView->middleware());
    Route::patch('dentists/{id}', [AdminDentistController::class, 'update'])->whereUuid('id')->name('admin.dentists.update')->middleware(AdminPermission::AccountsManage->middleware());
    Route::put('dentists/{id}/credits/allowance', [AdminDentistController::class, 'setAllowance'])->whereUuid('id')->name('admin.dentists.allowance')->middleware(AdminPermission::CreditsManage->middleware());
    Route::post('dentists/{id}/credits/addons', [AdminDentistController::class, 'grantAddon'])->whereUuid('id')->name('admin.dentists.addons')->middleware(AdminPermission::CreditsManage->middleware());
    Route::get('dentists/{id}/credits/history', [AdminDentistController::class, 'history'])->whereUuid('id')->name('admin.dentists.credits')->middleware(AdminPermission::CreditsView->middleware());
    Route::get('addon-packs', [AdminAddonPackController::class, 'index'])->name('admin.packs.index')->middleware(AdminPermission::CreditsView->middleware());
    Route::post('addon-packs', [AdminAddonPackController::class, 'store'])->name('admin.packs.store')->middleware(AdminPermission::CreditsManage->middleware());
    Route::patch('addon-packs/{pack}', [AdminAddonPackController::class, 'update'])->whereUuid('pack')->name('admin.packs.update')->middleware(AdminPermission::CreditsManage->middleware());
    Route::post('users/{id}/resend-invite', [AdminUserController::class, 'resendInvite'])->whereUuid('id')->name('admin.users.resend')->middleware(AdminPermission::AccountsManage->middleware());
    Route::post('users/{user}/activate', [AdminUserController::class, 'activate'])->whereUuid('user')->name('admin.users.activate')->middleware(AdminPermission::AccountsManage->middleware());
    Route::post('users/{user}/access-code', [AdminUserController::class, 'accessCode'])->whereUuid('user')->name('admin.users.access-code')->middleware(AdminPermission::AccountsManage->middleware());
    Route::post('users/{user}/deactivate', [AdminUserController::class, 'deactivate'])->whereUuid('user')->name('admin.users.deactivate')->middleware(AdminPermission::AccountsManage->middleware());

    Route::get('ratings', [AdminFeedbackController::class, 'ratings'])->name('admin.ratings')->middleware(AdminPermission::FeedbackView->middleware());
    Route::get('feedback', [AdminFeedbackController::class, 'feedback'])->name('admin.feedback')->middleware(AdminPermission::FeedbackView->middleware());
    Route::patch('feedback/{id}', [AdminFeedbackController::class, 'setStatus'])->whereUuid('id')->name('admin.feedback.status')->middleware(AdminPermission::FeedbackManage->middleware());
    Route::get('stats/overview', [AdminStatsController::class, 'overview'])->name('admin.stats');
    Route::get('ai-runs', [AdminAiRunController::class, 'index'])->name('admin.ai-runs')->middleware(AdminPermission::AiLogView->middleware());
    Route::get('ai-settings', [AdminAiSettingsController::class, 'index'])->name('admin.ai-settings')->middleware(AdminPermission::SettingsManage->middleware());
    Route::put('ai-settings/{use}', [AdminAiSettingsController::class, 'update'])->where('use', '[a-z_]+')->name('admin.ai-settings.update')->middleware(AdminPermission::SettingsManage->middleware());
    Route::get('ai-costs', [AdminInsightsController::class, 'costs'])->name('admin.ai-costs')->middleware(AdminPermission::AiSpendView->middleware());
    Route::get('ai-spend-limit', [AdminInsightsController::class, 'spendLimit'])->name('admin.ai-spend-limit')->middleware(AdminPermission::AiSpendView->middleware());
    Route::put('ai-spend-limit', [AdminInsightsController::class, 'updateSpendLimit'])->name('admin.ai-spend-limit.update')->middleware(AdminPermission::AiSpendManage->middleware());
    Route::get('stats/review-times', [AdminInsightsController::class, 'reviewTimes'])->name('admin.stats.review-times')->middleware(AdminPermission::FeedbackView->middleware());
    Route::get('eval-candidates', [AdminEvalCandidateController::class, 'index'])->name('admin.eval-candidates')->middleware(AdminPermission::SettingsManage->middleware());
    Route::post('eval-candidates', [AdminEvalCandidateController::class, 'store'])->name('admin.eval-candidates.store')->middleware(AdminPermission::SettingsManage->middleware());
    Route::get('eval-candidates/export', [AdminEvalCandidateController::class, 'export'])->name('admin.eval-candidates.export')->middleware(AdminPermission::SettingsManage->middleware());
    Route::delete('eval-candidates/{id}', [AdminEvalCandidateController::class, 'destroy'])->whereUuid('id')->name('admin.eval-candidates.destroy')->middleware(AdminPermission::SettingsManage->middleware());
    Route::get('evals', [AdminEvalRunController::class, 'index'])->name('admin.evals.index')->middleware(AdminPermission::SettingsManage->middleware());
    Route::get('evals/estimate', [AdminEvalRunController::class, 'estimate'])->name('admin.evals.estimate')->middleware(AdminPermission::SettingsManage->middleware());
    Route::get('evals/compare', [AdminEvalRunController::class, 'compare'])->name('admin.evals.compare')->middleware(AdminPermission::SettingsManage->middleware());
    Route::post('evals', [AdminEvalRunController::class, 'store'])->name('admin.evals.store')->middleware(AdminPermission::SettingsManage->middleware());
    Route::get('evals/compare-many', [AdminEvalRunController::class, 'compareMany'])->name('admin.evals.compare-many')->middleware(AdminPermission::SettingsManage->middleware());
    Route::post('evals/batches', [AdminEvalRunController::class, 'storeBatch'])->name('admin.evals.batches.store')->middleware(AdminPermission::SettingsManage->middleware());
    Route::post('evals/batches/{batch}/cancel', [AdminEvalRunController::class, 'cancelBatch'])->whereUuid('batch')->name('admin.evals.batches.cancel')->middleware(AdminPermission::SettingsManage->middleware());
    Route::get('evals/{id}', [AdminEvalRunController::class, 'show'])->whereUuid('id')->name('admin.evals.show')->middleware(AdminPermission::SettingsManage->middleware());
    Route::get('load-tests', [AdminLoadTestController::class, 'index'])->name('admin.load-tests.index')->middleware(AdminPermission::SettingsManage->middleware());
    Route::post('load-tests', [AdminLoadTestController::class, 'store'])->name('admin.load-tests.store')->middleware(AdminPermission::SettingsManage->middleware());
    Route::get('load-tests/{id}', [AdminLoadTestController::class, 'show'])->whereUuid('id')->name('admin.load-tests.show')->middleware(AdminPermission::SettingsManage->middleware());

    Route::get('knowledge/sources', [AdminKnowledgeController::class, 'sources'])->name('admin.knowledge.sources')->middleware(AdminPermission::KnowledgeManage->middleware());
    Route::post('knowledge/sources/{source}/versions', [AdminKnowledgeController::class, 'upload'])->where('source', 'new|[0-9a-fA-F-]{36}')->name('admin.knowledge.upload')->middleware(AdminPermission::KnowledgeManage->middleware());
    Route::get('knowledge/versions/{version}', [AdminKnowledgeController::class, 'version'])->whereUuid('version')->name('admin.knowledge.version')->middleware(AdminPermission::KnowledgeManage->middleware());
    Route::get('knowledge/versions/{version}/chunks', [AdminKnowledgeController::class, 'chunks'])->whereUuid('version')->name('admin.knowledge.chunks')->middleware(AdminPermission::KnowledgeManage->middleware());
    Route::post('knowledge/versions/{version}/publish', [AdminKnowledgeController::class, 'publish'])->whereUuid('version')->name('admin.knowledge.publish')->middleware(AdminPermission::KnowledgeManage->middleware());
    Route::post('knowledge/versions/{version}/archive', [AdminKnowledgeController::class, 'archive'])->whereUuid('version')->name('admin.knowledge.archive')->middleware(AdminPermission::KnowledgeManage->middleware());
    Route::post('knowledge/versions/{version}/reindex', [AdminKnowledgeController::class, 'reindex'])->whereUuid('version')->name('admin.knowledge.reindex')->middleware(AdminPermission::KnowledgeManage->middleware());
    Route::delete('knowledge/versions/{version}', [AdminKnowledgeController::class, 'destroy'])->whereUuid('version')->name('admin.knowledge.destroy')->middleware(AdminPermission::KnowledgeManage->middleware());

    // «المشرفون والصلاحيات» (docs/admin-guide-ar.md): admin accounts and roles, super admins only.
    Route::get('team', [AdminTeamController::class, 'index'])->name('admin.team.index')->middleware(AdminPermission::TeamManage->middleware());
    Route::post('team/invitations', [AdminTeamController::class, 'invite'])->name('admin.team.invite')->middleware(AdminPermission::TeamManage->middleware());
    Route::post('team/invitations/{id}/resend', [AdminTeamController::class, 'resendInvite'])->whereUuid('id')->name('admin.team.resend')->middleware(AdminPermission::TeamManage->middleware());
    Route::post('team/invitations/{id}/revoke', [AdminTeamController::class, 'revokeInvite'])->whereUuid('id')->name('admin.team.revoke')->middleware(AdminPermission::TeamManage->middleware());
    Route::patch('team/{user}/role', [AdminTeamController::class, 'changeRole'])->whereUuid('user')->name('admin.team.role')->middleware(AdminPermission::TeamManage->middleware());
    Route::post('team/{user}/disable', [AdminTeamController::class, 'disable'])->whereUuid('user')->name('admin.team.disable')->middleware(AdminPermission::TeamManage->middleware());
    Route::post('team/{user}/enable', [AdminTeamController::class, 'enable'])->whereUuid('user')->name('admin.team.enable')->middleware(AdminPermission::TeamManage->middleware());

    // «اتفاقية عدم الإفصاح» (docs/nda-api.md): one draft at a time; publishing makes every dentist accept again.
    Route::get('nda/versions', [AdminNdaController::class, 'index'])->name('admin.nda.index')->middleware(AdminPermission::NdaManage->middleware());
    Route::post('nda/versions', [AdminNdaController::class, 'store'])->name('admin.nda.store')->middleware(AdminPermission::NdaManage->middleware());
    Route::patch('nda/versions/{ndaVersion}', [AdminNdaController::class, 'update'])->whereUuid('ndaVersion')->name('admin.nda.update')->middleware(AdminPermission::NdaManage->middleware());
    Route::delete('nda/versions/{ndaVersion}', [AdminNdaController::class, 'destroy'])->whereUuid('ndaVersion')->name('admin.nda.destroy')->middleware(AdminPermission::NdaManage->middleware());
    Route::post('nda/versions/{ndaVersion}/publish', [AdminNdaController::class, 'publish'])->whereUuid('ndaVersion')->name('admin.nda.publish')->middleware(AdminPermission::NdaManage->middleware());
    Route::get('nda/acceptances', [AdminNdaController::class, 'acceptances'])->name('admin.nda.acceptances')->middleware(AdminPermission::NdaManage->middleware());
});

// Admin: the Dental Consent template library (docs/dental-consent-api.md §6), same protection as the admin routes above.
Route::prefix('v1/admin/dc')->middleware(['dc.here', 'auth:sanctum', 'two_factor', AdminPermission::Access->middleware(), 'throttle:dashboard'])->group(function (): void {
    Route::get('specialties', [AdminCatalogueController::class, 'specialties'])->name('admin.dc.specialties.index')->middleware(AdminPermission::ConsentLibraryManage->middleware());
    Route::post('specialties', [AdminCatalogueController::class, 'storeSpecialty'])->name('admin.dc.specialties.store')->middleware(AdminPermission::ConsentLibraryManage->middleware());
    Route::patch('specialties/{specialty}', [AdminCatalogueController::class, 'updateSpecialty'])->whereUuid('specialty')->name('admin.dc.specialties.update')->middleware(AdminPermission::ConsentLibraryManage->middleware());
    Route::get('procedures', [AdminCatalogueController::class, 'procedures'])->name('admin.dc.procedures.index')->middleware(AdminPermission::ConsentLibraryManage->middleware());
    Route::post('procedures', [AdminCatalogueController::class, 'storeProcedure'])->name('admin.dc.procedures.store')->middleware(AdminPermission::ConsentLibraryManage->middleware());
    Route::patch('procedures/{procedure}', [AdminCatalogueController::class, 'updateProcedure'])->whereUuid('procedure')->name('admin.dc.procedures.update')->middleware(AdminPermission::ConsentLibraryManage->middleware());

    Route::get('templates', [AdminTemplateController::class, 'index'])->name('admin.dc.templates.index')->middleware(AdminPermission::ConsentLibraryManage->middleware());
    Route::post('templates', [AdminTemplateController::class, 'store'])->name('admin.dc.templates.store')->middleware(AdminPermission::ConsentLibraryManage->middleware());
    Route::get('templates/{template}', [AdminTemplateController::class, 'show'])->whereUuid('template')->name('admin.dc.templates.show')->middleware(AdminPermission::ConsentLibraryManage->middleware());
    Route::patch('templates/{template}', [AdminTemplateController::class, 'update'])->whereUuid('template')->name('admin.dc.templates.update')->middleware(AdminPermission::ConsentLibraryManage->middleware());
    Route::post('templates/{template}/retire', [AdminTemplateController::class, 'retire'])->whereUuid('template')->name('admin.dc.templates.retire')->middleware(AdminPermission::ConsentLibraryManage->middleware());
    Route::post('templates/{template}/versions', [AdminTemplateController::class, 'newVersion'])->whereUuid('template')->name('admin.dc.templates.versions.store')->middleware(AdminPermission::ConsentLibraryManage->middleware());
    Route::get('proposals', [AdminProposalController::class, 'index'])->name('admin.dc.proposals.index')->middleware(AdminPermission::ConsentLibraryManage->middleware());
    Route::get('proposals/{proposal}', [AdminProposalController::class, 'show'])->whereUuid('proposal')->name('admin.dc.proposals.show')->middleware(AdminPermission::ConsentLibraryManage->middleware());
    Route::post('proposals/{proposal}/accept', [AdminProposalController::class, 'accept'])->whereUuid('proposal')->name('admin.dc.proposals.accept')->middleware(AdminPermission::ConsentLibraryManage->middleware());
    Route::post('proposals/{proposal}/reject', [AdminProposalController::class, 'reject'])->whereUuid('proposal')->name('admin.dc.proposals.reject')->middleware(AdminPermission::ConsentLibraryManage->middleware());
    Route::get('versions/{templateVersion}', [AdminTemplateController::class, 'showVersion'])->whereUuid('templateVersion')->name('admin.dc.versions.show')->middleware(AdminPermission::ConsentLibraryManage->middleware());
    Route::put('versions/{templateVersion}/sections', [AdminTemplateController::class, 'replaceSections'])->whereUuid('templateVersion')->name('admin.dc.versions.sections')->middleware(AdminPermission::ConsentLibraryManage->middleware());
    Route::post('versions/{templateVersion}/publish', [AdminTemplateController::class, 'publish'])->whereUuid('templateVersion')->name('admin.dc.versions.publish')->middleware(AdminPermission::ConsentLibraryManage->middleware());
    Route::post('import', [AdminTemplateController::class, 'import'])->middleware('throttle:uploads')->name('admin.dc.import')->middleware(AdminPermission::ConsentLibraryManage->middleware());
});

// Admin: Dental Consent oversight (docs/dental-consent-api.md §12.5). Read-only; every read is audited.
Route::prefix('v1/admin/dc')->middleware(['dc.here', 'auth:sanctum', 'two_factor', AdminPermission::Access->middleware(), 'throttle:dashboard'])->group(function (): void {
    Route::get('overview', [AdminOversightController::class, 'overview'])->name('admin.dc.overview')->middleware(AdminPermission::ClinicsView->middleware());
    Route::get('clinics', [AdminOversightController::class, 'clinics'])->name('admin.dc.clinics.index')->middleware(AdminPermission::ClinicsView->middleware());
    Route::patch('clinics/{clinic}', [AdminOversightController::class, 'updateClinic'])->whereUuid('clinic')->name('admin.dc.clinics.update')->middleware(AdminPermission::ClinicsManage->middleware());
    Route::get('audit', [AdminOversightController::class, 'audit'])->name('admin.dc.audit.index')->middleware(AdminPermission::AuditView->middleware());
    Route::get('audit/chain/{number}', [AdminOversightController::class, 'chain'])->where('number', '[A-Za-z0-9\-]{1,40}')->name('admin.dc.audit.chain')->middleware(AdminPermission::AuditView->middleware());
    Route::get('settings', [AdminOversightController::class, 'settings'])->name('admin.dc.settings')->middleware(AdminPermission::SettingsManage->middleware());
});

// Deep health check for the uptime monitor (.github/workflows/uptime.yml): X-Health-Token = HEALTH_TOKEN, else 404/401.
Route::get('v1/health', DeepHealthController::class)->middleware('throttle:health')->name('health.deep');

// Dental Consent's own program, server to server: 404 without CONSENT_CLIENT_SECRET. It asks whether a doctor's
// password is right, and compares its doctors every night.
Route::prefix('v1/partner')->middleware(['throttle:partner', 'partner.client'])->group(function (): void {
    Route::post('sign-in', DoctorSignInController::class)->name('partner.sign-in');
    Route::get('doctors', DoctorListController::class)->name('partner.doctors');
});

// Admin: «الأمان والمراقبة» (`admin.security.view`: super admins and auditors).
Route::prefix('v1/admin/security')->middleware(['auth:sanctum', 'two_factor', AdminPermission::Access->middleware(), AdminPermission::SecurityView->middleware(), 'throttle:dashboard'])->group(function (): void {
    Route::get('events', [AdminSecurityController::class, 'events'])->name('admin.security.events');
    Route::get('summary', [AdminSecurityController::class, 'summary'])->name('admin.security.summary');
    Route::get('health', [AdminSecurityController::class, 'health'])->name('admin.security.health');
});
