import 'dart:async';
import 'dart:typed_data';

import 'package:dental_consent/features/ocr/domain/ocr_models.dart';
import 'package:dental_consent/features/ocr/domain/ocr_poller.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/scripted_ocr.dart';

/// Upload, then a GET every second for at most 60 s, on a fake clock.
void main() {
  final jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9]);

  /// Runs the poller for [run] of fake time; returns what it emitted and how many GETs were made.
  (List<OcrProgress>, int) drive(ScriptedOcr repo, {Duration run = const Duration(seconds: 90)}) {
    final out = <OcrProgress>[];
    fakeAsync((clock) {
      OcrPoller(repo).run(jpeg).listen(out.add);
      clock.elapse(run);
    });
    return (out, repo.gets);
  }

  test('uploading, then waiting each second, then the values', () {
    final repo = ScriptedOcr(polls: [ScriptedOcr.processing(), ScriptedOcr.processing(), ScriptedOcr.completed()]);
    final (out, gets) = drive(repo);
    expect(out.first, isA<OcrUploading>());
    expect(out.whereType<OcrWaiting>().map((w) => w.elapsed.inSeconds), [0, 1, 2]);
    expect(out.last, isA<OcrCompleted>());
    expect((out.last as OcrCompleted).job.fields, isNotNull);
    expect(gets, 3);
    expect(repo.submitted.single, jpeg);
  });

  test('one GET per second: after 2.5 s of fake time only two polls were made', () {
    final repo = ScriptedOcr(polls: [ScriptedOcr.processing()]);
    final (_, gets) = drive(repo, run: const Duration(milliseconds: 2500));
    expect(gets, 2);
  });

  test('stops at the 60 s cap with timedOut', () {
    final repo = ScriptedOcr(polls: [ScriptedOcr.processing()]);
    final (out, gets) = drive(repo, run: const Duration(minutes: 5));
    expect(gets, 60);
    expect((out.last as OcrProgressFailed).failure, OcrFailure.timedOut);
    expect((out.last as OcrProgressFailed).jobId, ScriptedOcr.jobId);
  });

  test('failed with docgen_unavailable → serviceUnavailable; unreadable_image → unreadableImage; other codes → other', () {
    for (final (code, failure) in [
      (OcrJob.docgenUnavailable, OcrFailure.serviceUnavailable),
      (OcrJob.unreadableImage, OcrFailure.unreadableImage),
      ('something_new', OcrFailure.other),
    ]) {
      final (out, _) = drive(ScriptedOcr(polls: [ScriptedOcr.processing(), ScriptedOcr.failed(code)]));
      expect((out.last as OcrProgressFailed).failure, failure, reason: code);
    }
  });

  test('a job already failed on upload (the server tried synchronously) ends without polling', () {
    final repo = ScriptedOcr()..submitAnswer = ScriptedOcr.failed(OcrJob.docgenUnavailable);
    final (out, gets) = drive(repo);
    expect(gets, 0);
    expect((out.last as OcrProgressFailed).failure, OcrFailure.serviceUnavailable);
  });

  test('expired, or completed without values (the cache is gone), → expired', () {
    final (a, _) = drive(
      ScriptedOcr(
        polls: [const OcrJob(id: ScriptedOcr.jobId, status: OcrStatus.expired)],
      ),
    );
    expect((a.last as OcrProgressFailed).failure, OcrFailure.expired);
    final (b, _) = drive(
      ScriptedOcr(
        polls: [const OcrJob(id: ScriptedOcr.jobId, status: OcrStatus.completed)],
      ),
    );
    expect((b.last as OcrProgressFailed).failure, OcrFailure.expired);
  });

  test('a 422 ocr_image_invalid on upload → unreadableImage (take it again); offline upload → offline', () {
    final (a, _) = drive(ScriptedOcr()..submitAnswer = const OcrImageInvalid('unreadable'));
    expect((a.last as OcrProgressFailed).failure, OcrFailure.unreadableImage);
    final (b, _) = drive(ScriptedOcr()..submitAnswer = ApiError.network);
    expect((b.last as OcrProgressFailed).failure, OcrFailure.offline);
  });

  test('a dropped poll is retried next second; three in a row end it', () {
    final (ok, _) = drive(ScriptedOcr(polls: [ApiError.network, ApiError.timeout, ScriptedOcr.completed()]));
    expect(ok.last, isA<OcrCompleted>());
    final (out, gets) = drive(ScriptedOcr(polls: [ApiError.network]));
    expect(gets, 3);
    expect((out.last as OcrProgressFailed).failure, OcrFailure.offline);
  });

  test('a refusal while polling (403, 404) ends at once', () {
    const forbidden = ApiError('grant_required', 'x', status: 403);
    final (out, gets) = drive(ScriptedOcr(polls: [forbidden]));
    expect(gets, 1);
    expect((out.last as OcrProgressFailed).error, forbidden);
    final (gone, _) = drive(ScriptedOcr(polls: [const ApiError('not_found', 'x', status: 404)]));
    expect((gone.last as OcrProgressFailed).failure, OcrFailure.expired);
  });

  test('cancelling the subscription stops polling', () {
    final repo = ScriptedOcr(polls: [ScriptedOcr.processing()]);
    fakeAsync((clock) {
      late StreamSubscription<OcrProgress> sub;
      sub = OcrPoller(repo).run(jpeg).listen((p) {
        if (p is OcrWaiting && p.elapsed.inSeconds == 3) sub.cancel();
      });
      clock.elapse(const Duration(seconds: 30));
    });
    expect(repo.gets, 3);
  });
}
