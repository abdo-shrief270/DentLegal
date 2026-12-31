import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dl_core/theme/app_colors.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/ink.dart';

/// The strokes of one signature, drawn on a [SignaturePad]. Kept in memory only; [toPng] is the one thing that
/// leaves it.
class SignatureController extends ChangeNotifier {
  final List<InkStroke> _strokes = [];
  InkStrokeBuilder? _active;
  int? _pointer;

  /// The pad's size when last laid out (the drawing's coordinate space).
  Size padSize = Size.zero;

  /// The finished strokes, then the one being drawn.
  List<InkStroke> get strokes => [..._strokes, if (_active case final a? when !a.isEmpty) a.current];

  bool get isEmpty => _strokes.isEmpty && (_active?.isEmpty ?? true);

  void clear() {
    _strokes.clear();
    _active = null;
    _pointer = null;
    notifyListeners();
  }

  /// The minimum-content check (on the device; the server checks the image again).
  SignatureCheck check() => SignatureRules.check(strokes, padSize);

  /// Pen down. Only one pointer draws at a time: a second finger or a resting palm is ignored.
  void down(int pointer, Offset at, Duration time, {double? pressure}) {
    if (_pointer != null) return;
    _pointer = pointer;
    _active = InkStrokeBuilder()..add(at, time, pressure: pressure);
    notifyListeners();
  }

  void move(int pointer, Offset at, Duration time, {double? pressure}) {
    if (pointer != _pointer) return;
    if (_active!.add(at, time, pressure: pressure)) notifyListeners();
  }

  void up(int pointer) {
    if (pointer != _pointer) return;
    final stroke = _active!.build();
    _strokes.add(stroke);
    _active = null;
    _pointer = null;
    notifyListeners();
  }

  void cancel(int pointer) => up(pointer);

  /// The signature as a PNG on white, [width] pixels wide (at least 1,600, the server's minimum), scaled from the pad.
  /// Its height stays within the server's 300–2,000 px ([SignatureImageRules.exportGeometry]).
  Future<Uint8List> toPng({int width = SignatureImageRules.minWidth}) async {
    final size = padSize.isEmpty ? const Size(400, 200) : padSize;
    final g = SignatureImageRules.exportGeometry(size.width, size.height, width: width);
    final height = g.height;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..drawRect(Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()), Paint()..color = const Color(0xFFFFFFFF))
      ..translate(g.dx, g.dy)
      ..scale(g.scale);
    paintInk(canvas, strokes, const Color(0xFF000000));
    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    picture.dispose();
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }
}

/// Draws [strokes]: each stroke as smooth Bézier segments through its points, each segment as wide as the ink at its
/// ends; a single tap is a dot.
void paintInk(Canvas canvas, List<InkStroke> strokes, Color color) {
  final paint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..isAntiAlias = true;
  for (final stroke in strokes) {
    final samples = stroke.samples;
    if (samples.isEmpty) continue;
    if (stroke.isDot) {
      canvas.drawCircle(samples.single.point, samples.single.width / 2, Paint()..color = color);
      continue;
    }
    final segments = InkSmoothing.segments(stroke.points);
    for (final (i, s) in segments.indexed) {
      paint.strokeWidth = (samples[i].width + samples[i + 1].width) / 2;
      canvas.drawPath(
        Path()
          ..moveTo(s.start.dx, s.start.dy)
          ..cubicTo(s.control1.dx, s.control1.dy, s.control2.dx, s.control2.dy, s.end.dx, s.end.dy),
        paint,
      );
    }
  }
}

/// The handwritten signature pad: finger, stylus or Apple Pencil (with pressure when it reports one), and mouse, through
/// raw pointer events. It claims the gesture at once, so drawing never scrolls the page. Thin black ink on white,
/// with a baseline and a hint while empty. [enabled] false shows the drawing without taking input.
class SignaturePad extends StatefulWidget {
  const SignaturePad({super.key, required this.controller, this.enabled = true, this.hint, this.height = 220});

  final SignatureController controller;
  final bool enabled;
  final String? hint;
  final double height;

  @override
  State<SignaturePad> createState() => _SignaturePadState();
}

class _SignaturePadState extends State<SignaturePad> {
  final Stopwatch _clock = Stopwatch()..start();

  double? _pressure(PointerEvent e) {
    final stylus = e.kind == PointerDeviceKind.stylus || e.kind == PointerDeviceKind.invertedStylus;
    if (!stylus || e.pressureMax <= e.pressureMin) return null;
    return ((e.pressure - e.pressureMin) / (e.pressureMax - e.pressureMin)).clamp(0.0, 1.0);
  }

  bool _accepts(PointerEvent e) => widget.enabled && (e.kind != PointerDeviceKind.mouse || e.buttons & kPrimaryButton != 0);

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return Semantics(
      label: widget.hint,
      child: Container(
        height: widget.height,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: widget.enabled ? AppColors.line : AppColors.faint, width: 1.2),
        ),
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(
          builder: (context, box) {
            c.padSize = Size(box.maxWidth, box.maxHeight);
            return RawGestureDetector(
              // Wins the gesture arena at once: a stroke inside the pad never scrolls the page behind it.
              gestures: {EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(EagerGestureRecognizer.new, (_) {})},
              child: Listener(
                key: const Key('signature-pad'),
                behavior: HitTestBehavior.opaque,
                onPointerDown: (e) {
                  if (_accepts(e)) c.down(e.pointer, e.localPosition, _clock.elapsed, pressure: _pressure(e));
                },
                onPointerMove: (e) {
                  if (widget.enabled) c.move(e.pointer, e.localPosition, _clock.elapsed, pressure: _pressure(e));
                },
                onPointerUp: (e) => c.up(e.pointer),
                onPointerCancel: (e) => c.cancel(e.pointer),
                child: Stack(
                  // The pad's full size, whatever the children: the whole box takes the pen.
                  fit: StackFit.expand,
                  children: [
                    // The baseline, two thirds down.
                    PositionedDirectional(
                      start: 20,
                      end: 20,
                      top: box.maxHeight * 0.7,
                      child: Container(height: 1, color: const Color(0xFFCBD5E1)),
                    ),
                    if (widget.hint != null)
                      ListenableBuilder(
                        listenable: c,
                        builder: (_, _) => c.isEmpty
                            ? Positioned(
                                left: 0,
                                right: 0,
                                top: box.maxHeight * 0.7 - 30,
                                child: Text(
                                  widget.hint!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 15),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    Positioned.fill(
                      child: RepaintBoundary(child: CustomPaint(painter: _InkPainter(c))),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _InkPainter extends CustomPainter {
  _InkPainter(this.controller) : super(repaint: controller);

  final SignatureController controller;

  @override
  void paint(Canvas canvas, Size size) => paintInk(canvas, controller.strokes, const Color(0xFF000000));

  @override
  bool shouldRepaint(_InkPainter old) => old.controller != controller;
}
