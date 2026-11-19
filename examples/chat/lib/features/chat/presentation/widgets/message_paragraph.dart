import 'dart:math' as math;

import 'package:natively/natively.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_widgets/natively_widgets.dart'
    show MultiChildLayoutWidget;

import '../../domain/chat_message.dart';
import '../theme/chat_colors.dart';
import 'message_status.dart';

class MessageParagraph extends StatelessWidget {
  const MessageParagraph({super.key, required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final colors = ChatColors.of(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(8, message.quote == null ? 3 : 0, 8, 0),

      child: _MessageParagraphLayout(
        direction: Directionality.of(context),

        children: [
          SelectableText(
            message.text,
            enableInteractiveSelection: false,
            textAlign: .start,
            style: TextStyle(fontSize: 16, color: colors.text),
          ),

          MessageStatus(message: message),
        ],
      ),
    );
  }
}

class _MessageParagraphLayout extends MultiChildLayoutWidget {
  const _MessageParagraphLayout({
    required this.direction,
    required super.children,
  });

  final TextDirection direction;

  @override
  LayoutNode createLayoutNode() => _MessageParagraphLayoutNode(direction);

  @override
  void updateLayoutNode(
    BuildContext context,
    covariant _MessageParagraphLayoutNode node,
  ) {
    node.direction = direction;
  }
}

class _MessageParagraphLayoutNode extends MultiChildLayoutNode {
  _MessageParagraphLayoutNode(this._direction);

  static const _gap = 6.0;
  TextDirection _direction;

  set direction(TextDirection value) {
    if (_direction == value) return;
    _direction = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(LayoutNode child) {
    if (child.parentData is! BoxParentData) child.parentData = BoxParentData();
  }

  @override
  void performLayout() {
    final incoming = constraints!;
    if (!incoming.hasBoundedWidth) {
      throw StateError('A Chat message requires bounded width.');
    }

    final body = children[0];
    if (body is! NativeParagraphLayoutNode) {
      throw StateError('A Chat message requires native paragraph measurement.');
    }

    final footer = children[1];
    final loose = BoxConstraints(maxWidth: incoming.maxWidth);
    body.layout(loose, parentUsesSize: true);
    footer.layout(loose, parentUsesSize: true);

    final ltr = _direction == TextDirection.ltr;
    final occupied = ltr
        ? body.paragraph.right
        : math.max(0, body.size.width - body.paragraph.left);
    final naturalWidth = math.max(body.size.width, footer.size.width);
    final inlineWidth = math.max(
      naturalWidth,
      occupied + _gap + footer.size.width,
    );
    final width = incoming.constrainWidth(inlineWidth);
    body.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);

    final line = body.paragraph;
    final fits = ltr
        ? line.right + _gap <= width - footer.size.width
        : footer.size.width + _gap <= line.left;
    final footerBaseline = footer.alphabeticBaseline;
    final inlineY = footerBaseline == null
        ? line.bottom - footer.size.height
        : line.baseline - footerBaseline;

    var y = inlineY;
    if (!fits || inlineY < 0) {
      final wrappedWidth = incoming.constrainWidth(naturalWidth);
      body.layout(
        BoxConstraints.tightFor(width: wrappedWidth),
        parentUsesSize: true,
      );
      y = body.size.height + _gap;
    }

    final actualWidth = body.size.width;
    (body.parentData as BoxParentData).offset = Offset.zero;
    (footer.parentData as BoxParentData).offset = Offset(
      ltr ? actualWidth - footer.size.width : 0,
      y,
    );
    size = incoming.constrain(
      Size(actualWidth, math.max(body.size.height, y + footer.size.height)),
    );
  }
}
