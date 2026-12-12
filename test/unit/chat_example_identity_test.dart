import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

// ignore: avoid_relative_lib_imports
import '../../examples/chat/lib/features/chat/data/in_memory_conversation.dart';
// ignore: avoid_relative_lib_imports
import '../../examples/chat/lib/features/chat/domain/chat_message.dart';
// ignore: avoid_relative_lib_imports
import '../../examples/chat/lib/features/chat/domain/conversation_repository.dart';
// ignore: avoid_relative_lib_imports
import '../../examples/chat/lib/features/chat/presentation/chat_controller.dart';
// ignore: avoid_relative_lib_imports
import '../../examples/chat/lib/features/chat/presentation/chat_screen.dart';
// ignore: avoid_relative_lib_imports
import '../../examples/chat/lib/features/chat/presentation/widgets/chat_call_icon.dart';
// ignore: avoid_relative_lib_imports
import '../../examples/chat/lib/features/chat/presentation/widgets/chat_options.dart';
// ignore: avoid_relative_lib_imports
import '../../examples/chat/lib/features/chat/presentation/widgets/contact_header.dart';
// ignore: avoid_relative_lib_imports
import '../../examples/chat/lib/features/chat/presentation/widgets/day_separator.dart';
// ignore: avoid_relative_lib_imports
import '../../examples/chat/lib/features/chat/presentation/widgets/message_bubble.dart';
// ignore: avoid_relative_lib_imports
import '../../examples/chat/lib/features/chat/presentation/widgets/message_list.dart';

import '../fixtures/chat_history_fixture.dart';

class _Measurement extends IntrinsicMeasurementService {
  _Measurement({this.variable = false, this.lineHeight = 20});

  final bool variable;
  final double lineHeight;

  @override
  MeasurementResult measure(MeasurementRequest request) {
    final lines = variable ? request.content.split('\n').length : 1;

    return MeasurementResult(size: Size(40, lines * lineHeight));
  }

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) =>
      requests.map(measure).toList();

  @override
  List<MeasurementResult> measureParagraphBatch(
    List<ParagraphMeasurementRequest> requests,
  ) {
    return requests.map((request) {
      final text = request.text;
      final lines = variable ? text.content.split('\n').length : 1;
      final height = lines * lineHeight;
      final width = text.maxWidth.clamp(0.0, 40.0);
      final rightAligned = request.direction == TextDirection.rtl;
      final left = rightAligned ? text.maxWidth - width : 0.0;

      return MeasurementResult(
        size: Size(width, height),
        baseline: 15,
        paragraph: NativeParagraphMetrics(
          left: left,
          right: left + width,
          top: height - lineHeight,
          bottom: height,
          baseline: height - 5,
          direction: request.direction,
        ),
      );
    }).toList();
  }

  @override
  List<MeasurementResult> measureButtonBatch(
    List<ConfiguredButtonMeasurementRequest> requests,
  ) =>
      requests.map((_) => const MeasurementResult(size: Size(48, 48))).toList();

  @override
  MeasurementResult measureAppBar(StaticAppBarMeasurementRequest request) =>
      MeasurementResult(size: Size(request.width, 64));
}

class _Consumer implements MutationConsumer {
  @override
  void consume(MutationBatch batch) {}
}

class _CountingConversation extends InMemoryConversation {
  int sendCalls = 0;
  int messageReads = 0;

  @override
  List<ChatMessage> get messages {
    messageReads++;
    return super.messages;
  }

  @override
  bool send(String draft, {ChatMessage? quote}) {
    sendCalls++;
    return super.send(draft, quote: quote);
  }
}

class _ChatFixture {
  _ChatFixture({
    ConversationRepository? repository,
    bool variable = false,
    double lineHeight = 20,
    int menuVersion = 2,
  }) : conversation = ChatController(repository ?? InMemoryConversation()) {
    root =
        NativeControlRoot(
            measurementService: _Measurement(
              variable: variable,
              lineHeight: lineHeight,
            ),

            child: Directionality(
              textDirection: TextDirection.ltr,

              child: MediaQuery(
                data: const MediaQueryData(size: Size(400, 800)),

                child: Theme(
                  data: const ThemeData(brightness: Brightness.light),

                  child: ChatScreen(controller: conversation),
                ),
              ),
            ),
          ).createElement()
          ..assignScheduler(engine.dirtyQueue)
          ..updateMeasurementContext(
            ConfiguredButtonMeasurementContext(
              platform: 2,
              mappingVersion: 3,
              osMajorVersion: 36,
              osMinorVersion: 0,
              osPatchVersion: 0,
              metricContextSerial: 7,
              density: 2,
              locale: 'en',
              resourceIdentity: 'chat-test',
              appBarMenuVersion: menuVersion,
              scrollKeyboardDismissalVersion: 1,
              appBarButtonHostingVersion: 1,
              appBarSubtreeVersion: 3,
              appBarContentVersion: 1,
              staticAppBarMeasurementVersion: 4,
              nativeButtonTypographyVersion: 1,
              nativeButtonIconMetricsVersion: 1,
              nativeImageVersion: 1,
              decorationImageStretchVersion: 1,
              paragraphMetricsVersion: 1,
            ),
          )
          ..mount(null, null);
    engine.rootElement = root;
    engine.materializer = DelegateNativeTreeMaterializer(
      root.materialise,
      materialiseIncrementalCallback: (_, previous) =>
          NativeMaterializationResult(
            snapshot: root.materialiseIncremental(previous),
            changeSet: root.changeSet,
          ),
    );
    owner.rootNode = root.layoutNode;
    owner.stageRootConstraints(BoxConstraints.tight(const Size(400, 800)));
    engine.flush();
  }

