// Built through the managed Chat target, whose dependencies include the facade.
// ignore: depend_on_referenced_packages
import 'package:natively/natively.dart';

class ParagraphSample extends StatelessWidget {
  const ParagraphSample({
    super.key,
    required this.label,
    required this.mode,
    required this.scale,
    required this.rtl,
    required this.rich,
    this.wrap = false,
    this.height = 40,
  });

  final String label;
  final TextOverflow? mode;
  final double scale;
  final bool rtl;
  final bool rich;
  final bool wrap;
  final double height;

  @override
  Widget build(BuildContext context) {
    const content = 'One\nGarden שלום 👩🏽‍🌾 with friends\nThird paragraph';
    final direction = rtl ? TextDirection.rtl : TextDirection.ltr;
    const style = TextStyle(fontSize: 16, color: Color(0xff172018));
    final scaler = TextScaler.linear(scale);
    final large = scale > 1;
    final allocationHeight = large && height == 40 ? 64.0 : height;

    return SizedBox(
      height: large ? 90 : 70,

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          SizedBox(
            width: 65,

            child: Text(label, style: const TextStyle(fontSize: 12)),
          ),

          Container(
            width: 140,
            height: allocationHeight,
            color: const Color(0xffd8f4d3),

            child: rich
                ? Text.rich(
                    const TextSpan(
                      text: 'One\n',
                      children: [
                        TextSpan(
                          text: 'Garden שלום 👩🏽‍🌾 with friends',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Color(0xffa43d22),
                          ),
                        ),

                        TextSpan(text: '\nThird paragraph'),
                      ],
                    ),
                    style: style,
                    textDirection: direction,
                    textScaler: scaler,
                    softWrap: wrap,
                    overflow: mode,
                  )
                : Text(
                    content,
                    style: style,
                    textDirection: direction,
                    textScaler: scaler,
                    softWrap: wrap,
                    overflow: mode,
                  ),
          ),
        ],
      ),
    );
  }
}
