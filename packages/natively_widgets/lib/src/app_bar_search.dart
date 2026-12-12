part of 'text_button.dart';

/// Native search-entry placement intent. Active presentation remains native-owned.
enum AppBarSearchPlacement {
  /// Keeps the native default placement, including a separate Android row.
  automatic,

  /// Requests primary-bar placement where admitted; see AppBarSearch.placement
  /// for UIKit field fallbacks and heading-width limitations.
  appBar,
}

/// The native idle affordance. Active editing and presentation remain native-owned.
/// Construction-only: remount the search owner to select a different entry.
enum AppBarSearchEntry {
  /// Lets the native host choose the existing adaptive affordance.
  adaptive,

  /// Supplies a native search action rather than an always-visible query field.
  icon,

  /// Requests a field; its location follows the platform placement contract.
  field,

  /// Supplies no built-in trigger; the application calls its controller to open.
  none,
}

/// Application intent for an adaptive native search editor and its results.
/// Results dispose after completed dismissal by default. Optional retention keeps
/// their State while hidden. Native search owns presentation, editing, keyboard
/// and internal layout.
class AppBarSearch {
  const AppBarSearch({
    required this.controller,
    this.results,
    this.resultsBuilder,
    this.retainResultsOnClose = false,
    this.placement = AppBarSearchPlacement.automatic,
    this.entry = AppBarSearchEntry.adaptive,
    this.hidesSearchBarWhenScrolling = false,
    this.hintText,
    this.queryTextStyle,
    this.onChanged,
    this.onSubmitted,
    this.onActiveChanged,
  }) : assert((results == null) != (resultsBuilder == null));

  /// The application-owned controller. Its owner must dispose it after it has
  /// detached from search. Results widgets borrowing it should remove their own
  /// listeners when disposed, but must not dispose this controller.
  final AppBarSearchController controller;

  /// Application content displayed inside the native search results container.
  ///
  /// Results remain mounted during dismissal. After native dismissal completes,
  /// normal framework reconciliation unmounts them and invokes State.dispose.
  /// By default reopening mounts fresh State, even with unchanged keys and bounds.
  /// With retainResultsOnClose, the mounted subtree is kept instead. Cancelled
  /// dismissal leaving search presented retains the current results.
  ///
  /// Application-owned controllers, caches and data are not cleared or disposed.
  /// Results State must remove its own listeners and cancel/ignore late async
  /// work normally. Disposal cannot release data still referenced elsewhere.
  final Widget? results;

  /// Builds query-driven application content in the measured presentation's
  /// MediaQuery and Directionality. Exactly one content source is required.
  /// Compatible returned type/key preserves State across query changes.
  ///
  /// The callback can run repeatedly; start asynchronous work in the returned
  /// widget's lifecycle, not in this builder. Selection-only edits do not cause
  /// query delivery. Programmatic text changes do not synthesize onChanged.
  final Widget Function(BuildContext context, String query)? resultsBuilder;

  /// Keeps mounted results after completed dismissal instead of disposing them.
  /// Framework-managed query delivery pauses while hidden and resumes with the
  /// latest query when native presentation needs results again. Other rebuilds
  /// use the last delivered query. Application streams and work are not paused.
  ///
  /// Enabling while hidden never mounts or revives results. Disabling while
  /// hidden releases retained results; an authorized release cannot be undone.
  /// Removing the owner disposes results under either policy.
  final bool retainResultsOnClose;

  /// Automatic preserves the existing native entry (a separate row on Android).
  /// With adaptive entry, appBar integrates the entry into the primary toolbar.
  /// UIKit may adapt it to a field or button; iOS 16–25 uses stacked placement.
  /// Explicit field selects a separate row (automatic) or Android's integrated
  /// toolbar field (appBar). iOS has no admitted inline field: an explicit field
  /// uses its separate-row search bar for both placements, so appBar does not
  /// guarantee inline placement there. Icon and none may also use one native
  /// mapping for both placements, as documented in ADR-0044.
  /// Android compact headings can receive zero width. Use automatic when heading
  /// visibility requires a separate row. Placement does not change results lifetime.
  final AppBarSearchPlacement placement;

