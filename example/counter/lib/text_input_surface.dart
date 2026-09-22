import 'package:natively/natively.dart';
import 'package:natively_widgets/natively_widgets.dart';

/// Manual Phase 13 acceptance surface for genuine native text input.
///
/// This screen intentionally exercises behaviours that automated unit tests
/// cannot fully prove: platform keyboard/IME behaviour, native selection UI,
/// composing text, focus continuity, and hot-reload retention.
class TextInputAcceptanceSurface extends StatefulWidget {
  const TextInputAcceptanceSurface({super.key});

  @override
  State<TextInputAcceptanceSurface> createState() =>
      _TextInputAcceptanceSurfaceState();
}

class _TextInputAcceptanceSurfaceState
    extends State<TextInputAcceptanceSurface> {
  final _autofocusController = TextEditingController(
    text: 'Autofocus should put the caret here',
  );
  final _selectionController = TextEditingController(
    text: 'Move the caret through A😀B, select text, and try an IME.',
  );
  final _programmaticController = TextEditingController(text: 'Programmatic');
  final _focusGateController = TextEditingController(text: 'Focus gate');
  final _enabledController = TextEditingController(
    text: 'Disable me while focused',
  );
  final _readOnlyController = TextEditingController(text: '12.5');
  final _traitsController = TextEditingController(
    text: 'native keyboard traits',
  );
  final _secureController = TextEditingController(text: 'secret');
  final _defaultDoneController = TextEditingController(text: 'Default Done');
  final _customDoneController = TextEditingController(text: 'Custom Done');
  final _nextController = TextEditingController(text: 'Next retains focus');
  final _multilineController = TextEditingController(
    text: 'This is multiline.\nAdd more lines with Return.',
  );
  final _noneController = TextEditingController(
    text: 'Software keyboard disabled',
  );
  final _selectAllController = TextEditingController(
    text: 'Tap me again and this whole sentence should select.',
  );
  final _swapAController = TextEditingController(text: 'Controller A');
  final _swapBController = TextEditingController(text: 'Controller B');
  final _hotReloadController = TextEditingController(
    text: 'Edit me, move/select the caret, then hot reload.',
  );

  final _autofocusNode = FocusNode(debugLabel: 'autofocus');
  final _selectionNode = FocusNode(debugLabel: 'selection');
  final _focusGateNode = FocusNode(debugLabel: 'focus-gate');
  final _enabledNode = FocusNode(debugLabel: 'enabled');
  final _defaultDoneNode = FocusNode(debugLabel: 'default-done');
  final _customDoneNode = FocusNode(debugLabel: 'custom-done');
  final _nextNode = FocusNode(debugLabel: 'next');
  final _noneNode = FocusNode(debugLabel: 'none');
  final _selectAllNode = FocusNode(debugLabel: 'select-all');
  final _swapANode = FocusNode(debugLabel: 'swap-a');
  final _swapBNode = FocusNode(debugLabel: 'swap-b');
  final _hotReloadNode = FocusNode(debugLabel: 'hot-reload');

  bool _fieldCanRequestFocus = true;
  bool _enabled = true;
  bool _readOnly = false;
  bool _readOnlyUsesNumberKeyboard = false;
  bool _autocorrect = true;
  bool _suggestions = true;
  bool _obscure = true;
  bool _useAlternateBinding = false;

  int _unrelatedRebuilds = 0;
  int _tapCount = 0;
  int _multilineSubmits = 0;

  String _lastChanged = '(none)';
  String _defaultDoneResult = '(submit not triggered yet)';
  String _customCompletionLog = '(submit not triggered yet)';
  String _nextResult = '(submit not triggered yet)';

  bool _statusRefreshScheduled = false;

  List<TextEditingController> get _controllers => [
    _autofocusController,
    _selectionController,
    _programmaticController,
    _focusGateController,
    _enabledController,
    _readOnlyController,
    _traitsController,
    _secureController,
    _defaultDoneController,
    _customDoneController,
    _nextController,
    _multilineController,
    _noneController,
    _selectAllController,
    _swapAController,
    _swapBController,
    _hotReloadController,
  ];

  List<FocusNode> get _focusNodes => [
    _autofocusNode,
    _selectionNode,
    _focusGateNode,
    _enabledNode,
    _defaultDoneNode,
    _customDoneNode,
    _nextNode,
    _noneNode,
    _selectAllNode,
    _swapANode,
    _swapBNode,
    _hotReloadNode,
  ];

  @override
  void initState() {
    super.initState();

    for (final controller in [
      _selectionController,
      _programmaticController,
      _selectAllController,
      _swapAController,
      _swapBController,
      _hotReloadController,
    ]) {
      controller.addListener(_refreshStatus);
    }

    for (final node in _focusNodes) {
      node.addListener(_refreshStatus);
    }
  }

  void _refreshStatus() {
    // Focus/controller notifications can arrive while this State is already
    // rebuilding because a child TextField is mounting or updating. Defer and
    // coalesce this diagnostics-only refresh until that synchronous rebuild
    // stack has completed.
    if (_statusRefreshScheduled || !mounted) return;
    _statusRefreshScheduled = true;
    Future.microtask(() {
      _statusRefreshScheduled = false;
      if (!mounted) return;
      setState(() {});
    });
  }

  @override
  void dispose() {
    for (final controller in [
      _selectionController,
      _programmaticController,
      _selectAllController,
      _swapAController,
      _swapBController,
      _hotReloadController,
    ]) {
      controller.removeListener(_refreshStatus);
    }

    for (final node in _focusNodes) {
      node.removeListener(_refreshStatus);
      node.dispose();
    }

    for (final controller in _controllers) {
      controller.dispose();
    }

    super.dispose();
  }

  String _editingSummary(TextEditingController controller) {
    final value = controller.value;
    return 'selection ${value.selection.baseOffset}..'
        '${value.selection.extentOffset} | composing '
        '${value.composing.start}..${value.composing.end} | '
        '${value.text.length} UTF-16 code units';
  }

  Widget _title(String text) {
    return Text(
      text,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
    );
  }

  Widget _hint(String text) {
    return Text(text, style: const TextStyle(fontSize: 12));
  }

  Widget _status(String text) {
    return Container(
      padding: const EdgeInsets.all(8),
      color: const Color(0xFFF1F3F5),
      child: Text(text, style: const TextStyle(fontSize: 12)),
    );
  }

  Widget _singleLineField(TextField field) {
    return SizedBox(height: 52, child: field);
  }

  Widget _button(String title, VoidCallback onPressed) {
    return SizedBox(
      height: 40,
      child: Button(title: title, onPressed: onPressed),
    );
  }

  Widget _twoButtons(
    String firstTitle,
    VoidCallback firstAction,
    String secondTitle,
    VoidCallback secondAction,
  ) {
    return Row(
      children: [
        Expanded(child: _button(firstTitle, firstAction)),
        const SizedBox(width: 8),
        Expanded(child: _button(secondTitle, secondAction)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeSwapController = _useAlternateBinding
        ? _swapBController
        : _swapAController;
    final activeSwapNode = _useAlternateBinding ? _swapBNode : _swapANode;

    return SafeArea(
      child: SingleChildScrollView(
        keyboardDismissBehavior: .onDrag,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Phase 13: Native Text Input Manual Acceptance',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            _hint(
              'Run this entire screen on both iOS and Android. The controls '
              'below are genuine UITextField / UITextView / EditText controls.',
            ),
            const SizedBox(height: 20),

            _title('1. Autofocus + genuine native keyboard'),
            _hint(
              'On a cold launch this field should immediately own focus and '
              'show the platform keyboard. Type normal text and emoji.',
            ),
            const SizedBox(height: 6),
            _singleLineField(
              TextField(
                controller: _autofocusController,
                focusNode: _autofocusNode,
                autofocus: true,
                style: TextStyle(fontSize: 20),
                decoration: const InputDecoration(hintText: 'Autofocus target'),
                onChanged: (value) {
                  setState(() {
                    _lastChanged = value;
                  });
                },
              ),
            ),
            _status(
              'focused=${_autofocusNode.hasFocus} | '
              'last onChanged="$_lastChanged"',
            ),
            const SizedBox(height: 20),

            _title('2. Native caret, selection, UTF-16 + IME composition'),
            _hint(
              'Move only the caret, select the emoji in A😀B, drag selection '
              'handles, and type with a predictive/composing keyboard. The '
              'selection/composing numbers below must update even when the text '
              'itself did not change.',
            ),
            const SizedBox(height: 6),
            _singleLineField(
              TextField(
                controller: _selectionController,
                focusNode: _selectionNode,
                decoration: const InputDecoration(
                  hintText: 'Selection / composition probe',
                ),
              ),
            ),
            _status(_editingSummary(_selectionController)),
            const SizedBox(height: 20),

            _title('3. Programmatic UTF-16 selection + composing restoration'),
            _hint(
              'The first button must select exactly 😀 in A😀B. The second '
              'installs a composing range over "ell" in hello. It must not '
              'crash, jump to invalid offsets, or emit a feedback loop.',
            ),
            const SizedBox(height: 6),
            _singleLineField(
              TextField(
                controller: _programmaticController,
                textInputAction: .done,
                decoration: const InputDecoration(
                  hintText: 'Programmatic editing state',
                ),
              ),
            ),
            const SizedBox(height: 8),
            _twoButtons(
              'Select 😀 in A😀B',
              () {
                _programmaticController.value = const TextEditingValue(
                  text: 'A😀B',
                  selection: TextSelection(baseOffset: 1, extentOffset: 3),
                );
              },
              'Compose "ell"',
              () {
                _programmaticController.value = const TextEditingValue(
                  text: 'hello',
                  selection: TextSelection.collapsed(offset: 3),
                  composing: TextRange(start: 1, end: 4),
                );
              },
            ),
            const SizedBox(height: 8),
            _button(
              'Clear composing range',
              _programmaticController.clearComposing,
            ),
            const SizedBox(height: 8),
            _status(_editingSummary(_programmaticController)),
            const SizedBox(height: 20),

            _title('4. FocusNode + canRequestFocus gates'),
            _hint(
              'Request/unfocus must control the real native responder. Turn '
              'either gate off while focused: focus must clear and another '
              'request must do nothing until the gate is restored.',
            ),
            const SizedBox(height: 6),
            _singleLineField(
              TextField(
                controller: _focusGateController,
                focusNode: _focusGateNode,
                canRequestFocus: _fieldCanRequestFocus,
              ),
            ),
            const SizedBox(height: 8),
            _twoButtons(
              'Request focus',
              _focusGateNode.requestFocus,
              'Unfocus',
              _focusGateNode.unfocus,
            ),
            const SizedBox(height: 8),
            _twoButtons(
              _fieldCanRequestFocus
                  ? 'TextField gate: ON'
                  : 'TextField gate: OFF',
              () {
                setState(() {
                  _fieldCanRequestFocus = !_fieldCanRequestFocus;
                });
              },
              _focusGateNode.canRequestFocus
                  ? 'FocusNode gate: ON'
                  : 'FocusNode gate: OFF',
              () {
                _focusGateNode.canRequestFocus =
                    !_focusGateNode.canRequestFocus;
                setState(() {});
              },
            ),
            const SizedBox(height: 8),
            _status(
              'focused=${_focusGateNode.hasFocus} | '
              'TextField.canRequestFocus=$_fieldCanRequestFocus | '
              'FocusNode.canRequestFocus=${_focusGateNode.canRequestFocus}',
            ),
            const SizedBox(height: 20),

            _title('5. enabled=false must clear and block focus'),
            _hint(
              'Focus the field, then disable it. Focus must clear immediately. '
              'Tapping/requesting focus while disabled must not work. Re-enable '
              'it and native editing must return.',
            ),
            const SizedBox(height: 6),
            _singleLineField(
              TextField(
                controller: _enabledController,
                focusNode: _enabledNode,
                enabled: _enabled,
              ),
            ),
            const SizedBox(height: 8),
            _twoButtons(
              _enabled ? 'Disable field' : 'Enable field',
              () {
                setState(() {
                  _enabled = !_enabled;
                });
              },
              'Request focus',
              _enabledNode.requestFocus,
            ),
            const SizedBox(height: 8),
            _status('enabled=$_enabled | focused=${_enabledNode.hasFocus}'),
            const SizedBox(height: 20),

            _title('6. Read-only survives keyboard-trait rebuilds'),
            _hint(
              'Focus/type while editable. Turn read-only ON, then switch the '
              'keyboard type while it remains read-only. It must still reject '
              'edits. Turn read-only OFF and editing must work again.',
            ),
            const SizedBox(height: 6),
            _singleLineField(
              TextField(
                controller: _readOnlyController,
                readOnly: _readOnly,
                keyboardType: _readOnlyUsesNumberKeyboard
                    ? const TextInputType.numberWithOptions(
                        signed: true,
                        decimal: true,
                      )
                    : TextInputType.text,
              ),
            ),
            const SizedBox(height: 8),
            _twoButtons(
              _readOnly ? 'Read-only: ON' : 'Read-only: OFF',
              () {
                setState(() {
                  _readOnly = !_readOnly;
                });
              },
              _readOnlyUsesNumberKeyboard
                  ? 'Keyboard: signed/decimal'
                  : 'Keyboard: text',
              () {
                setState(() {
                  _readOnlyUsesNumberKeyboard = !_readOnlyUsesNumberKeyboard;
                });
              },
            ),
            const SizedBox(height: 20),

            _title('7. Autocorrect, suggestions + capitalisation traits'),
            _hint(
              'On Android, toggle both and confirm the IME traits change '
              'without corrupting editability. On iOS, suggestions follow the '
              'platform autocorrection relationship rather than acting as an '
              'independent switch.',
            ),
            const SizedBox(height: 6),
            _singleLineField(
              TextField(
                controller: _traitsController,
                textCapitalization: TextCapitalization.words,
                autocorrect: _autocorrect,
                enableSuggestions: _suggestions,
                decoration: const InputDecoration(
                  hintText: 'type several words',
                ),
              ),
            ),
            const SizedBox(height: 8),
            _twoButtons(
              _autocorrect ? 'Autocorrect: ON' : 'Autocorrect: OFF',
              () {
                setState(() {
                  _autocorrect = !_autocorrect;
                });
              },
              _suggestions ? 'Suggestions: ON' : 'Suggestions: OFF',
              () {
                setState(() {
                  _suggestions = !_suggestions;
                });
              },
            ),
            const SizedBox(height: 20),

            _title('8. Secure native entry'),
            _hint(
              'Toggle obscureText while focused. The same native editor should '
              'remain alive, the keyboard should stay usable, and the text '
              'should switch between secure and visible presentation.',
            ),
            const SizedBox(height: 6),
            _singleLineField(
              TextField(
                controller: _secureController,
                obscureText: _obscure,
                autocorrect: false,
                enableSuggestions: false,
                keyboardType: TextInputType.visiblePassword,
              ),
            ),
            const SizedBox(height: 8),
            _button(_obscure ? 'Show secure text' : 'Obscure text', () {
              setState(() {
                _obscure = !_obscure;
              });
            }),
            const SizedBox(height: 20),

            _title('9. Default Done completion'),
            _hint(
              'Press the native Done action. With no custom '
              'onEditingComplete, composing must clear and focus must already '
              'be false by the time onSubmitted runs.',
            ),
            const SizedBox(height: 6),
            _singleLineField(
              TextField(
                controller: _defaultDoneController,
                focusNode: _defaultDoneNode,
                textInputAction: TextInputAction.done,
                onSubmitted: (value) {
                  setState(() {
                    _defaultDoneResult =
                        'submitted="$value" | '
                        'focusDuringSubmit=${_defaultDoneNode.hasFocus} | '
                        'composing=${_defaultDoneController.value.composing.start}'
                        '..${_defaultDoneController.value.composing.end}';
                  });
                },
              ),
            ),
            _status(_defaultDoneResult),
            const SizedBox(height: 20),

            _title('10. Custom onEditingComplete ordering'),
            _hint(
              'Press Done. Expected order is complete -> submit. Because a '
              'custom completion callback replaces the default completion, '
              'focus should remain unless your callback explicitly unfocuses.',
            ),
            const SizedBox(height: 6),
            _singleLineField(
              TextField(
                controller: _customDoneController,
                focusNode: _customDoneNode,
                textInputAction: TextInputAction.done,
                onEditingComplete: () {
                  setState(() {
                    _customCompletionLog =
                        'complete(focus=${_customDoneNode.hasFocus})';
                  });
                },
                onSubmitted: (value) {
                  setState(() {
                    _customCompletionLog =
                        '$_customCompletionLog -> '
                        'submit(focus=${_customDoneNode.hasFocus})';
                  });
                },
              ),
            ),
            const SizedBox(height: 8),
            _button('Clear completion log', () {
              setState(() {
                _customCompletionLog = '(submit not triggered yet)';
              });
            }),
            const SizedBox(height: 8),
            _status(_customCompletionLog),
            const SizedBox(height: 20),

            _title('11. Next action intentionally retains focus'),
            _hint(
              'Press Next. Phase 13 has no fake focus-traversal tree, so the '
              'field should remain focused and the keyboard should stay open.',
            ),
            const SizedBox(height: 6),
            _singleLineField(
              TextField(
                controller: _nextController,
                focusNode: _nextNode,
                textInputAction: TextInputAction.next,
                onSubmitted: (value) {
                  setState(() {
                    _nextResult =
                        'submitted="$value" | focused=${_nextNode.hasFocus}';
                  });
                },
              ),
            ),
            _status(_nextResult),
            const SizedBox(height: 20),

            _title('12. Multiline native editor + newline semantics'),
            _hint(
              'Press Return several times. Newlines must be inserted as native '
              'edits. onSubmitted must stay at zero for multiline newline. '
              'There is intentionally no hintText here because the genuine '
              'UITextView path has no native placeholder property.',
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 120,
              child: TextField(
                controller: _multilineController,
                maxLines: null,
                textInputAction: TextInputAction.newline,
                onSubmitted: (_) {
                  setState(() {
                    _multilineSubmits++;
                  });
                },
              ),
            ),
            _status(
              'multiline submit count=$_multilineSubmits '
              '(expected 0 while inserting newlines)',
            ),
            const SizedBox(height: 20),

            _title('13. TextInputType.none'),
            _hint(
              'Tap this field. It should gain native focus but the software '
              'keyboard should not appear. A hardware keyboard may still edit '
              'according to platform policy.',
            ),
            const SizedBox(height: 6),
            _singleLineField(
              TextField(
                controller: _noneController,
                focusNode: _noneNode,
                keyboardType: TextInputType.none,
              ),
            ),
            _status('focused=${_noneNode.hasFocus}'),
            const SizedBox(height: 20),

            _title('14. selectAllOnFocus + onTap'),
            _hint(
              'Focus another field, then tap this one. The full value should '
              'be selected natively. Each tap must also increment onTap.',
            ),
            const SizedBox(height: 6),
            _singleLineField(
              TextField(
                controller: _selectAllController,
                focusNode: _selectAllNode,
                selectAllOnFocus: true,
                onTap: () {
                  setState(() {
                    _tapCount++;
                  });
                },
              ),
            ),
            _status(
              'tap count=$_tapCount | ${_editingSummary(_selectAllController)}',
            ),
            const SizedBox(height: 20),

            _title('15. Replace external controller + FocusNode while focused'),
            _hint(
              'Focus this field and keep the keyboard open, then swap bindings. '
              'The logical focus should transfer from A to B (or back) without '
              'dropping native focus or recreating the editor.',
            ),
            const SizedBox(height: 6),
            _singleLineField(
              TextField(
                controller: activeSwapController,
                focusNode: activeSwapNode,
              ),
            ),
            const SizedBox(height: 8),
            _button(
              _useAlternateBinding
                  ? 'Swap back to controller/focus A'
                  : 'Swap to controller/focus B',
              () {
                setState(() {
                  _useAlternateBinding = !_useAlternateBinding;
                });
              },
            ),
            const SizedBox(height: 8),
            _status(
              'active=${_useAlternateBinding ? 'B' : 'A'} | '
              'A focus=${_swapANode.hasFocus} | '
              'B focus=${_swapBNode.hasFocus}',
            ),
            const SizedBox(height: 20),

            _title('16. Parent rebuild while actively editing'),
            _hint(
              'Put the caret in one of the fields above or below, select text '
              'or start composing, then tap this. Native focus, selection, '
              'composition and keyboard must survive an unrelated parent rebuild.',
            ),
            const SizedBox(height: 8),
            _button('Rebuild parent (#$_unrelatedRebuilds)', () {
              setState(() {
                _unrelatedRebuilds++;
              });
            }),
            const SizedBox(height: 20),

            _title('17. Hot reload retention'),
            _hint(
              'Type a unique value, move the caret, select a range and keep this '
              'field focused. Trigger hot reload from the terminal. Text, '
              'selection, focus and the native editor/keyboard should remain '
              'stable after reassembly.',
            ),
            const SizedBox(height: 6),
            _singleLineField(
              TextField(
                controller: _hotReloadController,
                focusNode: _hotReloadNode,
                decoration: const InputDecoration(
                  hintText: 'Hot reload retention probe',
                ),
              ),
            ),
            _status(
              'focused=${_hotReloadNode.hasFocus} | '
              '${_editingSummary(_hotReloadController)}',
            ),
            const SizedBox(height: 28),

            Container(
              padding: const EdgeInsets.all(12),
              color: const Color(0xFFE8F5E9),
              child: const Text(
                'PASS CRITERIA: no crashes, no duplicate text events, no '
                'selection jumps, no unexpected keyboard dismissal, no stale '
                'read-only state, and behaviour matches every expectation '
                'written above on both iOS and Android.',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}
