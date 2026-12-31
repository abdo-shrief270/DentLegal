import 'package:dental_consent/features/customize/data/http_customization_repository.dart';
import 'package:dental_consent/features/customize/domain/customization_models.dart';
import 'package:dental_consent/features/customize/presentation/customize_errors.dart';
import 'package:dental_consent/features/customize/presentation/customize_providers.dart';
import 'package:dental_consent/l10n/app_localizations.dart';
import 'package:dl_core/api/api_client.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/api/token_store.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_adapter.dart';

/// The customisation HTTP repository against the JSON of docs/dental-consent-api.md §10, and the Arabic messages of
/// its errors. Synthetic data.
void main() {
  late FakeAdapter adapter;
  const id = '0193f6a2-7c1e-7000-8000-00000000c001';
  const base = '/dc/consents/$id/customizations';

  HttpCustomizationRepository repo(Map<String, Object Function(dynamic r)> routes) {
    adapter = FakeAdapter({for (final e in routes.entries) e.key: (r) => e.value(r)});
    final api = ApiClient(tokens: MemoryTokenStore(), baseUrl: 'http://api.test');
    api.dio.httpClientAdapter = adapter;
    return HttpCustomizationRepository(api);
  }

  Map<String, Object?> document(int revision) => {
    'consent_id': id,
    'number': 'DC-2026-000123',
    'revision_no': revision,
    'layout': 'side_by_side',
    'watermark': null,
    'header': {'title_ar': 'إقرار موافقة مستنيرة', 'title_en': 'Informed consent'},
    'blocks': [
      {'key': 'p1.s2', 'group': 'procedure', 'procedure_index': 1, 'section_type': 'benefits', 'edit_policy': 'editable', 'body_ar': 'أ', 'body_en': 'A'},
      {'key': 'x1', 'group': 'procedure', 'procedure_index': 1, 'section_type': 'additions', 'edit_policy': 'editable', 'body_ar': 'ب', 'body_en': 'B'},
    ],
  };

  test('save: base revision, mode and the changes exactly as §10 writes them; the new revision and its warnings', () async {
    final r = repo({
      'POST $base': (_) => FakeAdapter.status(201, {
        'data': {
          'revision_no': 2,
          'document': document(2),
          'warnings': [
            {'key': 'p1.s3', 'code': 'review_on_change'},
          ],
        },
      }),
    });
    final result = await r.save(
      id,
      baseRevisionNo: 1,
      changes: const [
        AddBlockChange(afterKey: 'p1.s4', bodyAr: 'نص', bodyEn: 'Text'),
        AppendChange(key: 'p1.s5', lang: BlockLanguage.ar, text: 'إضافة'),
        ReplaceChange(key: 'p1.s5', lang: BlockLanguage.en, text: 'New', reason: ' clearer '),
        RemoveBlockChange(key: 'x2', reason: 'لا ينطبق'),
      ],
    );
    expect(adapter.bodies('POST', base).single, {
      'base_revision_no': 1,
      'mode': 'saved_version',
      'changes': [
        {'op': 'add_block', 'after_key': 'p1.s4', 'body_ar': 'نص', 'body_en': 'Text', 'reason': null},
        {'op': 'append', 'key': 'p1.s5', 'lang': 'ar', 'text': 'إضافة', 'reason': null},
        {'op': 'replace', 'key': 'p1.s5', 'lang': 'en', 'text': 'New', 'reason': 'clearer'},
        {'op': 'remove_block', 'key': 'x2', 'reason': 'لا ينطبق'},
      ],
    });
    expect(result.revisionNo, 2);
    expect(result.document.blocks.map((b) => b.key), ['p1.s2', 'x1']);
    expect(result.warnings.single.key, 'p1.s3');
  });

  test('revisions, diff (from/to as query), reset and submit for review', () async {
    final r = repo({
      'GET $base': (_) => {
        'data': [
          {
            'revision_no': 1,
            'mode': 'composed',
            'author': {'id': 'd-1', 'name': 'د. أحمد التجريبي'},
            'created_at': '2026-12-19T08:30:00Z',
            'is_current': false,
            'changes_count': 0,
          },
          {
            'revision_no': 2,
            'mode': 'saved_version',
            'author': {'id': 'd-1', 'name': 'د. أحمد التجريبي'},
            'created_at': '2026-12-19T09:00:00Z',
            'is_current': true,
            'changes_count': 3,
          },
        ],
      },
      'GET $base/diff': (_) => {
        'data': {
          'blocks': [
            {
              'key': 'p1.s2',
              'lang': 'en',
              'status': 'modified',
              'ops': [
                {'op': 'equal', 'text': 'Keeps '},
                {'op': 'delete', 'text': 'the'},
                {'op': 'insert', 'text': 'your'},
                {'op': 'equal', 'text': ' tooth.'},
              ],
            },
          ],
          'changes': [
            {
              'revision_no': 2,
              'type': 'modified',
              'key': 'p1.s2',
              'lang': 'en',
              'original_text': 'Keeps the tooth.',
              'new_text': 'Keeps your tooth.',
              'reason': 'أوضح',
              'author': {'name': 'د. أحمد التجريبي'},
              'created_at': '2026-12-19T09:00:00Z',
              'review_flag': false,
            },
          ],
        },
      },
      'POST $base/reset': (_) => FakeAdapter.status(201, {
        'data': {'revision_no': 3, 'document': document(3), 'warnings': []},
      }),
      'POST $base/submit-for-review': (_) => FakeAdapter.status(201, {
        'data': {'proposal_id': 'prop-9'},
      }),
    });
    final list = await r.revisions(id);
    expect(list.map((v) => (v.revisionNo, v.mode, v.isCurrent, v.changesCount)), [
      (1, CustomizationMode.composed, false, 0),
      (2, CustomizationMode.savedVersion, true, 3),
    ]);
    expect(list.last.authorName, 'د. أحمد التجريبي');
    expect(list.last.createdAt, DateTime.utc(2026, 12, 19, 9));

    final d = await r.diff(id, from: 1, to: 2);
    expect(adapter.sent.last.uri.queryParameters, {'from': '1', 'to': '2'});
    expect(d.blocks.single.ops.map((o) => o.kind), [DiffOpKind.equal, DiffOpKind.delete, DiffOpKind.insert, DiffOpKind.equal]);
    expect(d.blocks.single.status, DiffStatus.modified);
    expect((d.changes.single.op, d.changes.single.reason, d.changes.single.lang), ('modified', 'أوضح', BlockLanguage.en));
    expect((d.changes.single.before, d.changes.single.after), ('Keeps the tooth.', 'Keeps your tooth.'));
    await r.diff(id);
    expect(adapter.sent.last.uri.queryParameters, isEmpty);

    expect((await r.reset(id)).revisionNo, 3);
    expect(adapter.bodies('POST', '$base/reset').single, isEmpty);
    expect((await r.reset(id, baseRevisionNo: 3)).revisionNo, 3);
    expect(adapter.bodies('POST', '$base/reset').last, {'base_revision_no': 3});
    expect(await r.submitForReview(id, blockKeys: ['p1.s2'], note: 'اقتراح'), 'prop-9');
    expect(adapter.bodies('POST', '$base/submit-for-review').single, {
      'block_keys': ['p1.s2'],
      'note': 'اقتراح',
    });
    await r.submitForReview(id, blockKeys: ['p1.s2']);
    expect(adapter.bodies('POST', '$base/submit-for-review').last, {
      'block_keys': ['p1.s2'],
      'note': null,
    });
  });

  test('errors: per-change codes from details.changes, the conflict revision, and Arabic messages', () async {
    final l10n = lookupAppLocalizations(const Locale('ar'));
    const refused = ApiError(
      'block_locked',
      'x',
      status: 422,
      details: {
        'changes': [
          {'index': 1, 'code': 'block_locked'},
          {'index': 3, 'code': 'reason_required'},
        ],
      },
    );
    expect(changeErrorsOf(refused), const [ChangeError(index: 1, code: 'block_locked'), ChangeError(index: 3, code: 'reason_required')]);
    expect(customErrorMessage(l10n, refused), 'رُفضت بعض التغييرات. راجع الأقسام المعلّمة بالأحمر.');
    expect(changeErrorMessage(l10n, 'block_locked'), 'رُفض: القسم مقفل ولا يقبل أي تغيير.');
    expect(changeErrorMessage(l10n, 'block_mandatory'), 'رُفض: القسم إلزامي ولا يمكن حذفه.');
    expect(changeErrorMessage(l10n, 'addition_only'), 'رُفض: القسم يقبل الإضافة في آخره فقط.');
    expect(changeErrorMessage(l10n, 'reason_required'), 'رُفض: حذف هذا القسم يتطلب ذكر السبب.');
    expect(changeErrorMessage(l10n, 'something_new'), 'رُفض هذا التغيير.');

    const conflict = ApiError('revision_conflict', 'x', status: 409, details: {'current_revision_no': 4});
    expect(conflictRevision(conflict), 4);
    expect(conflictRevision(refused), isNull);
    expect(customErrorMessage(l10n, conflict), 'تغيّر نص الإقرار منذ أن فتحته. أعد التحميل ثم احفظ.');
    expect(customErrorMessage(l10n, const ApiError('consent_not_draft', 'x', status: 409)), 'لم يعد هذا الإقرار مسودة، فلا يمكن تخصيصه.');

    final r = repo({
      'POST $base': (_) => FakeAdapter.status(409, {
        'error': {
          'code': 'revision_conflict',
          'message': 'x',
          'details': {'current_revision_no': 5},
        },
      }),
    });
    await expectLater(
      r.save(id, baseRevisionNo: 4, changes: const [RemoveBlockChange(key: 'x1')]),
      throwsA(isA<ApiError>().having((e) => conflictRevision(e), 'current', 5)),
    );
  });

  test('a change reads back from its JSON', () {
    for (final c in const <ContentChange>[
      AddBlockChange(afterKey: 'p1.s1', bodyAr: 'أ', bodyEn: 'A'),
      AppendChange(key: 'k', lang: BlockLanguage.en, text: 't'),
      ReplaceChange(key: 'k', lang: BlockLanguage.ar, text: 't', reason: 'r'),
      RemoveBlockChange(key: 'k', reason: 'r'),
    ]) {
      expect(ContentChange.fromJson(c.toJson())!.toJson(), c.toJson());
    }
    expect(ContentChange.fromJson(const {'op': 'append', 'key': 'k', 'lang': 'fr'}), isNull);
  });
}
