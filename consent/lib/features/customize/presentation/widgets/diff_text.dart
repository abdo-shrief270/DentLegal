import 'package:dl_core/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/customization_models.dart';

/// A word-level diff in one language: inserted text green and underlined, deleted text red and struck through, the
/// rest as is. Markup characters are shown as typed, so a change to a bullet or to bold is visible too.
class DiffText extends StatelessWidget {
  const DiffText({super.key, required this.ops, required this.lang});

  final List<DiffOp> ops;
  final BlockLanguage lang;

  static TextStyle insertStyle() => TextStyle(
    color: AppColors.green600,
    backgroundColor: AppColors.green50,
    decoration: TextDecoration.underline,
    decorationColor: AppColors.green600,
    decorationThickness: 2,
    fontWeight: FontWeight.w700,
  );

  static TextStyle deleteStyle() => TextStyle(
    color: AppColors.red600,
    backgroundColor: AppColors.red50,
    decoration: TextDecoration.lineThrough,
    decorationColor: AppColors.red600,
    decorationThickness: 2,
  );

  @override
  Widget build(BuildContext context) {
    final base = DefaultTextStyle.of(context).style.copyWith(fontSize: 14.5, height: 1.7, color: AppColors.ink);
    return Directionality(
      textDirection: lang == BlockLanguage.ar ? TextDirection.rtl : TextDirection.ltr,
      child: Text.rich(
        TextSpan(
          style: base,
          children: [
            for (final op in ops)
              TextSpan(
                text: op.text,
                semanticsLabel: switch (op.kind) {
                  DiffOpKind.equal => null,
                  DiffOpKind.insert => '+ ${op.text}',
                  DiffOpKind.delete => '- ${op.text}',
                },
                style: switch (op.kind) {
                  DiffOpKind.equal => null,
                  DiffOpKind.insert => insertStyle(),
                  DiffOpKind.delete => deleteStyle(),
                },
              ),
          ],
        ),
      ),
    );
  }
}
