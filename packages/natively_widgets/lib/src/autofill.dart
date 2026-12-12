import 'package:natively_framework/natively_framework.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'native_control.dart';

/// How the topmost autofill group finishes its native context on disposal.
enum AutofillContextAction {
  /// Requests the native context to finish with saving intent.
  commit,

  /// Requests cancellation without saving intent.
  cancel,
}

/// Cross-platform autofill hints admitted by Natively's native hosts.
abstract final class AutofillHints {
  static const String name = 'name';
  static const String username = 'username';
  static const String email = 'email';
  static const String telephoneNumber = 'telephoneNumber';
  static const String password = 'password';
  static const String newPassword = 'newPassword';
  static const String postalAddress = 'postalAddress';
  static const String postalCode = 'postalCode';
  static const String addressCity = 'addressCity';
  static const String addressState = 'addressState';
  static const String countryName = 'countryName';
  static const String givenName = 'givenName';
  static const String familyName = 'familyName';
  static const String streetAddressLine1 = 'streetAddressLine1';
  static const String streetAddressLine2 = 'streetAddressLine2';
  static const String oneTimeCode = 'oneTimeCode';

  static const Set<String> supported = <String>{
    name,
    username,
    email,
    telephoneNumber,
    password,
    newPassword,
    postalAddress,
    postalCode,
    addressCity,
    addressState,
    countryName,
    givenName,
    familyName,
    streetAddressLine1,
    streetAddressLine2,
    oneTimeCode,
  };
}

/// Native editor participation in an autofill group, identified by a stable ID.
/// Registration is editor integration, not a second source of editing values.
abstract interface class AutofillClient {
  /// Stable registration identity for the native editor.
  String get autofillId;

  /// Whether the editor currently participates in native autofill.
  bool get autofillEnabled;
}

/// Groups native autofill participants; only the topmost group finishes context.
/// Android hint/context integration requires API 26+; iOS uses native content
/// types. Disposal requests commit by default, without guaranteeing a save UI.
class AutofillGroup extends StatefulWidget {
  const AutofillGroup({
    super.key,
    required this.child,
    this.onDisposeAction = AutofillContextAction.commit,
  });

  /// Subtree containing participating fields and nested groups.
  final Widget child;

  /// Topmost disposal action; defaults commit. Nested groups do not independently finish context.
  final AutofillContextAction onDisposeAction;

  /// Finds the nearest group and subscribes to its scope; null outside a group.
  static AutofillGroupState? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_AutofillScope>()?.state;

  /// Finds the nearest group; throws StateError when no ancestor exists.
  static AutofillGroupState of(BuildContext context) {
    final state = maybeOf(context);
    if (state == null) {
      throw StateError(
        'AutofillGroup.of() called with a context that has no AutofillGroup ancestor.',
      );
    }
    return state;
  }

  @override
  AutofillGroupState createState() => AutofillGroupState();
}

/// Retains registered native autofill clients for one mounted group.
/// Client registration does not own editor/controller disposal.
class AutofillGroupState extends State<AutofillGroup> {
  static int _nextId = 0;
  late final String autofillGroupId = 'natively-autofill-${_nextId++}';
  final Map<String, AutofillClient> _clients = <String, AutofillClient>{};
  AutofillGroupState? _parentGroup;
  NativeControlRootElement? _root;

  /// Registered clients currently reporting autofillEnabled; excludes disabled participants.
  Iterable<AutofillClient> get autofillClients =>
      _clients.values.where((client) => client.autofillEnabled);

  /// Registers by autofillId; an existing registration for that ID is retained.
  void register(AutofillClient client) {
    _clients.putIfAbsent(client.autofillId, () => client);
  }

  /// Removes registration by ID without disposing the editor.
  void unregister(String autofillId) {
    _clients.remove(autofillId);
  }

  /// Returns the registered client by ID, or null if none is registered.
  AutofillClient? getAutofillClient(String autofillId) => _clients[autofillId];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _parentGroup = context
        .getInheritedWidgetOfExactType<_AutofillScope>()
        ?.state;
    Element? ancestor = context as Element;
    while (ancestor != null && ancestor is! NativeControlRootElement) {
      ancestor = ancestor.parent;
    }
    _root = ancestor as NativeControlRootElement?;
  }

  @override
  void dispose() {
    if (_parentGroup == null) {
      final root = _root;
      if (root != null) {
        root.queueMutation(
          SetPropertyMutation(
            id: root.nativeId,
            name: 'finishAutofillContext',
            value: NativeStringValue(widget.onDisposeAction.name),
          ),
        );
      }
    }
    _clients.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _AutofillScope(state: this, child: widget.child);
}

class _AutofillScope extends InheritedWidget {
  const _AutofillScope({required this.state, required super.child});
  final AutofillGroupState state;

  @override
  bool updateShouldNotify(_AutofillScope oldWidget) => state != oldWidget.state;
}
