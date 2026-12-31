import 'dart:async';
import 'dart:typed_data';

import 'package:dl_core/api/api_error.dart';

import 'ocr_models.dart';

/// Why a reading did not produce values.
enum OcrFailure {
  /// The reading service is down (`docgen_unavailable`): try again, or enter the details by hand.
  serviceUnavailable,

  /// The photo can't be read (`unreadable_image`, or a 422 `ocr_image_invalid`): take it again.
  unreadableImage,

  /// The values were kept 15 minutes and are gone.
  expired,

  /// No result within the polling cap.
  timedOut,

  /// No connection.
  offline,

  /// Anything else (including a refusal such as a missing grant, kept in [OcrProgressFailed.error]).
  other,
}

sealed class OcrProgress {
  const OcrProgress();
}

class OcrUploading extends OcrProgress {
  const OcrUploading();
}

/// Sent and waiting; [elapsed] since the upload finished.
class OcrWaiting extends OcrProgress {
  const OcrWaiting(this.job, this.elapsed);
  final OcrJob job;
  final Duration elapsed;
}

class OcrCompleted extends OcrProgress {
  const OcrCompleted(this.job);
  final OcrJob job;
}

class OcrProgressFailed extends OcrProgress {
  const OcrProgressFailed(this.failure, {this.jobId, this.error});
  final OcrFailure failure;
  final String? jobId;
  final Object? error;
}

/// Uploads a sheet and polls its job (docs/dental-consent-api.md §7): `GET` every [interval] until `completed`,
/// `failed` or `expired`, for at most [cap]. Time is counted in polling intervals, so tests drive it with a fake
/// clock. A dropped poll is retried on the next tick; [maxPollErrors] in a row end it.
class OcrPoller {
  const OcrPoller(this._repo, {this.interval = const Duration(seconds: 1), this.cap = const Duration(seconds: 60), this.maxPollErrors = 3});

  final OcrRepository _repo;
  final Duration interval;
  final Duration cap;
  final int maxPollErrors;

  Stream<OcrProgress> run(Uint8List jpeg) async* {
    yield const OcrUploading();
    OcrJob job;
    try {
      job = await _repo.submit(jpeg);
    } on OcrImageInvalid catch (e) {
      yield OcrProgressFailed(OcrFailure.unreadableImage, error: e);
      return;
    } on Object catch (e) {
      yield OcrProgressFailed(_failureOf(e), error: e);
      return;
    }

    var elapsed = Duration.zero;
    var errors = 0;
    while (true) {
      final end = _terminal(job);
      if (end != null) {
        yield end;
        return;
      }
      yield OcrWaiting(job, elapsed);
      if (elapsed >= cap) {
        yield OcrProgressFailed(OcrFailure.timedOut, jobId: job.id);
        return;
      }
      await Future<void>.delayed(interval);
      elapsed += interval;
      try {
        job = await _repo.get(job.id);
        errors = 0;
      } on Object catch (e) {
        if (++errors >= maxPollErrors || !_transient(e)) {
          yield OcrProgressFailed(_failureOf(e), jobId: job.id, error: e);
          return;
        }
      }
    }
  }

  static OcrProgress? _terminal(OcrJob job) => switch (job.status) {
    OcrStatus.completed when job.fields != null => OcrCompleted(job),
    // Completed but the values are no longer there: as good as expired.
    OcrStatus.completed || OcrStatus.expired => OcrProgressFailed(OcrFailure.expired, jobId: job.id),
    OcrStatus.failed => OcrProgressFailed(switch (job.errorCode) {
      OcrJob.docgenUnavailable => OcrFailure.serviceUnavailable,
      OcrJob.unreadableImage => OcrFailure.unreadableImage,
      _ => OcrFailure.other,
    }, jobId: job.id),
    // Already used for a patient: these values can't be used again.
    OcrStatus.confirmed => OcrProgressFailed(OcrFailure.expired, jobId: job.id),
    OcrStatus.pending || OcrStatus.processing || OcrStatus.unknown => null,
  };

  static bool _transient(Object e) => e is ApiError && (e.code == ApiError.network.code || e.code == ApiError.timeout.code || (e.status ?? 0) >= 500);

  static OcrFailure _failureOf(Object e) {
    if (e is ApiError && (e.code == ApiError.network.code || e.code == ApiError.timeout.code)) return OcrFailure.offline;
    if (e is ApiError && e.status == 404) return OcrFailure.expired;
    return OcrFailure.other;
  }
}
