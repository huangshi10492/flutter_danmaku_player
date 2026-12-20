import 'package:material_ui/material_ui.dart';

class SmartEllipsisText extends StatelessWidget {
  const SmartEllipsisText(
    this.data, {
    super.key,
    this.preserveLast = 0,
    this.style,
    this.maxLines = 1,
  });
  static const String ellipsis = '...';
  final String data;
  final int preserveLast;
  final TextStyle? style;
  final int maxLines;

  Widget plainText(String text) => Text(text, style: style, maxLines: maxLines);

  @override
  Widget build(BuildContext context) {
    final effectiveStyle = DefaultTextStyle.of(context).style.merge(style);
    final dataLength = data.characters.length;
    final canSmartEllipsis = dataLength > preserveLast;
    if (!canSmartEllipsis) return plainText(data);
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        if (!maxWidth.isFinite || maxWidth <= 0) return plainText(data);
        bool fits(String text) {
          final painter = TextPainter(
            text: TextSpan(text: text, style: effectiveStyle),
            maxLines: maxLines,
            textDirection: Directionality.of(context),
          );
          painter.layout(maxWidth: maxWidth);
          final ok = !painter.didExceedMaxLines;
          painter.dispose();
          return ok;
        }

        if (fits(data)) return plainText(data);
        final chars = data.characters.toList();
        final trailingCount = preserveLast.clamp(0, chars.length);
        final head = chars.sublist(0, chars.length - trailingCount);
        final trailing = chars.sublist(chars.length - trailingCount).join();
        if (!fits('$ellipsis$trailing')) return plainText(data);
        var lo = 0;
        var hi = head.length;
        var best = 0;
        while (lo <= hi) {
          final mid = (lo + hi) >> 1;
          final candidate = '${head.take(mid).join()}$ellipsis$trailing';
          if (fits(candidate)) {
            best = mid;
            lo = mid + 1;
          } else {
            hi = mid - 1;
          }
        }
        final prefix = head.take(best).join();
        return plainText('$prefix$ellipsis$trailing');
      },
    );
  }
}