  /// Adaptive preserves existing placement. Icon supplies a native search item;
  /// field requests a native search field (see [placement] for where each
  /// platform hosts it); none leaves activation to an application trigger
  /// calling controller.open().
  ///
  /// Changing this value on an AppBar replaces its search owner. The new
  /// editor starts closed with a fresh results lifetime. A reused controller
  /// keeps its query and selection.
  final AppBarSearchEntry entry;

  /// Lets UIKit collapse an explicit field on scroll. Defaults to pinned.
  /// Android, other entries and older hosts keep their existing behavior.
  final bool hidesSearchBarWhenScrolling;

  void _validateRetainedEntry(AppBarSearch next) {
    if (entry != next.entry) {
      throw UnsupportedError(
        'AppBarSearch.entry is construction-only. Remove and remount the search owner to change it.',
      );
    }
  }

  /// Native query prompt; null preserves the platform's default prompt.
  final String? hintText;

  /// Admitted styling of the active query editor, not the idle entry or results.
  /// Null preserves native text defaults; arbitrary TextStyle fields remain
  /// subject to the search-specific style validation.
  final TextStyle? queryTextStyle;

  /// Reports user query edits after the controller has received the edit.
  /// Programmatic controller changes and selection-only edits do not synthesize
  /// this callback. Null leaves query state available through [controller].
  final ValueChanged<String>? onChanged;

  /// Reports the native submit action with the current query. It does not
  /// automatically choose a result, close search or navigate the application.
  final ValueChanged<String>? onSubmitted;

  /// Reports changes to the completed native search activity state.
  ///
  /// A false notification means search finished closing, not that [results]
  /// was disposed. Keyboard visibility is independent of search activity.
  /// Equal states are deduplicated. Opening immediately followed by closing
  /// before an active state completes may emit neither true nor false. Teardown
  /// detaches silently rather than invoking callbacks on a retired widget, so
  /// resource cleanup must also remain in the owning State's dispose method.
  final ValueChanged<bool>? onActiveChanged;

  void _validateContent() {
    if ((results == null) == (resultsBuilder == null)) {
      throw ArgumentError(
        'AppBarSearch requires exactly one of results or resultsBuilder.',
      );
    }
  }
}

/// Controls query intent; activity is the completed native presentation state,
/// independently of whether the software keyboard is visible.
class AppBarSearchController extends TextEditingController {
  /// Starts with [text], or an empty query when omitted, and no explicit
  /// selection. The controller starts detached.
  AppBarSearchController({super.text});

  /// Seeds text, selection and composing state from [value]. Null starts
  /// empty. The controller starts detached.
  AppBarSearchController.fromValue(super.value) : super.fromValue();

  _AppBarSearchElement? _owner;
  bool _active = false;

  /// Whether a mounted search owner is attached. Check before [open] or [close].
  /// Detach before disposing; one controller must not own multiple search editors.
  /// On UIKit, attaching a replacement owner can precede completion of its
  /// predecessor's native dismissal.
  bool get isAttached => _owner != null;

  /// Completed native presentation state, independent of keyboard visibility.
  /// A request to open or close does not synchronously change this observation.
  bool get isActive => _active;

  /// Requests native opening on the attached owner; throws StateError if detached.
  /// For a retained IndexedStack branch, only the selected branch can open.
  /// UIKit can decline a request while the outgoing editor still presents.
  /// A fresh explicit request after dismissal can open the replacement.
  /// Observe activity through [isActive] and AppBarSearch.onActiveChanged.
  void open() => _setActive(true);

  /// Requests native dismissal; throws StateError if detached. Results remain
  /// mounted until native completion, subject to AppBarSearch.retainResultsOnClose.
  void close() => _setActive(false);

