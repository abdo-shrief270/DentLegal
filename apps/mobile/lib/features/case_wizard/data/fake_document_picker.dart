import 'package:dl_core/fake/fake_latency.dart';

import '../../cases/data/fake_data.dart';
import '../../cases/domain/case_models.dart';
import '../domain/document_picker.dart';

/// Hands out the prototype's sample documents in order, as if the dentist scanned or picked them; an import from the
/// photo library gives [photosPerPick] photos at once (at most the pick's limit), each its own document.
class FakeDocumentPicker implements DocumentPicker {
  FakeDocumentPicker({this.photosPerPick = 3});

  final int photosPerPick;
  int _next = 0;

  @override
  Future<PickResult> pick(PickSource source, {int max = maxPhotosPerPick}) async {
    await fakeLatency(900);
    if (max < 1) return const PickResult.cancelled();
    if (source != PickSource.photo) return PickResult.single(_sample(isImage: source == PickSource.scanner));
    final picked = photosPerPick;
    final count = picked < max ? picked : max;
    return PickResult(
      documents: [for (var i = 0; i < count; i++) _sample(isImage: true, name: 'صورة من الاستوديو ${_next + 1}')],
      skipped: picked - count,
    );
  }

  CaseDocument _sample({required bool isImage, String? name}) {
    final sample = fakeDocuments[_next % fakeDocuments.length];
    _next++;
    // An imported photo is filed under the checklist item it was attached to, like a real one.
    return sample.copyWith(
      id: 'new-$_next',
      ref: 'D$_next',
      name: name ?? sample.name,
      kind: name == null ? sample.kind : DocumentKind.other,
      isImage: isImage || sample.isImage,
      pages: isImage ? 1 : sample.pages,
    );
  }
}
