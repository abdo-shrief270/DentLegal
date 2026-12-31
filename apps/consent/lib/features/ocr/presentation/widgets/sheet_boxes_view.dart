import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dl_core/theme/app_colors.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../l10n/app_localizations.dart';
import '../../domain/box_geometry.dart';
import '../../domain/ocr_models.dart';

/// How a field was read, as its box shows it.
enum BoxState { read, uncertain, unread }

/// One source area drawn on the sheet.
typedef SheetBox = ({OcrField field, NormBox box, BoxState state});

/// The boxes of a reading, for the fields that have one.
List<SheetBox> boxesOf(OcrJob job) => [
  for (final f in OcrField.values)
    if (job.fields?[f] case final v? when v.box != null)
      (
        field: f,
        box: v.box!,
        state: v.unread
            ? BoxState.unread
            : v.uncertainRead
            ? BoxState.uncertain
            : BoxState.read,
      ),
];

String boxLabel(AppLocalizations l10n, OcrField f) => switch (f) {
  OcrField.fullName => l10n.ocrBoxName,
  OcrField.nationalId => l10n.ocrBoxNationalId,
  OcrField.mobile => l10n.cr1BoxMobile,
  OcrField.age => l10n.cr1BoxAge,
  OcrField.fileNo => l10n.ocrBoxFileNo,
};

/// The colour of a box and of its legend entry: the brand colour when read, amber when uncertain, violet when not read.
Color boxColor(BuildContext context, BoxState state) => switch (state) {
  BoxState.read => Theme.of(context).colorScheme.primary,
  BoxState.uncertain => AppColors.amber600,
  BoxState.unread => AppColors.violet600,
};

/// The sheet with its source areas outlined: amber for an uncertain read, violet for a field that wasn't read, the
/// brand colour otherwise. Boxes are normalised, so they are drawn on the app's own copy at any size. [onTap] gets the field whose
/// box was tapped, or null for the rest of the image.
class SheetBoxesView extends StatelessWidget {
  const SheetBoxesView({super.key, required this.bytes, required this.imageSize, required this.boxes, this.onTap, this.quarterTurns = 0});

  final Uint8List bytes;
  final Size imageSize;
  final List<SheetBox> boxes;
  final ValueChanged<OcrField?>? onTap;
  final int quarterTurns;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final dest = fittedRect(rotatedSize(imageSize, quarterTurns), size);
        return GestureDetector(
          key: const Key('ocr-sheet-image'),
          behavior: HitTestBehavior.opaque,
          onTap: onTap == null ? null : () => onTap!(null),
          child: Stack(
            children: [
              Positioned.fromRect(
                rect: dest,
                child: RotatedBox(
                  quarterTurns: normaliseTurns(quarterTurns),
                  child: Image.memory(bytes, fit: BoxFit.fill, gaplessPlayback: true, filterQuality: FilterQuality.medium),
                ),
              ),
              for (final b in boxes)
                Positioned.fromRect(
                  rect: boxToWidget(b.box, image: imageSize, widget: size, quarterTurns: quarterTurns).inflate(2),
                  child: GestureDetector(
                    key: Key('ocr-box-${b.field.name}'),
                    behavior: HitTestBehavior.opaque,
                    onTap: onTap == null ? null : () => onTap!(b.field),
                    child: _BoxFrame(color: boxColor(context, b.state), label: boxLabel(l10n, b.field), state: b.state),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _BoxFrame extends StatelessWidget {
  const _BoxFrame({required this.color, required this.label, required this.state});

  final Color color;
  final String label;
  final BoxState state;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            border: Border.all(color: color, width: 2.2),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      ),
      // The label sits beside the box, on its end side, so it never covers the value or the next row.
      Positioned.fill(
        child: OverflowBox(
          alignment: AlignmentDirectional.centerEnd,
          minWidth: 0,
          maxWidth: double.infinity,
          minHeight: 0,
          maxHeight: double.infinity,
          child: FractionalTranslation(
            translation: Offset(Directionality.of(context) == TextDirection.rtl ? -1.06 : 1.06, 0),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (state != BoxState.read) ...[
                    Icon(state == BoxState.unread ? LucideIcons.eyeOff : LucideIcons.triangleAlert, size: 10, color: Colors.white),
                    const SizedBox(width: 3),
                  ],
                  Text(
                    label,
                    style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700, height: 1.3),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

/// The zoom matrix that brings [box] (widget coordinates in a viewer of [viewport] size) to the middle, filling most
/// of the width, at 1× to [maxScale]×.
Matrix4 zoomOnto(Rect box, Size viewport, {double maxScale = 5}) {
  if (box.isEmpty || viewport.isEmpty) return Matrix4.identity();
  final scale = math.min(viewport.width * 0.85 / box.width, viewport.height * 0.5 / box.height).clamp(1.0, maxScale);
  final tx = viewport.width / 2 - box.center.dx * scale;
  final ty = viewport.height / 2 - box.center.dy * scale;
  return Matrix4.identity()
    ..translateByDouble(tx, ty, 0, 1)
    ..scaleByDouble(scale, scale, 1, 1);
}

/// Full screen, pinch and pan; opened on [focus]'s box when one was tapped.
Future<void> showSheetZoom(BuildContext context, {required Uint8List bytes, required Size imageSize, required List<SheetBox> boxes, OcrField? focus}) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (context) => _ZoomPage(bytes: bytes, imageSize: imageSize, boxes: boxes, focus: focus),
    ),
  );
}

class _ZoomPage extends StatefulWidget {
  const _ZoomPage({required this.bytes, required this.imageSize, required this.boxes, this.focus});

  final Uint8List bytes;
  final Size imageSize;
  final List<SheetBox> boxes;
  final OcrField? focus;

  @override
  State<_ZoomPage> createState() => _ZoomPageState();
}

class _ZoomPageState extends State<_ZoomPage> {
  final _controller = TransformationController();
  Size? _laidOut;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: AppColors.navy950,
      appBar: AppBar(backgroundColor: AppColors.navy950, foregroundColor: Colors.white, title: Text(l10n.ocrZoomTitle)),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.biggest;
            if (_laidOut != size) {
              _laidOut = size;
              final focus = widget.boxes.where((b) => b.field == widget.focus).firstOrNull;
              _controller.value = focus == null ? Matrix4.identity() : zoomOnto(boxToWidget(focus.box, image: widget.imageSize, widget: size), size);
            }
            return InteractiveViewer(
              key: const Key('ocr-zoom-viewer'),
              transformationController: _controller,
              minScale: 1,
              maxScale: 6,
              child: SizedBox.fromSize(
                size: size,
                child: SheetBoxesView(bytes: widget.bytes, imageSize: widget.imageSize, boxes: widget.boxes),
              ),
            );
          },
        ),
      ),
    );
  }
}