  void _setActive(bool active) {
    final owner = _owner;
    if (owner == null) throw StateError('Search controller is not attached.');
    if (active && !owner._branchIsVisible) return;
    owner.root.queueMutation(
      SearchActiveMutation(id: owner.nativeId, active: active),
      isCurrent: () =>
          owner.mounted &&
          identical(owner.search.controller, this) &&
          (!active || owner._branchIsVisible),
    );
  }

  @override
  void dispose() {
    if (isAttached) {
      throw StateError('Detach AppBarSearchController before disposing it.');
    }
    super.dispose();
  }
}

class _AppBarSearchControl extends NativeControl {
  const _AppBarSearchControl(this.search, {super.key});

  final AppBarSearch search;

  @override
  NativeViewType get viewType => const NativeViewType('AppBarSearch');

  @override
  Map<String, NativeValue> get properties =>
      throw StateError('Search configuration requires a mounted owner.');

  @override
  Map<String, NativeValue> computeProperties(BuildContext? context) =>
      (context! as _AppBarSearchElement)._properties;

  @override
  NativeControlElement createElement() => _AppBarSearchElement(this);
}

/// Reuses the AppBar search projection for a UIKit Search tab.
class PairedNavigationSearchControl extends _AppBarSearchControl {
  PairedNavigationSearchControl(
    super.search, {
    this.avoidOccludedResults = false,
  }) {
    if (search.entry != AppBarSearchEntry.adaptive ||
        search.placement != AppBarSearchPlacement.automatic) {
      throw ArgumentError(
        'NavigationBar Search uses the native tab entry and placement.',
      );
    }
    search._validateContent();
  }

  final bool avoidOccludedResults;
}

class _AppBarSearchElement extends NativeControlElement {
  _AppBarSearchElement(super.widget);

  AppBarSearch get search => (widget as _AppBarSearchControl).search;
  AppBarSearchController? _controller;
  NativeEnvironmentSnapshot? _environment;
  Element? _results;
  bool _handlingEdit = false;
  bool _resultsRequired = false;
  bool _pendingResultsRelease = false;
  bool _hasResults = false;
  String? _observedQuery;
  String? _deliveredQuery;

  @override
  bool get hasNativeOwnedGeometry => true;

  bool get _branchIsVisible => isIndexedStackBranchVisible(this);

  @override
  bool ownsIndexedStackPresentationChild(
    NativeControlElement child,
    Object? slot,
  ) =>
      parent is _AppBarContentsElement &&
      slot == 'results' &&
      child.widget is NativePresentationRoot;

  // Result reconciliation must not invalidate the enclosing AppBar projection.
  // The association and entry metrics are configured by the search widget.
  @override
  void scopedChildReconciled() {}

  // Results form a detached presentation root, not an AppBar label projection.
  @override
  Element? scopedChildElement(Widget candidate) => candidate.createElement();

  @override
  void attachLayoutChild(LayoutElement child, Element branch) {
    root.attachPresentationLayout(child as NativeHostElement);
  }

  @override
  void markNativeGeometryChanged([LayoutElement? source]) {
    root.markNativeGeometryChanged(source ?? this);
  }

  @override
  void update(NativeControl newWidget) {
    final previous = search;
    final next = (newWidget as _AppBarSearchControl).search;
    previous._validateRetainedEntry(next);
    next._validateContent();
    if (previous.retainResultsOnClose &&
        !next.retainResultsOnClose &&
        !_resultsRequired &&
        _hasResults) {
      _pendingResultsRelease = true;
    }
    super.update(newWidget);
    markNeedsBuild();
  }

