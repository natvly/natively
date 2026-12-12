import 'dart:convert';
import 'dart:typed_data';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_framework/src/scheduler.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

class _CaptureForm extends StatelessWidget {
  const _CaptureForm(this.capture);
  final void Function(FormState state) capture;

  @override
  Widget build(BuildContext context) {
    capture(Form.of(context));
    return const SizedBox(width: 1, height: 1);
  }
}

class _CaptureAutofillGroup extends StatelessWidget {
  const _CaptureAutofillGroup(this.capture);
  final void Function(AutofillGroupState state) capture;

  @override
  Widget build(BuildContext context) {
    capture(AutofillGroup.of(context));
    return const SizedBox(width: 1, height: 1);
  }
}

class _Measure extends IntrinsicMeasurementService {
  @override
  MeasurementResult measureParagraph(ParagraphMeasurementRequest request) =>
      measure(request.text);

  @override
  MeasurementResult measure(MeasurementRequest request) =>
      const MeasurementResult(size: Size(160, 32), baseline: 24);

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) =>
      requests.map(measure).toList();
}

void main() {
  group('Form and FormField', () {
    test(
      'registers in build order and validate/save/reset are deterministic',
      () {
        final scheduler = DeterministicScheduler();
        late FormState form;
        late FormFieldState<String> first;
        late FormFieldState<String> second;
        final validationOrder = <String>[];
        final saved = <String?>[];

        final element = Form(
          child: Column(
            children: <Widget>[
              FormField<String>(
                initialValue: 'first',
                validator: (value) {
                  validationOrder.add('first');
                  return value == 'ok' ? null : 'bad first';
                },
                onSaved: saved.add,
                builder: (state) {
                  first = state;
                  return const SizedBox(width: 1, height: 1);
                },
              ),
              FormField<String>(
                initialValue: 'second',
                validator: (value) {
                  validationOrder.add('second');
                  return null;
                },
                onSaved: saved.add,
                builder: (state) {
                  second = state;
                  return const SizedBox(width: 1, height: 1);
                },
              ),
              _CaptureForm((state) => form = state),
            ],
          ),
        ).createElement();
        element.assignScheduler(scheduler);
        element.mount(null, null);

        expect(
          form.fields,
          orderedEquals(<FormFieldState<dynamic>>[first, second]),
        );
        expect(form.validate(), isFalse);
        expect(validationOrder, <String>['first', 'second']);
        expect(first.errorText, 'bad first');

        first.didChange('ok');
        scheduler.flush();
        expect(form.validate(), isTrue);
        form.save();
        expect(saved, <String?>['ok', 'second']);

        form.reset();
        expect(first.value, 'first');
        expect(first.errorText, isNull);
        expect(first.hasInteractedByUser, isFalse);
        expect(second.value, 'second');
      },
    );

    test(
      'autovalidation distinguishes initial, user, and controller changes',
      () {
        final scheduler = DeterministicScheduler();
        late FormState form;
        var validations = 0;
        final controller = TextEditingController(text: 'initial');
        final element = NativeControlRoot(
          child: Form(
            child: Column(
              children: <Widget>[
                TextFormField(
                  controller: controller,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  validator: (value) {
                    validations++;
                    return value == 'valid' ? null : 'invalid';
                  },
                ),
                _CaptureForm((state) => form = state),
              ],
            ),
          ),
        ).createElement();
        element.assignScheduler(scheduler);
        element.mount(null, null);

        expect(validations, 0);
        controller.text = 'changed by app';
        scheduler.flush();
        expect(form.fields.single.value, 'changed by app');
        expect(form.fields.single.hasInteractedByUser, isTrue);
        expect(validations, greaterThan(0));
      },
    );

    test(
      'onUnfocus fails loudly instead of silently behaving as another mode',
      () {
        final element = FormField<String>(
          autovalidateMode: AutovalidateMode.onUnfocus,
          builder: (_) => const SizedBox(),
        ).createElement();
        expect(() => element.mount(null, null), throwsUnsupportedError);
      },
    );

    test('dynamic removal unregisters fields and reinsertion appends', () {
      final firstKey = const ValueKey('first');
      final secondKey = const ValueKey('second');
      late FormState form;
      late FormFieldState<String> first;
      late FormFieldState<String> second;

      Form build({required bool includeFirst}) => Form(
        child: Column(
          children: <Widget>[
            if (includeFirst)
              FormField<String>(
                key: firstKey,
                initialValue: 'first',
                builder: (state) {
                  first = state;
                  return const SizedBox(width: 1, height: 1);
                },
              ),
            FormField<String>(
              key: secondKey,
              initialValue: 'second',
              builder: (state) {
                second = state;
                return const SizedBox(width: 1, height: 1);
              },
            ),
            _CaptureForm((state) => form = state),
          ],
        ),
      );

      final element = build(includeFirst: true).createElement()
        ..mount(null, null);
      final originalSecond = second;
      expect(form.fields, orderedEquals([first, second]));

      element.update(build(includeFirst: false));
      expect(form.fields, orderedEquals([second]));
      expect(second, same(originalSecond));

      element.update(build(includeFirst: true));
      expect(second, same(originalSecond));
      expect(form.fields, orderedEquals([second, first]));
    });

    test(
      'clearError preserves value and compatible rebuild preserves state',
      () {
        const fieldKey = ValueKey('stable-field');
        late FormState form;
        late FormFieldState<String> field;

        Form build(String label) => Form(
          child: Column(
            children: <Widget>[
              FormField<String>(
                key: fieldKey,
                initialValue: 'initial',
                validator: (value) => value == 'valid' ? null : '$label error',
                builder: (state) {
                  field = state;
                  return const SizedBox(width: 1, height: 1);
                },
              ),
              _CaptureForm((state) => form = state),
            ],
          ),
        );

        final element = build('first').createElement()..mount(null, null);
        final originalField = field;
        field.didChange('kept');
        expect(form.validate(), isFalse);
        expect(field.errorText, 'first error');

        form.clearError();
        expect(field.value, 'kept');
        expect(field.errorText, isNull);
        expect(field.hasInteractedByUser, isFalse);

        element.update(build('updated'));
        expect(field, same(originalField));
        expect(field.value, 'kept');
        expect(form.validate(), isFalse);
        expect(field.errorText, 'updated error');
      },
    );

    test(
      'disabled fields skip autovalidation but explicit validation includes them',
      () {
        var validations = 0;
        late FormState form;
        Form(
          autovalidateMode: AutovalidateMode.always,
          child: Column(
            children: <Widget>[
              FormField<String>(
                enabled: false,
                validator: (_) {
                  validations++;
                  return 'disabled error';
                },
                builder: (_) => const SizedBox(width: 1, height: 1),
              ),
              _CaptureForm((state) => form = state),
            ],
          ),
        ).createElement().mount(null, null);

        expect(validations, 0);
        expect(form.validate(), isFalse);
        expect(validations, 1);
        expect(form.validateGranularly(), hasLength(1));
        expect(validations, 2);
      },
    );

    test('always validates initially while interaction mode waits', () {
      var alwaysValidations = 0;
      var interactionValidations = 0;
      Form buildForm() => Form(
        child: Column(
          children: <Widget>[
            FormField<String>(
              autovalidateMode: AutovalidateMode.always,
              validator: (_) {
                alwaysValidations++;
                return null;
              },
              builder: (_) => const SizedBox(width: 1, height: 1),
            ),
            FormField<String>(
              autovalidateMode: AutovalidateMode.onUserInteraction,
              validator: (_) {
                interactionValidations++;
                return null;
              },
              builder: (_) => const SizedBox(width: 1, height: 1),
            ),
          ],
        ),
      );
      final element = buildForm().createElement()..mount(null, null);

      expect(alwaysValidations, 1);
      expect(interactionValidations, 0);
      element.update(buildForm());
      expect(alwaysValidations, greaterThan(1));
      expect(interactionValidations, 0);
    });

    test(
      'form-level onUserInteractionIfError snapshots errors for the whole pass',
      () {
        final scheduler = DeterministicScheduler();
        late FormState form;
        late FormFieldState<String> first;
        var firstValidations = 0;
        var secondValidations = 0;
        final element = Form(
          autovalidateMode: AutovalidateMode.onUserInteractionIfError,
          child: Column(
            children: <Widget>[
              FormField<String>(
                validator: (value) {
                  firstValidations++;
                  return value == 'fixed' ? null : 'first error';
                },
                builder: (state) {
                  first = state;
                  return const SizedBox(width: 1, height: 1);
                },
              ),
              FormField<String>(
                validator: (_) {
                  secondValidations++;
                  return null;
                },
                builder: (_) => const SizedBox(width: 1, height: 1),
              ),
              _CaptureForm((state) => form = state),
            ],
          ),
        ).createElement();
        element.assignScheduler(scheduler);
        element.mount(null, null);

        expect(firstValidations, 0);
        expect(secondValidations, 0);
        expect(form.validate(), isFalse);
        expect(firstValidations, 1);
        expect(secondValidations, 1);

        first.didChange('fixed');
        scheduler.flush();
        expect(first.errorText, isNull);
        expect(firstValidations, 2);
        expect(
          secondValidations,
          2,
          reason: 'A field later in build order must see the pass-start error.',
        );
      },
    );

    test('nullable autovalidate modes normalize to disabled internally', () {
      var validations = 0;
      final element = Form(
        autovalidateMode: null,
        child: FormField<String>(
          autovalidateMode: null,
          validator: (_) {
            validations++;
            return 'error';
          },
          builder: (_) => const SizedBox(width: 1, height: 1),
        ),
      ).createElement()..mount(null, null);

      expect(validations, 0);
      element.update(
        Form(
          autovalidateMode: null,
          child: FormField<String>(
            autovalidateMode: null,
            validator: (_) {
              validations++;
              return 'error';
            },
            builder: (_) => const SizedBox(width: 1, height: 1),
          ),
        ),
      );
      expect(validations, 0);
    });
  });

  group('TextFormField and autofill', () {
    test('finite multiline configuration is validated at construction', () {
      expect(() => TextFormField(maxLines: 0), throwsA(isA<AssertionError>()));
      expect(() => TextFormField(maxLines: -1), throwsA(isA<AssertionError>()));
      expect(() => TextFormField(maxLines: 3), returnsNormally);
      expect(() => TextFormField(maxLines: null), returnsNormally);
    });

    test(
      'programmatic controller changes participate and reset calls onChanged once',
      () {
        final scheduler = DeterministicScheduler();
        final controller = TextEditingController(text: 'captured');
        late FormState form;
        final changed = <String>[];
        final element = NativeControlRoot(
          child: Form(
            child: Column(
              children: <Widget>[
                TextFormField(controller: controller, onChanged: changed.add),
                _CaptureForm((state) => form = state),
              ],
            ),
          ),
        ).createElement();
        element.assignScheduler(scheduler);
        element.mount(null, null);

        controller.text = 'programmatic';
        scheduler.flush();
        expect(form.fields.single.value, 'programmatic');
        expect(changed, isEmpty);

        form.reset();
        expect(controller.text, 'captured');
        expect(changed, <String>['captured']);
      },
    );

    test(
      'controller and initialValue are exclusive and caller owns controller',
      () {
        final controller = TextEditingController(text: 'caller');
        expect(
          () => TextFormField(controller: controller, initialValue: 'invalid'),
          throwsA(isA<AssertionError>()),
        );

        final root = NativeControlRoot(
          child: TextFormField(controller: controller),
        ).createElement()..mount(null, null);
        root.update(const NativeControlRoot(child: SizedBox.shrink()));

        controller.text = 'still caller owned';
        expect(controller.text, 'still caller owned');
        controller.dispose();
      },
    );

    test(
      'switching from an external controller preserves the complete editing value',
      () {
        const fieldKey = ValueKey('controller-transition');
        final external = TextEditingController.fromValue(
          const TextEditingValue(
            text: 'composing',
            selection: TextSelection(baseOffset: 2, extentOffset: 7),
            composing: TextRange(start: 1, end: 8),
          ),
        );
        NativeControlRoot build(TextEditingController? controller) =>
            NativeControlRoot(
              measurementService: _Measure(),
              child: TextFormField(key: fieldKey, controller: controller),
            );

        final root = build(external).createElement()..mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(240.0, 80.0)));
        final before = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final beforeEditor = before.nodes.values.singleWhere(
          (node) => node.viewType == const NativeViewType('UITextField'),
        );

        root.update(build(null));
        owner.flushLayout();
        final after = root.materialiseIncremental(before);
        final afterEditor = after[beforeEditor.id]!;

        expect(afterEditor.id, beforeEditor.id);
        for (final property in const <String>[
          'text',
          'selectionBase',
          'selectionExtent',
          'composingStart',
          'composingEnd',
        ]) {
          expect(
            afterEditor.properties[property],
            beforeEditor.properties[property],
          );
        }
        external.dispose();
      },
    );

    test(
      'emits hints/group identity and retains native editor through validation',
      () {
        final scheduler = DeterministicScheduler();
        final controller = TextEditingController.fromValue(
          const TextEditingValue(
            text: 'editing',
            selection: TextSelection(baseOffset: 1, extentOffset: 5),
            composing: TextRange(start: 0, end: 7),
          ),
        );
        final focusNode = FocusNode();
        late FormState form;
        final root = NativeControlRoot(
          measurementService: _Measure(),
          child: AutofillGroup(
            child: Form(
              child: Column(
                children: <Widget>[
                  TextFormField(
                    controller: controller,
                    focusNode: focusNode,
                    autofillHints: const <String>[
                      AutofillHints.username,
                      AutofillHints.email,
                    ],
                    validator: (_) => 'Required',
                  ),
                  _CaptureForm((state) => form = state),
                ],
              ),
            ),
          ),
        ).createElement();
        root.assignScheduler(scheduler);
        root.mount(null, null);
        focusNode.requestFocus();
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(240, 100)));
        final before = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final editorBefore = before.nodes.values.singleWhere(
          (node) => node.viewType == const NativeViewType('UITextField'),
        );
        expect(
          editorBefore.properties['autofillEnabled'],
          const NativeBoolValue(true),
        );
        expect(
          editorBefore.properties['autofillHints'],
          const NativeStringValue('["username","email"]'),
        );
        expect(
          editorBefore.properties['autofillGroupId'],
          isA<NativeStringValue>(),
        );

        expect(form.validate(), isFalse);
        scheduler.flush();
        owner.flushLayout();
        final after = root.materialiseIncremental(before);
        final editorAfter = after.nodes.values.singleWhere(
          (node) => node.viewType == const NativeViewType('UITextField'),
        );
        expect(editorAfter.id, editorBefore.id);
        for (final property in const <String>[
          'text',
          'selectionBase',
          'selectionExtent',
          'composingStart',
          'composingEnd',
          'isFocused',
        ]) {
          expect(
            editorAfter.properties[property],
            editorBefore.properties[property],
          );
        }
        expect(focusNode.hasFocus, isTrue);
        focusNode.dispose();
        controller.dispose();
      },
    );

    test('TextFormField next and previous traverse eligible form editors', () {
      final firstController = TextEditingController.fromValue(
        const TextEditingValue(
          text: 'first',
          selection: TextSelection.collapsed(offset: 2),
        ),
      );
      final lastController = TextEditingController.fromValue(
        const TextEditingValue(
          text: 'last',
          selection: TextSelection(baseOffset: 1, extentOffset: 3),
        ),
      );
      final firstFocus = FocusNode();
      final disabledFocus = FocusNode();
      final lastFocus = FocusNode();
      bool? lastFocusedOnSubmit;
      final root = NativeControlRoot(
        measurementService: _Measure(),
        child: Form(
          child: Column(
            children: <Widget>[
              TextFormField(
                controller: firstController,
                focusNode: firstFocus,
                autofocus: true,
                textInputAction: TextInputAction.next,
                onFieldSubmitted: (_) {
                  lastFocusedOnSubmit = lastFocus.hasFocus;
                },
              ),
              TextFormField(focusNode: disabledFocus, enabled: false),
              TextFormField(
                controller: lastController,
                focusNode: lastFocus,
                textInputAction: TextInputAction.previous,
              ),
            ],
          ),
        ),
      ).createElement();
      root.mount(null, null);
      root.layoutNode.attach(LayoutOwner());
      root.layoutNode.layout(BoxConstraints.tight(const Size(240, 120)));
      final before = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final editorIds = before.nodes.values
          .where((node) => node.viewType == const NativeViewType('UITextField'))
          .map((node) => node.id)
          .toList(growable: false);
      expect(editorIds, hasLength(3));
      final firstEditorId = editorIds[0];
      final disabledEditorId = editorIds[1];
      final lastEditorId = editorIds[2];

      root.dispatchEvent(
        NativeEventDescriptor(nodeId: firstEditorId, eventType: 'submit'),
        _encodeSubmitPayload('first'),
      );
      final afterNext = root.materialiseIncremental(before);
      expect(root.stagePendingMutations(), <NativeMutation>[
        SetPropertyMutation(
          id: firstEditorId,
          name: 'isFocused',
          value: const NativeBoolValue(false),
        ),
        SetPropertyMutation(
          id: lastEditorId,
          name: 'isFocused',
          value: const NativeBoolValue(true),
        ),
        SetPropertyMutation(
          id: lastEditorId,
          name: 'selectionBase',
          value: const NativeIntValue(1),
        ),
        SetPropertyMutation(
          id: lastEditorId,
          name: 'selectionExtent',
          value: const NativeIntValue(3),
        ),
      ]);
      root.acknowledgePendingMutations();
      expect(firstFocus.hasFocus, isFalse);
      expect(disabledFocus.hasFocus, isFalse);
      expect(lastFocus.hasFocus, isTrue);
      expect(lastFocusedOnSubmit, isTrue);

      root.dispatchEvent(
        NativeEventDescriptor(nodeId: lastEditorId, eventType: 'submit'),
        _encodeSubmitPayload('last'),
      );
      final afterPrevious = root.materialiseIncremental(afterNext);
      expect(root.stagePendingMutations(), <NativeMutation>[
        SetPropertyMutation(
          id: lastEditorId,
          name: 'isFocused',
          value: const NativeBoolValue(false),
        ),
        SetPropertyMutation(
          id: firstEditorId,
          name: 'isFocused',
          value: const NativeBoolValue(true),
        ),
        SetPropertyMutation(
          id: firstEditorId,
          name: 'selectionBase',
          value: const NativeIntValue(2),
        ),
        SetPropertyMutation(
          id: firstEditorId,
          name: 'selectionExtent',
          value: const NativeIntValue(2),
        ),
      ]);
      root.acknowledgePendingMutations();
      expect(firstFocus.hasFocus, isTrue);
      expect(lastFocus.hasFocus, isFalse);
      expect(
        firstController.selection,
        const TextSelection.collapsed(offset: 2),
      );
      expect(
        lastController.selection,
        const TextSelection(baseOffset: 1, extentOffset: 3),
      );
      for (final id in <NativeNodeId>[
        firstEditorId,
        disabledEditorId,
        lastEditorId,
      ]) {
        expect(afterPrevious[id]!.id, before[id]!.id);
      }
    });

    test(
      'null disables, empty enables inference, unknown hints fail loudly',
      () {
        expect(
          const TextField().properties['autofillEnabled'],
          const NativeBoolValue(false),
        );
        expect(
          const TextField(
            autofillHints: <String>[],
          ).properties['autofillHints'],
          const NativeStringValue('[]'),
        );
        expect(
          () => const TextField(autofillHints: <String>['invented']).properties,
          throwsUnsupportedError,
        );
      },
    );

    test('native autofill edit updates controller and form without echo', () {
      final scheduler = DeterministicScheduler();
      final controller = TextEditingController();
      late FormState form;
      final changed = <String>[];
      var validations = 0;
      final root = NativeControlRoot(
        measurementService: _Measure(),
        child: Form(
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            children: <Widget>[
              TextFormField(
                controller: controller,
                autofillHints: const <String>[AutofillHints.email],
                onChanged: changed.add,
                validator: (value) {
                  validations++;
                  return value?.contains('@') ?? false ? null : 'Invalid email';
                },
              ),
              _CaptureForm((state) => form = state),
            ],
          ),
        ),
      ).createElement();
      root.assignScheduler(scheduler);
      root.mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(BoxConstraints.tight(const Size(240, 60)));
      final before = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final editor = before.nodes.values.singleWhere(
        (node) => node.viewType == const NativeViewType('UITextField'),
      );

      root.dispatchEvent(
        NativeEventDescriptor(nodeId: editor.id, eventType: 'edit'),
        _encodeEditPayload('person@example.com', 18, 18, -1, -1),
      );
      scheduler.flush();
      owner.flushLayout();

      expect(controller.text, 'person@example.com');
      expect(controller.selection, const TextSelection.collapsed(offset: 18));
      expect(controller.value.composing, TextRange.empty);
      expect(form.fields.single.value, 'person@example.com');
      expect(form.fields.single.errorText, isNull);
      expect(validations, 1);
      expect(changed, <String>['person@example.com']);
      final after = root.materialiseIncremental(before);
      expect(
        after[editor.id]!.properties['text'],
        const NativeStringValue('person@example.com'),
      );
      expect(
        const NativeDiffer()
            .diff(
              previous: root.captureNativeObservations(before).snapshot,
              next: after,
              changeSet: root.changeSet,
            )
            .mutations,
        isEmpty,
      );
    });

    test(
      'group registration is stable and top-level disposal cancels once',
      () {
        late AutofillGroupState group;
        final root = NativeControlRoot(
          child: AutofillGroup(
            onDisposeAction: AutofillContextAction.cancel,
            child: Column(
              children: <Widget>[
                const TextField(
                  autofillHints: <String>[AutofillHints.username],
                ),
                _CaptureAutofillGroup((state) => group = state),
              ],
            ),
          ),
        ).createElement()..mount(null, null);
        final originalId = group.autofillGroupId;
        expect(group.autofillClients, hasLength(1));

        root.update(
          NativeControlRoot(
            child: AutofillGroup(
              onDisposeAction: AutofillContextAction.cancel,
              child: Column(
                children: <Widget>[
                  const TextField(
                    autofillHints: <String>[AutofillHints.username],
                  ),
                  _CaptureAutofillGroup((state) => group = state),
                ],
              ),
            ),
          ),
        );
        expect(group.autofillGroupId, originalId);
        expect(group.autofillClients, hasLength(1));

        root.update(const NativeControlRoot(child: SizedBox.shrink()));
        expect(root.stagePendingMutations(), <NativeMutation>[
          SetPropertyMutation(
            id: root.nativeId,
            name: 'finishAutofillContext',
            value: const NativeStringValue('cancel'),
          ),
        ]);
      },
    );

    test(
      'group tracks multiple fields and removes disabled autofill clients',
      () {
        late AutofillGroupState group;

        NativeControlRoot build({required bool firstEnabled}) =>
            NativeControlRoot(
              child: AutofillGroup(
                child: Column(
                  children: <Widget>[
                    TextField(
                      key: const ValueKey('first-autofill'),
                      autofillHints: firstEnabled
                          ? const <String>[AutofillHints.givenName]
                          : null,
                    ),
                    const TextField(
                      key: ValueKey('second-autofill'),
                      autofillHints: <String>[AutofillHints.familyName],
                    ),
                    _CaptureAutofillGroup((state) => group = state),
                  ],
                ),
              ),
            );

        final root = build(firstEnabled: true).createElement()
          ..mount(null, null);
        expect(group.autofillClients, hasLength(2));

        root.update(build(firstEnabled: false));
        expect(group.autofillClients, hasLength(1));
      },
    );

    test('only the topmost nested group finishes the native context', () {
      final root = const NativeControlRoot(
        child: AutofillGroup(
          child: AutofillGroup(
            child: TextField(autofillHints: <String>[AutofillHints.password]),
          ),
        ),
      ).createElement()..mount(null, null);

      root.update(const NativeControlRoot(child: SizedBox.shrink()));
      expect(
        root.stagePendingMutations().whereType<SetPropertyMutation>(),
        hasLength(1),
      );
    });
  });
}

Uint8List _encodeEditPayload(
  String text,
  int selectionBase,
  int selectionExtent,
  int composingStart,
  int composingEnd,
) {
  final textBytes = utf8.encode(text);
  final bytes = Uint8List(4 + textBytes.length + 16);
  final data = ByteData.sublistView(bytes);
  data.setUint32(0, textBytes.length, Endian.little);
  bytes.setRange(4, 4 + textBytes.length, textBytes);
  final offset = 4 + textBytes.length;
  data.setInt32(offset, selectionBase, Endian.little);
  data.setInt32(offset + 4, selectionExtent, Endian.little);
  data.setInt32(offset + 8, composingStart, Endian.little);
  data.setInt32(offset + 12, composingEnd, Endian.little);
  return bytes;
}

Uint8List _encodeSubmitPayload(String text) {
  final textBytes = utf8.encode(text);
  final bytes = Uint8List(4 + textBytes.length);
  final data = ByteData.sublistView(bytes);
  data.setUint32(0, textBytes.length, Endian.little);
  bytes.setRange(4, bytes.length, textBytes);
  return bytes;
}
