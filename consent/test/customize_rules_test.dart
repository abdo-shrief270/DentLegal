import 'package:dental_consent/features/consents/data/fake_consent_repository.dart';
import 'package:dental_consent/features/consents/domain/consent_models.dart';
import 'package:dental_consent/features/customize/domain/change_rules.dart';
import 'package:dental_consent/features/customize/domain/customization_models.dart';
import 'package:dental_consent/features/customize/domain/markup_edits.dart';
import 'package:dental_consent/features/customize/domain/word_diff.dart';
import 'package:dental_consent/features/library/domain/library_models.dart';
import 'package:dental_consent/features/patients/domain/patient.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/feature_harness.dart';

/// The fake server's customisation (docs/dental-consent-api.md §10) against the contract: the edit policies with
/// their per-change codes, all-or-nothing saves, revisions, `revision_conflict`, reset, proposals, and the word
/// diff. The editor's toolbar markup too. Synthetic data.
void main() {
  // Seeds: cs-1 root canal (LA and radiography): p1.s1 description (addition only, mandatory), p1.s2 benefits
  // (editable), p1.s3 risks (deletion restricted, mandatory, review on change), p1.s4 alternatives (editable),
  // p1.s5 refusal (locked, mandatory), p1.s6 post-care (editable), p1.s7/p1.s8 LA/radiography notes (locked),
  // modules, p1.s9 acknowledgement. cs-4 deep cleaning: p1.s2 risks, made deletion restricted and not mandatory here
  // (the demo templates have no such block), p1.s3 post-care (editable).
  late FakeConsentRepository repo;
  setUp(() {
    repo = FakeConsentRepository(
      patient: (id) async => Patient(id: id, fullName: 'مريض تجريبي'),
      scope: testConsentScope,
      latencyMs: 0,
      composer: restrictedComposer,
      now: () => DateTime.utc(2026, 12, 19, 9, 30),
    );
  });

  Future<List<String>> codes(String id, List<ContentChange> changes, {int base = 1, CustomizationMode mode = CustomizationMode.savedVersion}) async {
    try {
      await repo.save(id, baseRevisionNo: base, mode: mode, changes: changes);
    } on ApiError catch (e) {
      expect(e.status, 422);
      final list = e.details['changes'] as List;
      // error.code is the first failing change's code; each entry carries a message.
      expect(e.code, (list.first as Map)['code']);
      expect(list.every((c) => (c as Map)['message'] is String), isTrue);
      return [for (final c in list) '${(c as Map)['index']}:${c['code']}'];
    }
    return const [];
  }

  /// The field codes of a 422 `validation_failed` (the text checks), or empty when the save went through.
  Future<Map<String, dynamic>> fieldCodes(String id, List<ContentChange> changes, {int base = 1}) async {
    try {
      await repo.save(id, baseRevisionNo: base, changes: changes);
    } on ApiError catch (e) {
      expect((e.status, e.code), (422, 'validation_failed'));
      return (e.details['codes'] as Map).cast<String, dynamic>();
    }
    return const {};
  }

  group('policies', () {
    test('the seeded blocks carry the policies the tests rely on', () async {
      final doc = await repo.preview('cs-1');
      ConsentBlock b(String key) => doc.blocks.firstWhere((x) => x.key == key);
      expect((b('p1.s1').editPolicy, b('p1.s1').mandatory), (EditPolicy.additionOnly, true));
      expect(b('p1.s2').editPolicy, EditPolicy.editable);
      expect((b('p1.s3').editPolicy, b('p1.s3').mandatory, b('p1.s3').reviewOnChange), (EditPolicy.deletionRestricted, true, true));
      expect((b('p1.s5').editPolicy, b('p1.s5').mandatory), (EditPolicy.locked, true));
      expect((b('p1.s7').editPolicy, b('p1.s7').mandatory), (EditPolicy.locked, false));
      final perio = (await repo.preview('cs-4')).blocks.firstWhere((x) => x.key == 'p1.s2');
      expect((perio.editPolicy, perio.mandatory), (EditPolicy.deletionRestricted, false));
    });

    test('locked takes no change (block_locked), checked before mandatory and before the mode', () async {
      expect(await codes('cs-1', const [AppendChange(key: 'p1.s7', lang: BlockLanguage.ar, text: 'نص')]), ['0:block_locked']);
      expect(await codes('cs-1', const [ReplaceChange(key: 'p1.s7', lang: BlockLanguage.en, text: 'Text')]), ['0:block_locked']);
      expect(await codes('cs-1', const [RemoveBlockChange(key: 'p1.s5', reason: 'x')]), ['0:block_locked']);
      expect(await codes('cs-1', const [RemoveBlockChange(key: 'p1.s7', reason: 'x')], mode: CustomizationMode.additionalText), ['0:block_locked']);
      // An additions block may go after a locked one: it changes no template text.
      final r = await repo.save(
        'cs-1',
        baseRevisionNo: 1,
        changes: const [AddBlockChange(afterKey: 'p1.s5', bodyAr: 'ملاحظة', bodyEn: '')],
      );
      expect(r.document.blocks.map((b) => b.key), containsAllInOrder(['p1.s5', 'x1']));
    });

    test('addition_only: append only (a new line); replace and removal are addition_only, a mandatory removal block_mandatory', () async {
      expect(await codes('cs-1', const [ReplaceChange(key: 'p1.s1', lang: BlockLanguage.ar, text: 'نص جديد')]), ['0:addition_only']);
      expect(await codes('cs-1', const [RemoveBlockChange(key: 'p1.s1')]), ['0:block_mandatory']);
      final r = await repo.save(
        'cs-1',
        baseRevisionNo: 1,
        changes: const [AppendChange(key: 'p1.s1', lang: BlockLanguage.ar, text: '  ملاحظة إضافية.  ')],
      );
      expect(r.revisionNo, 2);
      expect(r.document.blocks.first.bodyAr, endsWith('\nملاحظة إضافية.'));
      expect(r.document.blocks.first.bodyAr, isNot(endsWith('\n\nملاحظة إضافية.')));
    });

    test('deletion_restricted: append freely; replace and removal need a reason (reason_required)', () async {
      expect(await codes('cs-4', const [RemoveBlockChange(key: 'p1.s2')]), ['0:reason_required']);
      expect(await codes('cs-4', const [RemoveBlockChange(key: 'p1.s2', reason: '   ')]), ['0:reason_required']);
      expect(await codes('cs-4', const [ReplaceChange(key: 'p1.s2', lang: BlockLanguage.ar, text: 'نص')]), ['0:reason_required']);
      var r = await repo.save(
        'cs-4',
        baseRevisionNo: 1,
        changes: const [
          AppendChange(key: 'p1.s2', lang: BlockLanguage.ar, text: 'إضافة'),
          ReplaceChange(key: 'p1.s2', lang: BlockLanguage.en, text: 'Rewritten risks.', reason: 'أوضح'),
        ],
      );
      expect(r.document.blocks.firstWhere((b) => b.key == 'p1.s2').bodyEn, 'Rewritten risks.');
      r = await repo.save(
        'cs-4',
        baseRevisionNo: 2,
        changes: const [RemoveBlockChange(key: 'p1.s2', reason: 'غير منطبق على حالة المريض')],
      );
      expect(r.document.blocks.map((b) => b.key), isNot(contains('p1.s2')));
      // A mandatory one is never removed, reason or not.
      expect(await codes('cs-1', const [RemoveBlockChange(key: 'p1.s3', reason: 'x')]), ['0:block_mandatory']);
    });

    test('mode additional_text: add_block and append only on template blocks (advanced_mode_required); x<n> stays editable', () async {
      const mode = CustomizationMode.additionalText;
      expect(await codes('cs-1', const [ReplaceChange(key: 'p1.s2', lang: BlockLanguage.ar, text: 'ب')], mode: mode), ['0:advanced_mode_required']);
      expect(await codes('cs-1', const [RemoveBlockChange(key: 'p1.s2')], mode: mode), ['0:advanced_mode_required']);
      final r = await repo.save(
        'cs-1',
        baseRevisionNo: 1,
        mode: mode,
        changes: const [
          AppendChange(key: 'p1.s2', lang: BlockLanguage.en, text: 'More.'),
          AddBlockChange(afterKey: 'p1.s2', bodyAr: 'أ', bodyEn: 'A'),
          ReplaceChange(key: 'x1', lang: BlockLanguage.en, text: 'A, edited.'),
        ],
      );
      expect(r.document.blocks.firstWhere((b) => b.key == 'x1').bodyEn, 'A, edited.');
      expect((await repo.revisions('cs-1')).last.mode, mode);
      expect(await codes('cs-1', const [RemoveBlockChange(key: 'x1')], base: 2, mode: mode), isEmpty);
    });

    test('all or nothing: every refusal with its index, error.code the first; nothing saved', () async {
      final got = await codes('cs-1', const [
        ReplaceChange(key: 'p1.s2', lang: BlockLanguage.ar, text: 'فوائد معدلة'),
        RemoveBlockChange(key: 'p1.s5'),
        AppendChange(key: 'p1.s7', lang: BlockLanguage.en, text: 'More'),
        ReplaceChange(key: 'nope', lang: BlockLanguage.en, text: 'More'),
      ]);
      expect(got, ['1:block_locked', '2:block_locked', '3:block_not_found']);
      expect((await repo.revisions('cs-1')).single.revisionNo, 1);
    });

    test('no_change and text_too_long come from the applier; the text subset is a validation_failed per field', () async {
      final benefits = (await repo.preview('cs-1')).blocks.firstWhere((b) => b.key == 'p1.s2');
      expect(await codes('cs-1', [ReplaceChange(key: 'p1.s2', lang: BlockLanguage.ar, text: ' ${benefits.bodyAr} ')]), ['0:no_change']);
      final long = (await repo.preview('cs-1')).blocks.firstWhere((b) => b.key == 'p1.s6').bodyAr.length;
      expect(await codes('cs-1', [AppendChange(key: 'p1.s6', lang: BlockLanguage.ar, text: 'ج' * (4000 - long))]), ['0:text_too_long']);
      expect(await codes('cs-1', [AppendChange(key: 'p1.s6', lang: BlockLanguage.ar, text: 'ج' * (3999 - long))]), isEmpty);

      expect(await fieldCodes('cs-1', [ReplaceChange(key: 'p1.s2', lang: BlockLanguage.ar, text: 'ب' * 4001)], base: 2), {
        'changes.0.text': ['max'],
      });
      expect(await fieldCodes('cs-1', const [AppendChange(key: 'p1.s4', lang: BlockLanguage.en, text: 'see <b>this</b>')], base: 2), {
        'changes.0.text': ['html_not_allowed'],
      });
      expect(await fieldCodes('cs-1', const [AppendChange(key: 'p1.s4', lang: BlockLanguage.en, text: 'a **bold\nline**')], base: 2), {
        'changes.0.text': ['unclosed_bold'],
      });
      expect(await fieldCodes('cs-1', const [AppendChange(key: 'p1.s4', lang: BlockLanguage.ar, text: 'السن {{tooth}}')], base: 2), {
        'changes.0.text': ['placeholder_not_allowed'],
      });
      expect(await fieldCodes('cs-1', const [AddBlockChange(afterKey: 'p1.s4', bodyAr: ' ', bodyEn: '')], base: 2), {
        'changes.0.body_ar': ['required'],
      });
      expect(await fieldCodes('cs-1', [RemoveBlockChange(key: 'x9', reason: 'س' * 501)], base: 2), {
        'changes.0.reason': ['max'],
      });
      expect(await fieldCodes('cs-1', const [], base: 2), {
        'changes': ['required'],
      });
      expect(await fieldCodes('cs-1', [for (var i = 0; i < 51; i++) const AppendChange(key: 'p1.s4', lang: BlockLanguage.en, text: 'x')], base: 2), {
        'changes': ['max'],
      });
    });

    test('add_block: x<n> after its anchor, group and type additions, never a reused number; later changes see earlier ones', () async {
      var r = await repo.save(
        'cs-1',
        baseRevisionNo: 1,
        changes: const [
          AddBlockChange(afterKey: 'p1.s2', bodyAr: 'تعليمات خاصة بالمريض.', bodyEn: 'Patient-specific instructions.'),
          AddBlockChange(afterKey: 'p1.s9', bodyAr: 'ملاحظة ختامية.', bodyEn: ''),
          AppendChange(key: 'x2', lang: BlockLanguage.en, text: 'Closing note.'),
        ],
      );
      final keys = r.document.blocks.map((b) => b.key).toList();
      expect(keys.indexOf('x1'), keys.indexOf('p1.s2') + 1);
      expect(keys.last, 'x2');
      final x1 = r.document.blocks.firstWhere((b) => b.key == 'x1');
      expect(
        (x1.sectionType, x1.group, x1.editPolicy, x1.mandatory, x1.procedureIndex, x1.source.templateId),
        ('additions', BlockGroup.additions, EditPolicy.editable, false, null, null),
      );
      expect(r.document.blocks.last.bodyEn, 'Closing note.');
      r = await repo.save(
        'cs-1',
        baseRevisionNo: 2,
        changes: const [
          RemoveBlockChange(key: 'x2'),
          AddBlockChange(afterKey: 'x1', bodyAr: 'فقرة ثالثة.', bodyEn: 'Third block.'),
        ],
      );
      expect(r.document.blocks.map((b) => b.key), containsAllInOrder(['x1', 'x3']));
      // A reset doesn't free a number either.
      await repo.reset('cs-1');
      r = await repo.save(
        'cs-1',
        baseRevisionNo: 4,
        changes: const [AddBlockChange(afterKey: 'p1.s1', bodyAr: 'أ', bodyEn: 'A')],
      );
      expect(r.document.blocks.map((b) => b.key), contains('x4'));
    });

    test('review_on_change: a touched block is flagged once in warnings and the change still applies', () {
      const blocks = [
        ConsentBlock(key: 'r', sectionType: 'risks', editPolicy: EditPolicy.editable, reviewOnChange: true, bodyAr: 'أ', bodyEn: 'A'),
        ConsentBlock(key: 's', sectionType: 'post_care', editPolicy: EditPolicy.editable, bodyAr: 'ب', bodyEn: 'B'),
      ];
      final r = ChangeRules.apply(blocks, const [
        AppendChange(key: 'r', lang: BlockLanguage.ar, text: 'ج'),
        ReplaceChange(key: 'r', lang: BlockLanguage.en, text: 'A2'),
        AddBlockChange(afterKey: 'r', bodyAr: 'د', bodyEn: 'D'),
        ReplaceChange(key: 's', lang: BlockLanguage.en, text: 'B2'),
      ]);
      expect(r.errors, isEmpty);
      expect(r.warnings, ['r'], reason: 'adding a block after it does not change it');
      expect(r.rows.where((a) => a.reviewFlag).map((a) => a.index), [0, 1]);
    });
  });

  group('revisions', () {
    test('base_revision_no must be current: 409 revision_conflict with the current number (save and reset)', () async {
      await repo.save(
        'cs-1',
        baseRevisionNo: 1,
        changes: const [AppendChange(key: 'p1.s1', lang: BlockLanguage.en, text: 'Note.')],
      );
      Matcher conflict(int current) =>
          throwsA(isA<ApiError>().having((e) => (e.code, e.status, e.details['current_revision_no']), 'error', ('revision_conflict', 409, current)));
      await expectLater(
        repo.save(
          'cs-1',
          baseRevisionNo: 1,
          changes: const [AppendChange(key: 'p1.s1', lang: BlockLanguage.en, text: 'Again.')],
        ),
        conflict(2),
      );
      await expectLater(repo.reset('cs-1', baseRevisionNo: 1), conflict(2));
    });

    test('the list: number, mode, author, time, change rows, one current; the preview and the record follow', () async {
      await repo.save(
        'cs-1',
        baseRevisionNo: 1,
        changes: const [
          AppendChange(key: 'p1.s1', lang: BlockLanguage.en, text: 'Note.'),
          AddBlockChange(afterKey: 'p1.s1', bodyAr: 'أ', bodyEn: 'A'),
        ],
      );
      final list = await repo.revisions('cs-1');
      // One row for the append, one per language of the new block.
      expect(list.map((r) => (r.revisionNo, r.mode, r.isCurrent, r.changesCount)), [
        (1, CustomizationMode.composed, false, 0),
        (2, CustomizationMode.savedVersion, true, 3),
      ]);
      expect(list.last.authorName, 'د. اختبار');
      expect(list.last.createdAt, DateTime.utc(2026, 12, 19, 9, 30));
      expect((await repo.preview('cs-1')).revisionNo, 2);
      expect((await repo.get('cs-1')).currentRevisionNo, 2);
    });

    test('reset: a new saved version equal to revision 1; nothing is erased', () async {
      final original = (await repo.preview('cs-1')).blocks;
      await repo.save(
        'cs-1',
        baseRevisionNo: 1,
        changes: const [ReplaceChange(key: 'p1.s2', lang: BlockLanguage.ar, text: 'فوائد معدلة')],
      );
      final r = await repo.reset('cs-1', baseRevisionNo: 2);
      expect(r.revisionNo, 3);
      expect(r.document.blocks, original);
      expect((await repo.revisions('cs-1')).map((v) => v.mode), [CustomizationMode.composed, CustomizationMode.savedVersion, CustomizationMode.savedVersion]);
      final d = await repo.diff('cs-1');
      expect(d.blocks, isEmpty);
      expect(d.changes.map((c) => c.op), ['modified']);
      // The earlier revision's diff is still there, and either order works.
      expect((await repo.diff('cs-1', to: 2)).blocks.map((b) => (b.key, b.status)), [('p1.s2', DiffStatus.modified)]);
      expect((await repo.diff('cs-1', from: 2, to: 1)).blocks.map((b) => b.key), ['p1.s2']);
      await expectLater(repo.diff('cs-1', to: 9), throwsA(isA<ApiError>().having((e) => e.code, 'code', 'validation_failed')));
    });

    test('submit for review: changed template blocks of one template; not_found, not_proposable, unchanged, mixed_templates', () async {
      Future<Map<String, dynamic>> refused(List<String> keys) async {
        try {
          await repo.submitForReview('cs-1', blockKeys: keys);
        } on ApiError catch (e) {
          return (e.details['codes'] as Map).cast<String, dynamic>();
        }
        return const {};
      }

      await repo.save(
        'cs-1',
        baseRevisionNo: 1,
        changes: const [
          ReplaceChange(key: 'p1.s2', lang: BlockLanguage.ar, text: 'فوائد أوضح.'),
          AddBlockChange(afterKey: 'p1.s2', bodyAr: 'أ', bodyEn: 'A'),
          AppendChange(key: 'm.la.s1', lang: BlockLanguage.ar, text: 'x'),
        ].sublist(0, 2),
      );
      expect(await repo.submitForReview('cs-1', blockKeys: ['p1.s2'], note: 'صياغة أوضح للفوائد'), 'prop-1');
      expect(repo.proposals.single.$2, ['p1.s2']);
      expect(repo.proposals.single.$3, 'صياغة أوضح للفوائد');
      expect(await repo.submitForReview('cs-1', blockKeys: ['p1.s2']), 'prop-2', reason: 'the note is optional');
      expect(await refused(const []), {
        'block_keys': ['required'],
      });
      expect(await refused(['zz']), {
        'block_keys.0': ['not_found'],
      });
      expect(await refused(['p1.s2', 'x1']), {
        'block_keys.1': ['not_proposable'],
      });
      expect(await refused(['p1.s4']), {
        'block_keys.0': ['unchanged'],
      });

      // Two templates: the root canal and the extraction of another record.
      final two = FakeConsentRepository(
        patient: (id) async => Patient(id: id, fullName: 'مريض تجريبي'),
        scope: testConsentScope,
        latencyMs: 0,
        seed: false,
      );
      final c = await two.create(
        const NewConsent(
          patientId: 'p-1',
          procedures: [
            NewConsentProcedure(procedureId: 'pr-ENDO-RCT'),
            NewConsentProcedure(procedureId: 'pr-GEN-EXTRACTION'),
          ],
        ),
        idempotencyKey: 'k',
      );
      final blocks = (await two.preview(c.id)).blocks;
      final first = blocks.firstWhere((b) => b.procedureIndex == 1 && b.editPolicy == EditPolicy.editable).key;
      final second = blocks.firstWhere((b) => b.procedureIndex == 2 && b.editPolicy == EditPolicy.editable).key;
      await two.save(
        c.id,
        baseRevisionNo: 1,
        changes: [
          ReplaceChange(key: first, lang: BlockLanguage.en, text: 'One.'),
          ReplaceChange(key: second, lang: BlockLanguage.en, text: 'Two.'),
        ],
      );
      await expectLater(
        two.submitForReview(c.id, blockKeys: [first, second]),
        throwsA(isA<ApiError>().having((e) => (e.details['codes'] as Map)['block_keys'], 'codes', ['mixed_templates'])),
      );
    });

    test('the diff of a save: changed pairs with a status, and the change rows (type, both texts, reason)', () async {
      await repo.save(
        'cs-4',
        baseRevisionNo: 1,
        changes: const [
          ReplaceChange(key: 'p1.s3', lang: BlockLanguage.en, text: 'Rinse gently after meals.', reason: 'تبسيط'),
          RemoveBlockChange(key: 'p1.s2', reason: 'غير منطبق'),
        ],
      );
      final d = await repo.diff('cs-4');
      expect(d.blocks.map((b) => (b.key, b.lang, b.status)), [
        ('p1.s2', BlockLanguage.ar, DiffStatus.removed),
        ('p1.s2', BlockLanguage.en, DiffStatus.removed),
        ('p1.s3', BlockLanguage.en, DiffStatus.modified),
      ]);
      expect(d.changes.map((c) => (c.op, c.key, c.lang, c.reason)), [
        ('modified', 'p1.s3', BlockLanguage.en, 'تبسيط'),
        ('removed', 'p1.s2', BlockLanguage.ar, 'غير منطبق'),
        ('removed', 'p1.s2', BlockLanguage.en, 'غير منطبق'),
      ]);
      expect(d.changes.first.before, isNotEmpty);
      expect(d.changes.first.after, 'Rinse gently after meals.');
      expect(d.changes.last.after, isNull);
    });
  });

  group('word diff', () {
    String side(List<DiffOp> ops, DiffOpKind skip) => ops.where((o) => o.kind != skip).map((o) => o.text).join();

    test('words in, words out, the rest equal; runs of a kind are merged', () {
      final ops = wordDiff('Avoid chewing on the treated side.', 'Avoid chewing hard food on the treated tooth.');
      expect(ops, const [
        DiffOp(DiffOpKind.equal, 'Avoid chewing '),
        DiffOp(DiffOpKind.insert, 'hard food '),
        DiffOp(DiffOpKind.equal, 'on the treated '),
        DiffOp(DiffOpKind.delete, 'side.'),
        DiffOp(DiffOpKind.insert, 'tooth.'),
      ]);
    });

    test('Arabic, and both sides rebuild exactly', () {
      const a = 'قد تشعر بألم خفيف بعد العلاج.\n\n- راجع الطبيب عند الحاجة.';
      const b = 'قد تشعر بألم **خفيف** لعدة أيام بعد العلاج.\n\n- راجع الطبيب فورًا عند الحاجة.';
      final ops = wordDiff(a, b);
      expect(side(ops, DiffOpKind.insert), a);
      expect(side(ops, DiffOpKind.delete), b);
      final inserted = ops.where((o) => o.kind == DiffOpKind.insert).map((o) => o.text).join(' ');
      expect(inserted, allOf(contains('**خفيف**'), contains('فورًا')));
    });

    test('edge cases: equal, from empty, to empty', () {
      expect(wordDiff('same text', 'same text'), const [DiffOp(DiffOpKind.equal, 'same text')]);
      expect(wordDiff('', 'new'), const [DiffOp(DiffOpKind.insert, 'new')]);
      expect(wordDiff('old', ''), const [DiffOp(DiffOpKind.delete, 'old')]);
      expect(wordDiff('', ''), isEmpty);
    });

    test('blocks: changed blocks only, in reading order, a removed block where it was', () {
      ConsentBlock b(String key, String ar, String en) => ConsentBlock(key: key, sectionType: 'risks', bodyAr: ar, bodyEn: en);
      final from = [b('a', 'أ', 'A'), b('b', 'ب', 'B'), b('c', 'ج', 'C')];
      final to = [b('a', 'أ', 'A'), b('x1', 'إضافة', 'Added'), b('c', 'ج', 'C changed')];
      expect(diffBlocks(from, to).map((d) => '${d.key}/${d.lang.name}'), ['b/ar', 'b/en', 'x1/ar', 'x1/en', 'c/en']);
      expect(diffBlocks(from, to).first.isRemoved, isTrue);
      expect(diffBlocks(from, to)[2].isAdded, isTrue);
    });
  });

  group('toolbar markup', () {
    test('bold wraps the selection per line, unwraps it again, and inserts **** at the caret', () {
      expect(toggleBold('a word here', 2, 6), (text: 'a **word** here', start: 2, end: 10));
      expect(toggleBold('a **word** here', 2, 10), (text: 'a word here', start: 2, end: 6));
      expect(toggleBold('one\ntwo', 0, 7).text, '**one**\n**two**');
      expect(toggleBold('ab', 1, 1), (text: 'a****b', start: 3, end: 3));
      expect(ChangeRules.checkText(toggleBold('one\ntwo', 0, 7).text), isNull);
    });

    test('bullets: every touched line gets "- ", or loses it when all have it', () {
      expect(toggleBullets('first\nsecond\nthird', 2, 8).text, '- first\n- second\nthird');
      expect(toggleBullets('- first\n- second', 0, 16).text, 'first\nsecond');
      expect(toggleBullets('', 0, 0).text, '- ');
    });
  });

  test('a lenient application skips refused changes and reports the key of each change', () {
    const blocks = [
      ConsentBlock(key: 'a', sectionType: 'risks', editPolicy: EditPolicy.locked, bodyAr: 'أ', bodyEn: 'A'),
      ConsentBlock(key: 'b', sectionType: 'post_care', editPolicy: EditPolicy.editable, bodyAr: 'ب', bodyEn: 'B'),
    ];
    final r = ChangeRules.apply(blocks, const [
      ReplaceChange(key: 'a', lang: BlockLanguage.ar, text: 'x'),
      AddBlockChange(afterKey: 'a', bodyAr: 'ج', bodyEn: 'C'),
      ReplaceChange(key: 'b', lang: BlockLanguage.en, text: 'B2'),
    ], strict: false);
    expect(r.errors, const [ChangeError(index: 0, code: 'block_locked')]);
    expect(r.blocks.map((b) => b.key), ['a', 'x1', 'b']);
    expect(r.changeKeys, ['a', 'x1', 'b']);
    expect(r.blocks.last.bodyEn, 'B2');
  });
}
