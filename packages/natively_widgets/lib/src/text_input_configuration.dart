// Keyboard, IME, and text editing configuration types for Natively.
//
// Conforms to docs/API_FIDELITY.md, docs/TEXT_INPUT.md, and the Flutter 3.47.2 baseline.

/// The type of information, and corresponding native keyboard, for text input.
///
/// This is class-like rather than an enum because numeric input carries signed
/// and decimal options in Flutter's public API.
class TextInputType {
  const TextInputType._(this.index) : signed = null, decimal = null;

  /// Creates numeric input with optional sign and decimal support.
  const TextInputType.numberWithOptions({
    this.signed = false,
    this.decimal = false,
  }) : index = 2;

  final int index;
  final bool? signed;
  final bool? decimal;

  static const text = TextInputType._(0);
  static const multiline = TextInputType._(1);
  static const number = TextInputType.numberWithOptions();
  static const phone = TextInputType._(3);
  static const datetime = TextInputType._(4);
  static const emailAddress = TextInputType._(5);
  static const url = TextInputType._(6);
  static const visiblePassword = TextInputType._(7);
  static const name = TextInputType._(8);
  static const streetAddress = TextInputType._(9);
  static const none = TextInputType._(10);
  static const webSearch = TextInputType._(11);
  static const twitter = TextInputType._(12);

  static const values = <TextInputType>[
    text,
    multiline,
    number,
    phone,
    datetime,
    emailAddress,
    url,
    visiblePassword,
    name,
    streetAddress,
    none,
    webSearch,
    twitter,
  ];

  static const _names = <String>[
    'text',
    'multiline',
    'number',
    'phone',
    'datetime',
    'emailAddress',
    'url',
    'visiblePassword',
    'name',
    'streetAddress',
    'none',
    'webSearch',
    'twitter',
  ];

  /// Stable wire code. Numeric option bits are transported separately.
  int get indexCode => index;

  @override
  bool operator ==(Object other) =>
      other is TextInputType &&
      other.index == index &&
      other.signed == signed &&
      other.decimal == decimal;

  @override
  int get hashCode => Object.hash(index, signed, decimal);

  @override
  String toString() =>
      'TextInputType(name: TextInputType.${_names[index]}, signed: $signed, decimal: $decimal)';
}

/// An action the user requested the text input control to perform.
enum TextInputAction {
  /// No action requested.
  none(0),

  /// Let the platform choose an appropriate action.
  unspecified(1),

  /// Finished editing.
  done(2),

  /// Navigate to the target of the text.
  go(3),

  /// Perform a search.
  search(4),

  /// Send the contents of the text.
  send(5),

  /// Move focus to the next input field.
  next(6),

  /// Move focus to the previous input field.
  previous(7),

  /// Continue to the next step (iOS only).
  continueAction(8),

  /// Join an activity (iOS only).
  join(9),

  /// Route to a destination (iOS only).
  route(10),

  /// Place an emergency call (iOS only).
  emergencyCall(11),

  /// Insert a newline character.
  newline(12);

  const TextInputAction(this.indexCode);

  /// Integer wire code for ABI serialization.
  final int indexCode;
}

/// Configures how the keyboard automatically capitalizes letters.
enum TextCapitalization {
  /// Capitalize the first letter of each word.
  words(0),

  /// Capitalize the first letter of each sentence.
  sentences(1),

  /// Capitalize all characters.
  characters(2),

  /// Do not capitalize words or characters.
  none(3);

  const TextCapitalization(this.indexCode);

  /// Integer wire code for ABI serialization.
  final int indexCode;
}