  Map<String, NativeValue> get _properties {
    final value = search.controller.value;
    final style = search.queryTextStyle;
    return {
      'text': NativeValue.string(value.text),
      if (search.entry != AppBarSearchEntry.adaptive)
        'searchEntry': NativeValue.string(search.entry.name),
      if (search.entry == AppBarSearchEntry.field &&
          search.hidesSearchBarWhenScrolling &&
          root.supportsSearchScrollPolicy)
        'hidesSearchBarWhenScrolling': const NativeValue.bool(true),
      if (search.placement == AppBarSearchPlacement.appBar)
        'searchPlacement': const NativeValue.string('appBar'),
      'selectionBase': NativeValue.int(value.selection.baseOffset),
      'selectionExtent': NativeValue.int(value.selection.extentOffset),
      'composingStart': NativeValue.int(value.composing.start),
      'composingEnd': NativeValue.int(value.composing.end),
      if (search.hintText != null)
        'hintText': NativeValue.string(search.hintText!),
      if (_results case final NativeHostElement results)
        'resultsRoot': NativeValue.int(results.nativeId.value),
      if (style?.color != null)
        'queryColor': NativeValue.fromColor(style!.color!),
      if (style?.fontFamily != null)
        'queryFontFamily': NativeValue.string(style!.fontFamily!),
      if (style?.fontSize != null)
        'queryFontSize': NativeValue.double(style!.fontSize!),
      if (style?.fontWeight != null)
        'queryFontWeight': NativeValue.int(style!.fontWeight!.value),
      if (style?.fontStyle != null)
        'queryFontStyle': NativeValue.int(style!.fontStyle!.index),
    };
  }

  void _bindController() {
    final next = search.controller;
    if (identical(next, _controller)) return;
    if (next._owner != null && !identical(next._owner, this)) {
      throw StateError(
        'An AppBarSearchController can attach to only one search.',
      );
    }
    final active = _controller?._active ?? false;
    _unbindController();
    _controller = next;
    next._owner = this;
    next._active = active;
    _observedQuery = next.text;
    next.addListener(_controllerChanged);
  }

  void _unbindController() {
    final previous = _controller;
    if (previous == null) return;
    previous.removeListener(_controllerChanged);
    previous._owner = null;
    previous._active = false;
    _controller = null;
  }

  void _controllerChanged() {
    if (!_handlingEdit) root.markPropertyChanged(nativeId);
    final query = search.controller.text;
    if (query == _observedQuery) return;
    _observedQuery = query;
    if (_resultsRequired && search.resultsBuilder != null) markNeedsBuild();
  }

  @override
  void performRebuild() {
    search._validateContent();
    _bindController();
    final environment = _environment;
    final empty = NativePresentationRoot(
      key: const ValueKey('search-results'),
      environment: environment == null
          ? null
          : mediaQueryDataFromNativeSnapshot(environment),
      textDirection: environment?.textDirection == 0
          ? TextDirection.rtl
          : TextDirection.ltr,
      content: null,
    );

    // A completed close remains a release boundary even when reopening arrives
    // before this build. Ordinary child reconciliation performs disposal before
    // the same retained root can mount a fresh application branch.
    if (_pendingResultsRelease) {
      _results = updateChild(_results, empty, 'results');
      _pendingResultsRelease = false;
      _hasResults = false;
      _deliveredQuery = null;
    }
    final includeResults =
        environment != null &&
        (_resultsRequired || (_hasResults && search.retainResultsOnClose));
    if (includeResults && _resultsRequired) {
      _deliveredQuery = search.controller.text;
    }
    final control = widget as _AppBarSearchControl;
    final detached =
        control is PairedNavigationSearchControl &&
        control.avoidOccludedResults;
    Widget? content;
    if (includeResults) {
      content = _AppBarSearchResults(
        results: search.results,
        builder: search.resultsBuilder,
        query: _deliveredQuery!,
      );
      if (detached) {
        content = _DetachedSearchViewport(child: content);
      }
    }
    _results = updateChild(
      _results,
      NativePresentationRoot(
        key: empty.key!,
        environment: empty.environment,
        ownsSearchScrollEdges: detached,
        textDirection: environment?.textDirection == 0
            ? TextDirection.rtl
            : TextDirection.ltr,
        content: content != null
            ? DecoratedBox(decoration: const BoxDecoration(), child: content)
            : null,
      ),
      'results',
    );
    _hasResults = includeResults;
    super.performRebuild();
  }

  @override
  void visitChildren(ElementVisitor visitor) {
    if (_results != null) visitor(_results!);
  }

