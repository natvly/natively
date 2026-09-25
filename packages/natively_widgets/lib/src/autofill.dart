import 'package:natively_framework/natively_framework.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'native_control.dart';

enum AutofillContextAction { commit, cancel }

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

abstract interface class AutofillClient {
  String get autofillId;
  bool get autofillEnabled;
}

class AutofillGroup extends StatefulWidget {
  const AutofillGroup({
    super.key,
    required this.child,
    this.onDisposeAction = AutofillContextAction.commit,
  });

  final Widget child;
  final AutofillContextAction onDisposeAction;

  static AutofillGroupState? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_AutofillScope>()?.state;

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

class AutofillGroupState extends State<AutofillGroup> {
  static int _nextId = 0;
  late final String autofillGroupId = 'natively-autofill-${_nextId++}';
  final Map<String, AutofillClient> _clients = <String, AutofillClient>{};
  AutofillGroupState? _parentGroup;
  NativeControlRootElement? _root;

  Iterable<AutofillClient> get autofillClients =>
      _clients.values.where((client) => client.autofillEnabled);

  void register(AutofillClient client) {
    _clients.putIfAbsent(client.autofillId, () => client);
  }

  void unregister(String autofillId) {
    _clients.remove(autofillId);
  }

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