  final ChatController conversation;
  final owner = LayoutOwner();
  late final engine = NativelyEngine(layoutOwner: owner, consumer: _Consumer());
  late final NativeControlRootElement root;

  List<Element> get elements {
    final result = <Element>[];
    void visit(Element element) {
      result.add(element);
      element.visitChildren(visit);
    }

    visit(root);
    return result;
  }

  Element keyed(String key) =>
      elements.singleWhere((e) => e.widget.key == ValueKey(key));

  TextField get editor => keyed('message-editor').widget as TextField;

  NativeNode get inputNode => engine.committedSnapshot.nodes.values.singleWhere(
    (node) => node.viewType.value == 'NativelyTextView',
  );

  IconButton? control(String label) => elements
      .map((element) => element.widget)
      .whereType<IconButton>()
      .where((button) => button.tooltip == label)
      .firstOrNull;

  double messageTop(String text) {
    final nodes = engine.committedSnapshot.nodes;
    final scroll = elements.whereType<LazyScrollViewElement>().single;
    var node = nodes.values.firstWhere((node) {
      final value = node.properties['text'];
      return value == NativeValue.string(text) ||
          (value is NativeAttributedTextValue &&
              value.value.text.startsWith('$text\u2066'));
    });
    var top = node.frame.top;

    while (node.parentId != scroll.nativeId) {
      node = nodes[node.parentId]!;
      top += node.frame.top;
    }

    // The chat history is a forward list: content y minus the scroll offset.
    return top - scroll.pixels;
  }

  void scrollTo(double offset) {
    final list = keyed('chat-history').widget as ListView;
    list.controller!.jumpTo(offset);
    engine.flush();
    root.takePendingMutations();
    root.acknowledgePendingMutations();
  }

  void icon(String label) {
    final widget = elements
        .map((e) => e.widget)
        .whereType<IconButton>()
        .singleWhere((w) => w.tooltip == label);
    widget.onPressed!();
    engine.flush();
  }

  void refresh() {
    final screen =
        elements.firstWhere((e) => e.widget is ChatScreen) as StatefulElement;
    screen.state.setState(() {});
    engine.flush();
  }

  void brightness(Brightness value) {
    final element =
        elements.singleWhere((e) => e.widget is Theme) as InheritedElement;
    final theme = element.widget as Theme;
    element.update(
      Theme(
        data: ThemeData(brightness: value),
        child: theme.child,
      ),
    );
    engine.flush();
  }

  void keyboardInset(double bottom) {
    final element =
        elements.firstWhere((e) => e.widget is MediaQuery) as InheritedElement;
    final media = element.widget as MediaQuery;
    element.update(
      MediaQuery(
        data: media.data.copyWith(viewInsets: EdgeInsets.only(bottom: bottom)),
        child: media.child,
      ),
    );
    engine.flush();
  }

  void safePadding(EdgeInsets padding) {
    final element =
        elements.firstWhere((e) => e.widget is MediaQuery) as InheritedElement;
    final media = element.widget as MediaQuery;

    element.update(
      MediaQuery(
        data: media.data.copyWith(padding: padding),
        child: media.child,
      ),
    );
    engine.flush();
  }

  void resizeViewport(Size size) {
    final element =
        elements.firstWhere((e) => e.widget is MediaQuery) as InheritedElement;
    final media = element.widget as MediaQuery;

    owner.stageRootConstraints(BoxConstraints.tight(size));
    element.update(
      MediaQuery(
        data: media.data.copyWith(size: size),
        child: media.child,
      ),
    );
    engine.flush();
  }
}