  @override
  void unmount() {
    _unbindController();
    super.unmount();
  }

  @override
  Map<String, Function> get callbacks => {
    'edit': _edited,
    'submit': _submitted,
    'searchActivity': _activity,
    'searchResultsRequired': _resultsRequirement,
    'searchEnvironment': _environmentChanged,
  };

  void _edited(Object? payload) {
    if (!_branchIsVisible) return;
    if (payload is! Uint8List) {
      throw const FormatException('Search edit must be binary.');
    }
    final edit = NativeTextEditingPayload.decode(payload);
    final value = TextEditingValue(
      text: edit.text,
      selection: TextSelection(
        baseOffset: edit.selectionBase,
        extentOffset: edit.selectionExtent,
      ),
      composing: TextRange(start: edit.composingStart, end: edit.composingEnd),
    );
    final previous = search.controller.text;
    _handlingEdit = true;
    try {
      root.adoptNativeProperties(
        nativeId,
        {
          'text': NativeValue.string(value.text),
          if (search.entry != AppBarSearchEntry.adaptive)
            'searchEntry': NativeValue.string(search.entry.name),
          'selectionBase': NativeValue.int(value.selection.baseOffset),
          'selectionExtent': NativeValue.int(value.selection.extentOffset),
          'composingStart': NativeValue.int(value.composing.start),
          'composingEnd': NativeValue.int(value.composing.end),
        },
        () {
          search.controller.value = value;
          if (previous != value.text) search.onChanged?.call(value.text);
        },
      );
    } finally {
      _handlingEdit = false;
    }
  }

  void _submitted(Object? payload) {
    if (!_branchIsVisible) return;
    if (payload is! Uint8List) {
      throw const FormatException('Search submit must be binary.');
    }
    search.onSubmitted?.call(NativeTextSubmitPayload.decode(payload).text);
  }

  void _activity(Object? payload) {
    if (payload is! Uint8List || payload.length != 1 || payload[0] > 1) {
      throw const FormatException('Invalid search activity.');
    }
    final active = payload[0] == 1;
    if (active && !_branchIsVisible) return;
    if (search.controller._active == active) return;
    search.controller._active = active;
    search.onActiveChanged?.call(active);
  }

  void _resultsRequirement(Object? payload) {
    if (payload is! Uint8List || payload.length != 1 || payload[0] > 1) {
      throw const FormatException('Invalid search results requirement.');
    }
    final required = payload[0] == 1;
    if (required && !_branchIsVisible) return;
    if (!required && !search.retainResultsOnClose) {
      _pendingResultsRelease = true;
    }
    if (_resultsRequired == required && !_pendingResultsRelease) return;
    _resultsRequired = required;
    markNeedsBuild();
  }

  void _environmentChanged(Object? payload) {
    if (!_branchIsVisible) return;
    if (payload is! NativeEnvironmentSnapshot ||
        !payload.logicalWidth.isFinite ||
        !payload.logicalHeight.isFinite ||
        payload.logicalWidth <= 0 ||
        payload.logicalHeight <= 0) {
      throw const FormatException(
        'Search results require positive native bounds.',
      );
    }
    if (_environment == payload) return;
    _environment = payload;
    markNeedsBuild();
  }
}

// This adapter builds below the presentation-local inherited environment. It
// adds no native view and keeps the content reconciliation slot stable.
class _AppBarSearchResults extends StatelessWidget {
  const _AppBarSearchResults({
    required this.results,
    required this.builder,
    required this.query,
  });

  final Widget? results;
  final Widget Function(BuildContext context, String query)? builder;
  final String query;

  @override
  Widget build(BuildContext context) => results ?? builder!(context, query);
}

class _DetachedSearchViewport extends StatelessWidget {
  const _DetachedSearchViewport({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Padding(
      padding: media.viewInsets,

      child: MediaQuery(
        data: media.removeViewInsets(
          removeLeft: true,
          removeTop: true,
          removeRight: true,
          removeBottom: true,
        ),

        child: child,
      ),
    );
  }
}
