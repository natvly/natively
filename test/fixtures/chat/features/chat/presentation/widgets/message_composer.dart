import 'package:natively/natively.dart';

import '../../domain/chat_message.dart';
import '../theme/chat_colors.dart';
import 'composer_control.dart';
import 'reply_preview.dart';

class MessageComposer extends StatefulWidget {
  const MessageComposer({
    super.key,
    required this.reply,
    required this.onCancelReply,
    required this.onSend,
    required this.onUnavailable,
  });

  final ChatMessage? reply;
  final void Function() onCancelReply;
  final bool Function(String) onSend;
  final void Function(String) onUnavailable;

  @override
  State<MessageComposer> createState() => _MessageComposerState();
}

class _MessageComposerState extends State<MessageComposer> {
  final TextEditingController _editor = TextEditingController();
  final FocusNode _focus = FocusNode();
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    _editor.addListener(_updateAction);
  }

  @override
  void dispose() {
    _editor.removeListener(_updateAction);
    _editor.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _updateAction() {
    final hasText = _editor.text.trim().isNotEmpty;
    if (hasText != _hasText) setState(() => _hasText = hasText);
  }

  void _send() {
    final draft = _editor.text;
    if (draft.trim().isEmpty) return;

    if (widget.onSend(draft)) _editor.clear();
  }

  @override
  Widget build(BuildContext context) {
    final colors = ChatColors.of(context);

    return SafeArea(
      top: false,
      child: DecoratedBox(
        decoration: BoxDecoration(color: colors.surface),

        child: Padding(
          padding: const .symmetric(vertical: 2),

          child: Column(
            crossAxisAlignment: .stretch,
            mainAxisSize: .min,

            children: [
              if (widget.reply != null)
                ReplyPreview(
                  key: const ValueKey('reply-preview'),
                  message: widget.reply!,
                  onCancel: widget.onCancelReply,
                ),

              Row(
                key: const ValueKey('composer-editor-row'),
                crossAxisAlignment: .end,

                children: [
                  ComposerControl(
                    label: 'Attachments',
                    material: Icons.add,
                    symbol: SFSymbols.plus,
                    iconSize: 25.5,
                    materialIconSize: 35,
                    onPressed: () => widget.onUnavailable('Attachments'),
                  ),

                  Expanded(
                    child: TextField(
                      key: const ValueKey('message-editor'),
                      style: TextStyle(fontSize: 16, color: colors.text),
                      textCapitalization: .sentences,
                      textInputAction: .newline,
                      keyboardType: .multiline,
                      tapTargetSize: .padded,
                      controller: _editor,
                      focusNode: _focus,
                      minLines: 1,
                      maxLines: 5,

                      decoration: InputDecoration(
                        hintStyle: TextStyle(color: colors.muted),
                        fillColor: colors.editor,
                        isCollapsed: true,
                        filled: true,

                        border: OutlineInputBorder(
                          borderRadius: const .all(.circular(14)),
                          borderSide: BorderSide(
                            color: colors.editorBorder,
                            width: 0.5,
                          ),
                        ),
                        contentPadding: const EdgeInsetsDirectional.fromSTEB(
                          12,
                          5,
                          0,
                          5,
                        ),

                        suffixIcon: ComposerControl(
                          onPressed: () => widget.onUnavailable('Stickers'),
                          material: Icons.sticky_note_2_outlined,
                          symbol: SFSymbols.doc,
                          label: 'Stickers',
                          imageAsset:
                              'assets/icons/sticker-${colors.dark ? 'dark' : 'light'}.png',
                        ),
                      ),
                    ),
                  ),

                  if (!_hasText)
                    ComposerControl(
                      key: const ValueKey('composer-camera'),
                      onPressed: () => widget.onUnavailable('Camera'),
                      material: Icons.camera_alt_outlined,
                      symbol: SFSymbols.camera,
                      label: 'Camera',
                      iconSize: 20,
                      materialIconSize: 27.5,
                      contentPadding: const EdgeInsetsDirectional.only(
                        start: 16,
                      ),
                    ),

                  ComposerControl(
                    key: const ValueKey('composer-trailing-action'),
                    label: _hasText ? 'Send message' : 'Voice message',
                    material: _hasText ? Icons.send : Icons.mic,
                    symbol: _hasText
                        ? SFSymbols.paperplaneFill
                        : SFSymbols.micFill,
                    filled: true,
                    onPressed: _hasText
                        ? _send
                        : () => widget.onUnavailable('Voice messages'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