void main() {
  test('iOS 16 Chat keeps one native menu with its labeled phone trigger', () {
    final actions = <String>[];
    final root = NativeControlRoot(
      measurementService: _Measurement(),

      child: AppBar(
        actions: [
          ChatOptions(
            showOptionsLabel: true,
            onOpen: () {},
            onCall: () => actions.add('call'),
            onDetails: () => actions.add('details'),
            onDevelopment: () => actions.add('development'),
          ),
        ],
      ),
    ).createElement();
    root.updateMeasurementContext(
      const ConfiguredButtonMeasurementContext(
        platform: 1,
        mappingVersion: 9,
        osMajorVersion: 16,
        osMinorVersion: 0,
        osPatchVersion: 0,
        metricContextSerial: 7,
        density: 2,
        locale: 'en',
        resourceIdentity: 'chat-test',
        appBarMenuVersion: 6,
        appBarButtonHostingVersion: 1,
        appBarSubtreeVersion: 2,
        appBarContentVersion: 4,
        staticAppBarMeasurementVersion: 4,
        nativeButtonTypographyVersion: 1,
        nativeButtonIconMetricsVersion: 1,
      ),
    );
    root.mount(null, null);
    addTearDown(() {
      root.deactivate();
      root.unmount();
    });

    final widgets = <Widget>[];
    void visit(Element element) {
      widgets.add(element.widget);
      element.visitChildren(visit);
    }

    visit(root);
    expect(widgets.whereType<MenuAnchor>(), hasLength(1));
    final trigger = widgets.whereType<TextButton>().single;
    expect(trigger.onPressed, isNotNull);
    expect(widgets.whereType<Icon>().single.sfSymbol, SFSymbols.phone);
    expect(
      widgets.whereType<Text>().map((text) => text.data),
      contains('Options'),
    );
    expect(widgets.whereType<ChatCallIcon>(), isEmpty);

    final rows = widgets.whereType<MenuItemButton>();
    expect(rows.map((row) => (row.child as Text).data), [
      'Voice call',
      'Chat details',
      'Development tools',
    ]);
    for (final row in rows) {
      row.onPressed!();
    }
    expect(actions, ['call', 'details', 'development']);
  });

  test('contact labels retain one line and explicit overflow handling', () {
    final fixture = _ChatFixture();
    addTearDown(() {
      fixture.root.deactivate();
      fixture.root.unmount();
    });
    final header = fixture.elements.singleWhere(
      (element) => element.widget is ContactHeader,
    );
    final labels = <Text>[];
    void visit(Element element) {
      if (element.widget case final Text text
          when text.data == 'Robin Oak' || text.data == 'Online') {
        labels.add(text);
      }
      element.visitChildren(visit);
    }

    visit(header);

    expect(labels, hasLength(2));
    for (final label in labels) {
      expect(label.maxLines, 1);
      expect(label.overflow, TextOverflow.ellipsis);
    }

    expect(labels.first.style!.color, const Color(0xFF0A0A0A));

    fixture.brightness(Brightness.dark);
    labels.clear();
    visit(header);

    expect(labels.first.style!.color, const Color(0xFFFAFAFA));
  });

  test(
    'Chat declares native menu actions without a routed page substitute',
    () {
      for (final version in [2, 5]) {
        final fixture = _ChatFixture(menuVersion: version);
        addTearDown(() {
          fixture.root.deactivate();
          fixture.root.unmount();
        });
        final widgets = fixture.elements.map((element) => element.widget);
        final trigger = fixture.control('Call and chat options');

        expect(trigger, isNotNull);
        expect(trigger!.onPressed, isNotNull);
        expect(trigger.icon, isA<ChatCallIcon>());
        expect(widgets.whereType<MenuAnchor>(), hasLength(1));
        expect(
          widgets.whereType<MenuItemButton>().map(
            (row) => (row.child as Text).data,
          ),
          ['Voice call', 'Chat details', 'Development tools'],
        );
      }
    },
  );

  test(
    'fractional unchanged history emits no correction on viewport rebuild',
    () {
      final fixture = _ChatFixture(variable: true, lineHeight: 94.0 / 3);
      addTearDown(() {
        fixture.root.deactivate();
        fixture.root.unmount();
      });
      fixture.conversation.loadOlder();
      fixture.refresh();
      fixture.scrollTo(192);
      final mutations = <NativeMutation>[];

      for (final inset in [313.0, 0.0, 313.0]) {
        fixture.keyboardInset(inset);
        mutations.addAll(fixture.root.takePendingMutations());
        fixture.refresh();
        mutations.addAll(fixture.root.takePendingMutations());
      }

      expect(mutations.whereType<CorrectScrollOffsetMutation>(), isEmpty);
      expect(mutations.whereType<ScrollToMutation>(), isEmpty);
    },
  );

  test('incoming retains the oldest reader and one date row per day', () {
    final fixture = _ChatFixture(variable: true, lineHeight: 34);
    addTearDown(() {
      fixture.root.deactivate();
      fixture.root.unmount();
    });
    fixture.editor.controller!.text = 'A retained draft\nSecond line';
    fixture.conversation.large = true;
    fixture.conversation.loadOlder();
    fixture.refresh();

    // A forward list shows its oldest history at offset zero.
    fixture.scrollTo(0);
    const text = 'Archive note 2: sounds good! 🌱';
    final anchor = fixture.keyed('older-1');
    final top = fixture.messageTop(text);
    final day = fixture.elements.singleWhere(
      (element) => element.widget.key == const ValueKey(('day', 'older-0')),
    );

    fixture.conversation.receive();
    fixture.refresh();

    expect(fixture.keyed('older-1'), same(anchor));
    expect(fixture.messageTop(text), closeTo(top, 0.001));
    expect(
      fixture.elements.singleWhere(
        (element) => element.widget.key == const ValueKey(('day', 'older-0')),
      ),
      same(day),
    );
    expect(
      fixture.engine.committedSnapshot.nodes.values.where(
        (node) =>
            node.properties['text'] == const NativeValue.string('Thursday'),
      ),
      hasLength(1),
    );
  });

  test(
    'short native lines retain the tail artwork fixed corner dimensions',
    () {
      final fixture = _ChatFixture(lineHeight: 17);
      addTearDown(() {
        fixture.root.deactivate();
        fixture.root.unmount();
      });

      final tails = fixture.engine.committedSnapshot.nodes.values.where(
        (node) => node.properties.containsKey('imageCenterSlice'),
      );
      expect(tails, isNotEmpty);

      for (final node in tails) {
        expect(node.frame.width, greaterThanOrEqualTo(38));
        expect(node.frame.height, greaterThanOrEqualTo(32));
      }
    },
  );

  test(
    'inline message content retains body and footer across fitting updates',
    () {
      final fixture = _ChatFixture(variable: true);
      addTearDown(() {
        fixture.root.deactivate();
        fixture.root.unmount();
      });
      final message = fixture.conversation.messages.last;

      NativeNode body() =>
          fixture.engine.committedSnapshot.nodes.values.singleWhere(
            (node) =>
                node.viewType.value == 'UITextView' &&
                node.properties['text'] == NativeValue.string(message.text),
          );
      NativeNode footer() =>
          fixture.engine.committedSnapshot.nodes.values.firstWhere(
            (node) =>
                node.properties['text'] == NativeValue.string(message.time),
          );
      final bodyId = body().id;
      final footerId = footer().id;
      final row = fixture.keyed(message.id);

      fixture.conversation.large = true;
      fixture.resizeViewport(const Size(280, 800));
      fixture.refresh();
      expect(body().properties['fontSize'], const NativeDoubleValue(25.6));
      expect(body().id, bodyId);
      expect(footer().id, footerId);

      fixture.brightness(Brightness.dark);
      fixture.conversation.rtl = true;
      fixture.refresh();
      fixture.keyboardInset(300);
      expect(body().id, bodyId);
      expect(footer().id, footerId);
      expect(fixture.keyed(message.id), same(row));
      expect(
        body().properties['interactiveSelectionEnabled'],
        const NativeBoolValue(false),
      );
    },
  );

  test(
    'history respects asymmetric safe edges without replacing the editor',
    () {
      final fixture = _ChatFixture();
      addTearDown(() {
        fixture.root.deactivate();
        fixture.root.unmount();
      });
      final editorId = fixture.inputNode.id;
      final rows = fixture.conversation.messageRows;

      fixture.safePadding(const EdgeInsets.only(left: 24, right: 7, top: 18));

      // The explicit SafeArea consumes the remaining side insets. The list
      // contributes 16 more points on each side in its own coordinates.
      final nodes = fixture.engine.committedSnapshot.nodes;
      final scroll = nodes.values.singleWhere(
        (node) => node.viewType.value == 'UIScrollView',
      );

      var node = scroll;
      var left = node.frame.left;
      while (nodes[node.parentId] != null) {
        node = nodes[node.parentId]!;
        left += node.frame.left;
      }
      expect(left, 24);
      expect(scroll.frame.width, 400 - 24 - 7);

      final content = nodes.values.where((node) => node.parentId == scroll.id);
      expect(content, isNotEmpty);
      for (final row in content) {
        expect(left + row.frame.left, greaterThanOrEqualTo(24 + 16));
        expect(
          left + row.frame.left + row.frame.width,
          lessThanOrEqualTo(400 - 7 - 16),
        );
      }

      // At least one bubble reaches each inset edge, so the padding is the
      // safe edge plus 16, not an unrelated margin.
      expect(content.map((row) => left + row.frame.left), contains(24 + 16));
      expect(
        content.map((row) => left + row.frame.left + row.frame.width),
        contains(400 - 7 - 16),
      );
      expect(fixture.inputNode.id, editorId);
      expect(fixture.conversation.messageRows, same(rows));
    },
  );

  test(
    'narrow body changes allocation while retaining the editing instance',
    () {
      final fixture = _ChatFixture();
      addTearDown(() {
        fixture.root.deactivate();
        fixture.root.unmount();
      });
      final controller = fixture.editor.controller!;
      final focus = fixture.editor.focusNode;
      final id = fixture.inputNode.id;
      controller.value = const TextEditingValue(
        text: 'Retained narrow draft',
        selection: TextSelection(baseOffset: 2, extentOffset: 9),
        composing: TextRange(start: 2, end: 9),
      );
      fixture.engine.flush();
      final value = controller.value;
      final width = fixture.inputNode.frame.width;

      fixture.resizeViewport(const Size(280, 800));
      expect(fixture.inputNode.frame.width, width - 120);
      expect(fixture.inputNode.id, id);
      expect(fixture.editor.controller, same(controller));
      expect(fixture.editor.focusNode, same(focus));
      expect(controller.value, value);

      fixture.resizeViewport(const Size(400, 800));
      expect(fixture.inputNode.frame.width, width);
      expect(fixture.inputNode.id, id);
      expect(controller.value, value);
    },
  );

  test('composer keeps plain controls and accessible native frames', () {
    final fixture = _ChatFixture();
    addTearDown(() {
      fixture.root.deactivate();
      fixture.root.unmount();
    });

    for (final brightness in [Brightness.light, Brightness.dark]) {
      fixture.brightness(brightness);

      for (final draft in ['', 'A compact draft', 'First\nSecond\nThird', '']) {
        fixture.editor.controller!.text = draft;
        fixture.engine.flush();

        final labels = [
          'Attachments',
          'Stickers',
          if (draft.isEmpty) 'Camera',
          draft.isEmpty ? 'Voice message' : 'Send message',
        ];

        for (final label in labels) {
          final node = fixture.engine.committedSnapshot.nodes.values
              .singleWhere(
                (node) =>
                    node.properties['semanticsLabel'] ==
                    NativeValue.string(label),
              );
          final filled = label == 'Voice message' || label == 'Send message';

          expect(node.frame.width, greaterThanOrEqualTo(48), reason: label);
          expect(node.frame.height, greaterThanOrEqualTo(48), reason: label);
          expect(
            node.properties['buttonBackground'],
            filled
                ? NativeValue.color(
                    brightness == Brightness.dark ? 0xFF23C063 : 0xFF1CAA61,
                  )
                : isNull,
            reason: label,
          );
          expect(fixture.control(label)!.onPressed, isNotNull);
        }
      }
    }
  });

  test('trace message-list rebuilds separately from message reads', () {
    final repository = _CountingConversation();
    final fixture = _ChatFixture(repository: repository);
    addTearDown(() {
      fixture.root.deactivate();
      fixture.root.unmount();
    });

    Object historyBuild() {
      final list = fixture.elements.singleWhere((e) => e.widget is MessageList);
      late Object child;
      list.visitChildren((element) => child = element.widget);
      return child;
    }

    final body = fixture.conversation.messageRows.rows.first.message.text;
    NativeNode bodyNode() =>
        fixture.engine.committedSnapshot.nodes.values.firstWhere(
          (node) => node.properties['text'] == NativeValue.string(body),
        );
    final lightColor = bodyNode().properties['textColor'];

    void observe(String operation, void Function() action) {
      final before = historyBuild();
      final prepared = fixture.conversation.messageRows;
      final reads = repository.messageReads;
      action();
      fixture.engine.flush();

      final changed = [
        'delivery',
        'incoming',
        'older_history',
      ].contains(operation);
      expect(identical(prepared, fixture.conversation.messageRows), !changed);

      if (!changed) expect(repository.messageReads, reads);

      print(
        'CHAT_PREPARATION $operation '
        'list_rebuilt=${!identical(before, historyBuild())} '
        'message_reads=${repository.messageReads - reads} '
        'prepared=${changed ? 1 : 0}',
      );
    }

    observe('first_character', () => fixture.editor.controller!.text = 'a');
    observe('continued_typing', () => fixture.editor.controller!.text = 'abc');
    observe('delete_to_empty', () => fixture.editor.controller!.clear());
    observe('keyboard_show', () => fixture.keyboardInset(300));
    observe('keyboard_hide', () => fixture.keyboardInset(0));
    observe('theme', () => fixture.brightness(Brightness.dark));
    expect(bodyNode().properties['textColor'], isNot(lightColor));

    observe('accessibility_text', () {
      fixture.conversation.large = true;
      fixture.refresh();
    });
    expect(bodyNode().properties['fontSize'], const NativeDoubleValue(25.6));
    observe('unrelated_parent', fixture.refresh);
    observe('delivery', () {
      fixture.conversation.advanceDelivery();
      fixture.refresh();
    });
    observe('incoming', () {
      fixture.conversation.receive();
      fixture.refresh();
    });
    observe('older_history', () {
      fixture.conversation.loadOlder();
      fixture.refresh();
    });
  });

  test(
    'delivery uses one compact done_all glyph and retains its native leaf',
    () {
      final fixture = _ChatFixture();
      addTearDown(() {
        fixture.root.deactivate();
        fixture.root.unmount();
      });
      fixture.conversation.send('Delivery fixture');
      fixture.refresh();
      final row = fixture.keyed('local-1');

      Element indicator() {
        final icons = <Element>[];
        void visit(Element element) {
          if (element.widget is Icon) icons.add(element);
          element.visitChildren(visit);
        }

        visit(row);
        return icons.single;
      }

      final icon = indicator();
      expect((icon.widget as Icon).icon, Icons.done);
      expect((icon.widget as Icon).size, 14);

      for (final delivery in [Delivery.delivered, Delivery.read]) {
        fixture.conversation.advanceDelivery();
        fixture.refresh();

        expect(indicator(), same(icon));
        expect((icon.widget as Icon).icon, Icons.done_all);
        expect((row.widget as ChatMessageRow).message.delivery, delivery);
      }
      expect((icon.widget as Icon).color, const Color(0xFF027BFB));
    },
  );

  test(
    'history edits preserve a retained reader anchor and message identity',
    () {
      final repository = HistoryConversation(count: 100);
      final fixture = _ChatFixture(repository: repository, variable: true);
      addTearDown(() {
        fixture.root.deactivate();
        fixture.root.unmount();
      });
      fixture.scrollTo(1000);
      final rows = fixture.elements
          .where((element) => element.widget is ChatMessageRow)
          .map((element) => (element.widget as ChatMessageRow).message)
          .where(
            (message) =>
                fixture.messageTop(message.text) > 100 &&
                fixture.messageTop(message.text) < 500,
          )
          .toList();
      final anchor = rows.first;
      final element = fixture.keyed(anchor.id);
      final top = fixture.messageTop(anchor.text);

      repository.edit(
        (history) => history.add(
          const ChatMessage(
            id: 'appended',
            text: 'A new message\nwith two lines',
            outgoing: false,
            day: 'Day 4',
            time: '12:00',
          ),
        ),
      );
      fixture.refresh();
      expect(fixture.keyed(anchor.id), same(element));
      expect(
        fixture.messageTop(anchor.text),
        closeTo(top, 0.001),
        reason: 'Appending must not move an older reader',
      );

      repository.edit(
        (history) => history.insert(
          0,
          const ChatMessage(
            id: 'prepended',
            text: 'Earlier history',
            outgoing: false,
            day: 'Earlier',
            time: '08:00',
          ),
        ),
      );
      fixture.refresh();
      expect(fixture.keyed(anchor.id), same(element));
      expect(fixture.messageTop(anchor.text), closeTo(top, 0.001));

      repository.edit((history) {
        history.removeWhere((message) => message.id == 'appended');
      });
      fixture.refresh();
      expect(fixture.keyed(anchor.id), same(element));
      expect(fixture.messageTop(anchor.text), closeTo(top, 0.001));

      final moved = repository.history.last;
      repository.edit((history) {
        history.removeLast();
        history.insert(history.length - 4, moved);
      });
      fixture.refresh();
      expect(fixture.keyed(anchor.id), same(element));
      expect(fixture.messageTop(anchor.text), closeTo(top, 0.001));

      final index = repository.history.indexWhere((m) => m.id == moved.id);
      repository.edit((history) {
        history[index] = ChatMessage(
          id: moved.id,
          text: 'Changed reply\nwith a variable\nheight',
          outgoing: moved.outgoing,
          day: moved.day,
          time: moved.time,
          quote: anchor,
          delivery: Delivery.read,
        );
      });
      fixture.refresh();
      expect(fixture.keyed(anchor.id), same(element));
      expect(fixture.messageTop(anchor.text), closeTo(top, 0.001));

      fixture.brightness(Brightness.dark);
      expect(fixture.keyed(anchor.id), same(element));
      expect(fixture.messageTop(anchor.text), closeTo(top, 0.001));
    },
  );

  test(
    'latest follows appends and keyboard changes retain the native editor',
    () {
      final fixture = _ChatFixture(variable: true);
      addTearDown(() {
        fixture.root.deactivate();
        fixture.root.unmount();
      });
      final history = fixture.elements
          .whereType<LazyScrollViewElement>()
          .single;
      final input = fixture.inputNode.id;
      final editor = fixture.keyed('message-editor');
      final controller = fixture.editor.controller!;
      final value = const TextEditingValue(
        text: 'A composing\ndraft',
        selection: TextSelection.collapsed(offset: 9),
        composing: TextRange(start: 2, end: 11),
      );
      controller.value = value;
      fixture.engine.flush();
      // Native applies the opening scroll, as the runtime does after a batch.
      fixture.root.takePendingMutations();
      fixture.root.acknowledgePendingMutations();

      // keepsEndVisible (ADR-0049): the forward list stays at its end, the
      // newest message, through appends and keyboard changes.
      fixture.conversation.receive();
      fixture.refresh();
      expect(history.pixels, closeTo(history.maxScrollExtent, 0.001));
      expect(
        fixture.messageTop(fixture.conversation.messages.last.text),
        lessThan(800),
      );

      for (final inset in [300.0, 240.0, 120.0, 200.0, 300.0, 100.0, 0.0]) {
        fixture.keyboardInset(inset);
        expect(fixture.inputNode.id, input);
        expect(fixture.keyed('message-editor'), same(editor));
        expect(fixture.editor.controller, same(controller));
        expect(controller.value, value);
        expect(history.pixels, closeTo(history.maxScrollExtent, 0.001));
      }

      // A reader away from the end is not moved by keyboard changes. With the
      // keyboard closed this conversation fits (end 0), so read mid-range with
      // the keyboard open and vary it only where that stays short of the end.
      fixture.keyboardInset(300);
      expect(history.maxScrollExtent, greaterThan(100));
      fixture.scrollTo(history.maxScrollExtent / 2);
      final offset = history.pixels;
      for (final inset in [250.0, 300.0, 280.0, 300.0]) {
        fixture.keyboardInset(inset);
        expect(history.pixels, closeTo(offset, 0.001));
        expect(fixture.inputNode.id, input);
        expect(controller.value, value);
      }
    },
  );

  test('1000 varied messages build only viewport and cache rows', () {
    final repository = HistoryConversation();
    final fixture = _ChatFixture(repository: repository, variable: true);
    addTearDown(() {
      fixture.root.deactivate();
      fixture.root.unmount();
    });
    final viewport = fixture.elements.whereType<LazyScrollViewElement>().single;
    final initialBuilds = viewport.builderCallCount;
    final initialMounted = viewport.mountedElementCount;
    final preparations = Set<Object>.identity()
      ..add(fixture.conversation.messageRows);

    expect(repository.messageReads, 1);
    expect(fixture.conversation.messageRows.rows, hasLength(1050));

    expect(initialBuilds, lessThan(100));
    expect(initialMounted, lessThan(100));
    expect(
      fixture.elements.where((e) => e.widget is ChatMessageRow).length,
      lessThan(100),
    );

    for (var index = 0; index < 3; index++) {
      fixture.editor.controller!.text = 'Retained draft $index';
      fixture.keyboardInset(index.isEven ? 300 : 0);
      fixture.brightness(index.isEven ? Brightness.dark : Brightness.light);
      fixture.conversation.large = index.isOdd;
      fixture.refresh();
      preparations.add(fixture.conversation.messageRows);
      expect(viewport.mountedElementCount, lessThan(100));
    }

    for (final offset in [2000.0, 10000.0, 40000.0, 30000.0, 0.0]) {
      (fixture.keyed('chat-history').widget as ListView).controller!.jumpTo(
        offset,
      );
      fixture.engine.flush();
      preparations.add(fixture.conversation.messageRows);
      expect(viewport.mountedElementCount, lessThan(100));
    }

    // The newest message is at the forward list's trailing edge, an estimate
    // until nearby rows are measured. Jump to the end until it settles.
    final list = fixture.keyed('chat-history').widget as ListView;
    for (var attempt = 0; attempt < 5; attempt++) {
      final end = viewport.maxScrollExtent;
      list.controller!.jumpTo(end);
      fixture.engine.flush();
      if (viewport.maxScrollExtent == end) break;
    }
    expect(viewport.mountedElementCount, lessThan(100));

    expect(preparations, hasLength(1));
    expect(repository.messageReads, 1);

    final latest = repository.history.last;
    final retained = fixture.keyed(latest.id);
    final nativeIds = fixture.engine.committedSnapshot.nodes.keys.toSet();
    repository.edit((history) => history[999] = latest.withDelivery(.read));
    fixture.refresh();
    preparations.add(fixture.conversation.messageRows);

    expect(preparations, hasLength(2));
    expect(repository.messageReads, 2);
    expect(fixture.keyed(latest.id), same(retained));
    expect((retained.widget as ChatMessageRow).message.delivery, Delivery.read);
    expect(
      fixture.engine.committedSnapshot.nodes.keys.toSet(),
      containsAll(nativeIds),
      reason: 'The updated native glyph retains existing nodes',
    );

    print(
      'CHAT_LAZY initial_builds=$initialBuilds '
      'initial_mounted=$initialMounted '
      'retained=${viewport.mountedElementCount} '
      'total_builds=${viewport.builderCallCount} '
      'preparations_before_change=1 preparations_after_change=${preparations.length} '
      'message_reads=${repository.messageReads}',
    );
  });

  test('short history starts at the top and new messages grow downward', () {
    final fixture = _ChatFixture();
    addTearDown(() {
      fixture.root.deactivate();
      fixture.root.unmount();
    });
    final first = fixture.conversation.messages.first;
    final originalLast = fixture.conversation.messages.last;
    final top = fixture.messageTop(first.text);
    final lastTop = fixture.messageTop(originalLast.text);

    expect(top, lessThan(80));
    expect(lastTop, greaterThan(top));

    fixture.conversation.receive();
    fixture.refresh();

    expect(fixture.messageTop(first.text), closeTo(top, 0.001));
    expect(
      fixture.messageTop(fixture.conversation.messages.last.text),
      greaterThan(lastTop),
    );
  });

  test('lazy history indices follow chronological display order', () {
    final fixture = _ChatFixture();
    addTearDown(() {
      fixture.root.deactivate();
      fixture.root.unmount();
    });
    final list = fixture.keyed('chat-history').widget as ListView;
    final delegate = list.childrenDelegate;
    final visualOrder = <String>[];

    expect(list.reverse, isFalse);
    expect(list.itemExtent, isNull);
    for (var index = 0; index < delegate.estimatedChildCount!; index++) {
      final row = delegate.build(fixture.root, index)!;
      expect(delegate.findIndexByKey(row.key!), index);
      visualOrder.add(switch (row) {
        ChatMessageRow(:final message) => message.id,
        DaySeparator(:final day) => 'day:$day',
        _ => throw StateError('Unexpected history row $row'),
      });
    }

    final expected = <String>[];
    final messages = fixture.conversation.messages;
    for (var index = 0; index < messages.length; index++) {
      if (index == 0 || messages[index - 1].day != messages[index].day) {
        expected.add('day:${messages[index].day}');
      }
      expected.add(messages[index].id);
    }
    expect(visualOrder, expected);
    expect(delegate.findIndexByKey(const ValueKey('absent')), isNull);
  });

  test(
    'draft eligibility reclaims camera space and retains composing editor',
    () {
      final fixture = _ChatFixture();
      addTearDown(() {
        fixture.root.deactivate();
        fixture.root.unmount();
      });
      final editor = fixture.keyed('message-editor');
      final controller = fixture.editor.controller!;
      final focus = fixture.editor.focusNode;
      final input = fixture.inputNode;

      for (final text in ['', ' \n\t ', 'a', 'a garden', 'a\ngarden', '']) {
        final editing = TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
          composing: text.isEmpty
              ? TextRange.empty
              : TextRange(start: 0, end: text.length),
        );
        controller.value = editing;
        fixture.engine.flush();
        final eligible = text.trim().isNotEmpty;

        expect(fixture.control('Camera') != null, !eligible);
        expect(fixture.control('Send message') != null, eligible);
        expect(fixture.control('Voice message') != null, !eligible);
        expect(fixture.control('Attachments'), isNotNull);
        expect(fixture.control('Stickers'), isNotNull);
        expect(
          fixture.inputNode.frame.width,
          input.frame.width + (eligible ? 48 : 0),
        );
        expect(fixture.inputNode.id, input.id);
        expect(fixture.keyed('message-editor'), same(editor));
        expect(fixture.editor.controller, same(controller));
        expect(fixture.editor.focusNode, same(focus));
        expect(controller.value, editing);
      }
    },
  );

  test(
    'queued send callbacks consume once and allow immediate further drafts',
    () {
      final repository = _CountingConversation();
      final fixture = _ChatFixture(repository: repository);
      addTearDown(() {
        fixture.root.deactivate();
        fixture.root.unmount();
      });
      final controller = fixture.editor.controller!;
      final inputId = fixture.inputNode.id;
      final before = fixture.conversation.messages.length;

      controller.text = 'First\nmessage';
      fixture.engine.flush();
      final send = fixture.control('Send message')!.onPressed!;
      send();
      send();
      fixture.engine.flush();

      expect(fixture.conversation.messages, hasLength(before + 1));
      expect(repository.sendCalls, 1);
      expect(fixture.conversation.messages.last.text, 'First\nmessage');
      expect(controller.text, isEmpty);
      expect(fixture.control('Camera'), isNotNull);
      expect(fixture.control('Voice message'), isNotNull);

      controller.text = 'Next character';
      fixture.engine.flush();
      fixture.icon('Send message');
      controller.text = 'Unsent continuation';
      fixture.engine.flush();

      expect(fixture.conversation.messages, hasLength(before + 2));
      expect(repository.sendCalls, 2);
      expect(fixture.conversation.messages.last.text, 'Next character');
      expect(controller.text, 'Unsent continuation');
      expect(fixture.inputNode.id, inputId);
      expect(fixture.editor.controller, same(controller));
    },
  );

  test(
    'delivery update retains composer State, editor and unrelated native nodes',
    () {
      final fixture = _ChatFixture();
      addTearDown(() {
        fixture.root.deactivate();
        fixture.root.unmount();
      });
      final composer = fixture.keyed('chat-composer') as StatefulElement;
      final editor = fixture.keyed('message-editor');
      final controller = fixture.editor.controller!;
      controller.text = 'Unsent draft';
      fixture.engine.flush();
      final before = fixture.engine.committedSnapshot;
      expect(
        fixture.elements
            .map((e) => e.widget)
            .whereType<IconButton>()
            .any((w) => w.tooltip == 'Send message'),
        isTrue,
      );

      fixture.conversation.advanceDelivery();
      fixture.refresh();

      expect(fixture.keyed('chat-composer'), same(composer));
      expect(
        (fixture.keyed('chat-composer') as StatefulElement).state,
        same(composer.state),
      );
      expect(fixture.keyed('message-editor'), same(editor));
      expect(fixture.editor.controller, same(controller));
      expect(controller.text, 'Unsent draft');
      expect(
        fixture.engine.committedSnapshot.nodes.keys,
        containsAll(before.nodes.keys),
      );
    },
  );

  test(
    'reply select, cancel and quoted send retain native editor identity',
    () {
      final fixture = _ChatFixture();
      addTearDown(() {
        fixture.root.deactivate();
        fixture.root.unmount();
      });
      final editor = fixture.keyed('message-editor');
      final initialIds = fixture.engine.committedSnapshot.nodes.keys.toSet();
      final message = fixture.elements
          .map((e) => e.widget)
          .whereType<ChatMessageRow>()
          .first;

      fixture.conversation.selectReply(message.message);
      fixture.refresh();
      expect(fixture.keyed('reply-preview'), isNotNull);
      expect(fixture.keyed('message-editor'), same(editor));
      fixture.icon('Cancel reply');
      expect(
        fixture.elements.any(
          (e) => e.widget.key == const ValueKey('reply-preview'),
        ),
        isFalse,
      );
      expect(
        fixture.engine.committedSnapshot.nodes.keys,
        containsAll(initialIds),
      );

      fixture.conversation.selectReply(message.message);
      fixture.refresh();
      fixture.editor.controller!.text = 'Quoted message';
      fixture.engine.flush();
      fixture.icon('Send message');
      expect(fixture.editor.controller!.text, isEmpty);
      expect(fixture.keyed('message-editor'), same(editor));
      final sent = fixture.keyed('local-1').widget as ChatMessageRow;
      expect(sent.message.quote, same(message.message));
    },
  );

  test(
    'brightness changes decoration while retaining draft, reply, scroll and native IDs',
    () {
      final fixture = _ChatFixture();
      addTearDown(() {
        fixture.root.deactivate();
        fixture.root.unmount();
      });
      fixture.conversation.loadOlder();
      for (var i = 0; i < 12; i++) {
        fixture.conversation.receive();
      }
      fixture.conversation.selectReply(fixture.conversation.messages.first);
      fixture.refresh();
      fixture.editor.controller!.text = 'Retained theme draft';
      fixture.editor.controller!.selection = const TextSelection(
        baseOffset: 2,
        extentOffset: 9,
      );
      fixture.engine.flush();

      final composer = fixture.keyed('chat-composer') as StatefulElement;
      final editor = fixture.keyed('message-editor');
      final textController = fixture.editor.controller;
      final focus = fixture.editor.focusNode;
      final history = fixture.keyed('chat-history').widget as ListView;
      final scroll = history.controller!;
      scroll.jumpTo(100);
      fixture.engine.flush();
      final offset = scroll.offset;
      final ids = fixture.engine.committedSnapshot.nodes.keys.toSet();
      final messages = fixture.conversation.messages.toList();
      final reply = fixture.conversation.reply;

      DecorationImage wallpaper() => fixture.elements
          .map((e) => e.widget)
          .whereType<DecoratedBox>()
          .map((w) => (w.decoration as BoxDecoration).image)
          .whereType<DecorationImage>()
          .where((image) => image.repeat == ImageRepeat.repeat)
          .single;

      expect(
        wallpaper().image,
        const AssetImage('assets/garden-doodles-light.png', scale: 2.4),
      );
      for (final brightness in [Brightness.dark, Brightness.light]) {
        fixture.brightness(brightness);

        expect(
          wallpaper().image,
          AssetImage(
            brightness == Brightness.dark
                ? 'assets/garden-doodles.png'
                : 'assets/garden-doodles-light.png',
            scale: 2.4,
          ),
        );
        expect(wallpaper().fit, BoxFit.none);
        expect(wallpaper().alignment, Alignment.topLeft);
        expect(wallpaper().repeat, ImageRepeat.repeat);
        expect(fixture.keyed('chat-composer'), same(composer));
        expect(
          (fixture.keyed('chat-composer') as StatefulElement).state,
          same(composer.state),
        );
        expect(fixture.keyed('message-editor'), same(editor));
        expect(fixture.editor.controller, same(textController));
        expect(fixture.editor.focusNode, same(focus));
        expect(textController!.text, 'Retained theme draft');
        expect(
          textController.selection,
          const TextSelection(baseOffset: 2, extentOffset: 9),
        );
        expect(
          (fixture.keyed('chat-history').widget as ListView).controller,
          same(scroll),
        );
        expect(scroll.offset, offset);
        expect(fixture.conversation.messages, orderedEquals(messages));
        expect(fixture.conversation.reply, same(reply));
        expect(fixture.engine.committedSnapshot.nodes.keys.toSet(), ids);
      }
    },
  );
}
