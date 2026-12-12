// Material palette data from Flutter 3.47.2, BSD-3-Clause.
// Copyright 2014 The Flutter Authors. See THIRD_PARTY_COLOR_LICENSE.
part of 'color.dart';

/// Standard Material colors and complete shade swatches.
abstract final class Colors {
  /// transparent Material palette value.
  static const Color transparent = Color(0x00000000);

  /// black Material palette value.
  static const Color black = Color(0xFF000000);

  /// black87 Material palette value.
  static const Color black87 = Color(0xDD000000);

  /// black54 Material palette value.
  static const Color black54 = Color(0x8A000000);

  /// black45 Material palette value.
  static const Color black45 = Color(0x73000000);

  /// black38 Material palette value.
  static const Color black38 = Color(0x61000000);

  /// black26 Material palette value.
  static const Color black26 = Color(0x42000000);

  /// black12 Material palette value.
  static const Color black12 = Color(0x1F000000);

  /// white Material palette value.
  static const Color white = Color(0xFFFFFFFF);

  /// white70 Material palette value.
  static const Color white70 = Color(0xB3FFFFFF);

  /// white60 Material palette value.
  static const Color white60 = Color(0x99FFFFFF);

  /// white54 Material palette value.
  static const Color white54 = Color(0x8AFFFFFF);

  /// white38 Material palette value.
  static const Color white38 = Color(0x62FFFFFF);

  /// white30 Material palette value.
  static const Color white30 = Color(0x4DFFFFFF);

  /// white24 Material palette value.
  static const Color white24 = Color(0x3DFFFFFF);

  /// white12 Material palette value.
  static const Color white12 = Color(0x1FFFFFFF);

  /// white10 Material palette value.
  static const Color white10 = Color(0x1AFFFFFF);

  /// red Material palette value.
  static const MaterialColor red = MaterialColor(0xFFF44336, <int, Color>{
    50: Color(0xFFFFEBEE),
    100: Color(0xFFFFCDD2),
    200: Color(0xFFEF9A9A),
    300: Color(0xFFE57373),
    400: Color(0xFFEF5350),
    500: Color(0xFFF44336),
    600: Color(0xFFE53935),
    700: Color(0xFFD32F2F),
    800: Color(0xFFC62828),
    900: Color(0xFFB71C1C),
  });

  /// redAccent Material palette value.
  static const MaterialAccentColor redAccent =
      MaterialAccentColor(0xFFFF5252, <int, Color>{
        100: Color(0xFFFF8A80),
        200: Color(0xFFFF5252),
        400: Color(0xFFFF1744),
        700: Color(0xFFD50000),
      });

  /// pink Material palette value.
  static const MaterialColor pink = MaterialColor(0xFFE91E63, <int, Color>{
    50: Color(0xFFFCE4EC),
    100: Color(0xFFF8BBD0),
    200: Color(0xFFF48FB1),
    300: Color(0xFFF06292),
    400: Color(0xFFEC407A),
    500: Color(0xFFE91E63),
    600: Color(0xFFD81B60),
    700: Color(0xFFC2185B),
    800: Color(0xFFAD1457),
    900: Color(0xFF880E4F),
  });

  /// pinkAccent Material palette value.
  static const MaterialAccentColor pinkAccent =
      MaterialAccentColor(0xFFFF4081, <int, Color>{
        100: Color(0xFFFF80AB),
        200: Color(0xFFFF4081),
        400: Color(0xFFF50057),
        700: Color(0xFFC51162),
      });

  /// purple Material palette value.
  static const MaterialColor purple = MaterialColor(0xFF9C27B0, <int, Color>{
    50: Color(0xFFF3E5F5),
    100: Color(0xFFE1BEE7),
    200: Color(0xFFCE93D8),
    300: Color(0xFFBA68C8),
    400: Color(0xFFAB47BC),
    500: Color(0xFF9C27B0),
    600: Color(0xFF8E24AA),
    700: Color(0xFF7B1FA2),
    800: Color(0xFF6A1B9A),
    900: Color(0xFF4A148C),
  });

  /// purpleAccent Material palette value.
  static const MaterialAccentColor purpleAccent =
      MaterialAccentColor(0xFFE040FB, <int, Color>{
        100: Color(0xFFEA80FC),
        200: Color(0xFFE040FB),
        400: Color(0xFFD500F9),
        700: Color(0xFFAA00FF),
      });

  /// deepPurple Material palette value.
  static const MaterialColor deepPurple =
      MaterialColor(0xFF673AB7, <int, Color>{
        50: Color(0xFFEDE7F6),
        100: Color(0xFFD1C4E9),
        200: Color(0xFFB39DDB),
        300: Color(0xFF9575CD),
        400: Color(0xFF7E57C2),
        500: Color(0xFF673AB7),
        600: Color(0xFF5E35B1),
        700: Color(0xFF512DA8),
        800: Color(0xFF4527A0),
        900: Color(0xFF311B92),
      });

  /// deepPurpleAccent Material palette value.
  static const MaterialAccentColor deepPurpleAccent =
      MaterialAccentColor(0xFF7C4DFF, <int, Color>{
        100: Color(0xFFB388FF),
        200: Color(0xFF7C4DFF),
        400: Color(0xFF651FFF),
        700: Color(0xFF6200EA),
      });

  /// indigo Material palette value.
  static const MaterialColor indigo = MaterialColor(0xFF3F51B5, <int, Color>{
    50: Color(0xFFE8EAF6),
    100: Color(0xFFC5CAE9),
    200: Color(0xFF9FA8DA),
    300: Color(0xFF7986CB),
    400: Color(0xFF5C6BC0),
    500: Color(0xFF3F51B5),
    600: Color(0xFF3949AB),
    700: Color(0xFF303F9F),
    800: Color(0xFF283593),
    900: Color(0xFF1A237E),
  });

  /// indigoAccent Material palette value.
  static const MaterialAccentColor indigoAccent =
      MaterialAccentColor(0xFF536DFE, <int, Color>{
        100: Color(0xFF8C9EFF),
        200: Color(0xFF536DFE),
        400: Color(0xFF3D5AFE),
        700: Color(0xFF304FFE),
      });

  /// blue Material palette value.
  static const MaterialColor blue = MaterialColor(0xFF2196F3, <int, Color>{
    50: Color(0xFFE3F2FD),
    100: Color(0xFFBBDEFB),
    200: Color(0xFF90CAF9),
    300: Color(0xFF64B5F6),
    400: Color(0xFF42A5F5),
    500: Color(0xFF2196F3),
    600: Color(0xFF1E88E5),
    700: Color(0xFF1976D2),
    800: Color(0xFF1565C0),
    900: Color(0xFF0D47A1),
  });

  /// blueAccent Material palette value.
  static const MaterialAccentColor blueAccent =
      MaterialAccentColor(0xFF448AFF, <int, Color>{
        100: Color(0xFF82B1FF),
        200: Color(0xFF448AFF),
        400: Color(0xFF2979FF),
        700: Color(0xFF2962FF),
      });

  /// lightBlue Material palette value.
  static const MaterialColor lightBlue = MaterialColor(0xFF03A9F4, <int, Color>{
    50: Color(0xFFE1F5FE),
    100: Color(0xFFB3E5FC),
    200: Color(0xFF81D4FA),
    300: Color(0xFF4FC3F7),
    400: Color(0xFF29B6F6),
    500: Color(0xFF03A9F4),
    600: Color(0xFF039BE5),
    700: Color(0xFF0288D1),
    800: Color(0xFF0277BD),
    900: Color(0xFF01579B),
  });

  /// lightBlueAccent Material palette value.
  static const MaterialAccentColor lightBlueAccent =
      MaterialAccentColor(0xFF40C4FF, <int, Color>{
        100: Color(0xFF80D8FF),
        200: Color(0xFF40C4FF),
        400: Color(0xFF00B0FF),
        700: Color(0xFF0091EA),
      });

  /// cyan Material palette value.
  static const MaterialColor cyan = MaterialColor(0xFF00BCD4, <int, Color>{
    50: Color(0xFFE0F7FA),
    100: Color(0xFFB2EBF2),
    200: Color(0xFF80DEEA),
    300: Color(0xFF4DD0E1),
    400: Color(0xFF26C6DA),
    500: Color(0xFF00BCD4),
    600: Color(0xFF00ACC1),
    700: Color(0xFF0097A7),
    800: Color(0xFF00838F),
    900: Color(0xFF006064),
  });

  /// cyanAccent Material palette value.
  static const MaterialAccentColor cyanAccent =
      MaterialAccentColor(0xFF18FFFF, <int, Color>{
        100: Color(0xFF84FFFF),
        200: Color(0xFF18FFFF),
        400: Color(0xFF00E5FF),
        700: Color(0xFF00B8D4),
      });

  /// teal Material palette value.
  static const MaterialColor teal = MaterialColor(0xFF009688, <int, Color>{
    50: Color(0xFFE0F2F1),
    100: Color(0xFFB2DFDB),
    200: Color(0xFF80CBC4),
    300: Color(0xFF4DB6AC),
    400: Color(0xFF26A69A),
    500: Color(0xFF009688),
    600: Color(0xFF00897B),
    700: Color(0xFF00796B),
    800: Color(0xFF00695C),
    900: Color(0xFF004D40),
  });

  /// tealAccent Material palette value.
  static const MaterialAccentColor tealAccent =
      MaterialAccentColor(0xFF64FFDA, <int, Color>{
        100: Color(0xFFA7FFEB),
        200: Color(0xFF64FFDA),
        400: Color(0xFF1DE9B6),
        700: Color(0xFF00BFA5),
      });

  /// green Material palette value.
  static const MaterialColor green = MaterialColor(0xFF4CAF50, <int, Color>{
    50: Color(0xFFE8F5E9),
    100: Color(0xFFC8E6C9),
    200: Color(0xFFA5D6A7),
    300: Color(0xFF81C784),
    400: Color(0xFF66BB6A),
    500: Color(0xFF4CAF50),
    600: Color(0xFF43A047),
    700: Color(0xFF388E3C),
    800: Color(0xFF2E7D32),
    900: Color(0xFF1B5E20),
  });

  /// greenAccent Material palette value.
  static const MaterialAccentColor greenAccent =
      MaterialAccentColor(0xFF69F0AE, <int, Color>{
        100: Color(0xFFB9F6CA),
        200: Color(0xFF69F0AE),
        400: Color(0xFF00E676),
        700: Color(0xFF00C853),
      });

  /// lightGreen Material palette value.
  static const MaterialColor lightGreen =
      MaterialColor(0xFF8BC34A, <int, Color>{
        50: Color(0xFFF1F8E9),
        100: Color(0xFFDCEDC8),
        200: Color(0xFFC5E1A5),
        300: Color(0xFFAED581),
        400: Color(0xFF9CCC65),
        500: Color(0xFF8BC34A),
        600: Color(0xFF7CB342),
        700: Color(0xFF689F38),
        800: Color(0xFF558B2F),
        900: Color(0xFF33691E),
      });

  /// lightGreenAccent Material palette value.
  static const MaterialAccentColor lightGreenAccent =
      MaterialAccentColor(0xFFB2FF59, <int, Color>{
        100: Color(0xFFCCFF90),
        200: Color(0xFFB2FF59),
        400: Color(0xFF76FF03),
        700: Color(0xFF64DD17),
      });

  /// lime Material palette value.
  static const MaterialColor lime = MaterialColor(0xFFCDDC39, <int, Color>{
    50: Color(0xFFF9FBE7),
    100: Color(0xFFF0F4C3),
    200: Color(0xFFE6EE9C),
    300: Color(0xFFDCE775),
    400: Color(0xFFD4E157),
    500: Color(0xFFCDDC39),
    600: Color(0xFFC0CA33),
    700: Color(0xFFAFB42B),
    800: Color(0xFF9E9D24),
    900: Color(0xFF827717),
  });

  /// limeAccent Material palette value.
  static const MaterialAccentColor limeAccent =
      MaterialAccentColor(0xFFEEFF41, <int, Color>{
        100: Color(0xFFF4FF81),
        200: Color(0xFFEEFF41),
        400: Color(0xFFC6FF00),
        700: Color(0xFFAEEA00),
      });

  /// yellow Material palette value.
  static const MaterialColor yellow = MaterialColor(0xFFFFEB3B, <int, Color>{
    50: Color(0xFFFFFDE7),
    100: Color(0xFFFFF9C4),
    200: Color(0xFFFFF59D),
    300: Color(0xFFFFF176),
    400: Color(0xFFFFEE58),
    500: Color(0xFFFFEB3B),
    600: Color(0xFFFDD835),
    700: Color(0xFFFBC02D),
    800: Color(0xFFF9A825),
    900: Color(0xFFF57F17),
  });

  /// yellowAccent Material palette value.
  static const MaterialAccentColor yellowAccent =
      MaterialAccentColor(0xFFFFFF00, <int, Color>{
        100: Color(0xFFFFFF8D),
        200: Color(0xFFFFFF00),
        400: Color(0xFFFFEA00),
        700: Color(0xFFFFD600),
      });

  /// amber Material palette value.
  static const MaterialColor amber = MaterialColor(0xFFFFC107, <int, Color>{
    50: Color(0xFFFFF8E1),
    100: Color(0xFFFFECB3),
    200: Color(0xFFFFE082),
    300: Color(0xFFFFD54F),
    400: Color(0xFFFFCA28),
    500: Color(0xFFFFC107),
    600: Color(0xFFFFB300),
    700: Color(0xFFFFA000),
    800: Color(0xFFFF8F00),
    900: Color(0xFFFF6F00),
  });

  /// amberAccent Material palette value.
  static const MaterialAccentColor amberAccent =
      MaterialAccentColor(0xFFFFD740, <int, Color>{
        100: Color(0xFFFFE57F),
        200: Color(0xFFFFD740),
        400: Color(0xFFFFC400),
        700: Color(0xFFFFAB00),
      });

  /// orange Material palette value.
  static const MaterialColor orange = MaterialColor(0xFFFF9800, <int, Color>{
    50: Color(0xFFFFF3E0),
    100: Color(0xFFFFE0B2),
    200: Color(0xFFFFCC80),
    300: Color(0xFFFFB74D),
    400: Color(0xFFFFA726),
    500: Color(0xFFFF9800),
    600: Color(0xFFFB8C00),
    700: Color(0xFFF57C00),
    800: Color(0xFFEF6C00),
    900: Color(0xFFE65100),
  });

  /// orangeAccent Material palette value.
  static const MaterialAccentColor orangeAccent =
      MaterialAccentColor(0xFFFFAB40, <int, Color>{
        100: Color(0xFFFFD180),
        200: Color(0xFFFFAB40),
        400: Color(0xFFFF9100),
        700: Color(0xFFFF6D00),
      });

  /// deepOrange Material palette value.
  static const MaterialColor deepOrange =
      MaterialColor(0xFFFF5722, <int, Color>{
        50: Color(0xFFFBE9E7),
        100: Color(0xFFFFCCBC),
        200: Color(0xFFFFAB91),
        300: Color(0xFFFF8A65),
        400: Color(0xFFFF7043),
        500: Color(0xFFFF5722),
        600: Color(0xFFF4511E),
        700: Color(0xFFE64A19),
        800: Color(0xFFD84315),
        900: Color(0xFFBF360C),
      });

  /// deepOrangeAccent Material palette value.
  static const MaterialAccentColor deepOrangeAccent =
      MaterialAccentColor(0xFFFF6E40, <int, Color>{
        100: Color(0xFFFF9E80),
        200: Color(0xFFFF6E40),
        400: Color(0xFFFF3D00),
        700: Color(0xFFDD2C00),
      });

  /// brown Material palette value.
  static const MaterialColor brown = MaterialColor(0xFF795548, <int, Color>{
    50: Color(0xFFEFEBE9),
    100: Color(0xFFD7CCC8),
    200: Color(0xFFBCAAA4),
    300: Color(0xFFA1887F),
    400: Color(0xFF8D6E63),
    500: Color(0xFF795548),
    600: Color(0xFF6D4C41),
    700: Color(0xFF5D4037),
    800: Color(0xFF4E342E),
    900: Color(0xFF3E2723),
  });

  /// grey Material palette value.
  static const MaterialColor grey = MaterialColor(0xFF9E9E9E, <int, Color>{
    50: Color(0xFFFAFAFA),
    100: Color(0xFFF5F5F5),
    200: Color(0xFFEEEEEE),
    300: Color(0xFFE0E0E0),
    350: Color(
      0xFFD6D6D6,
    ), // only for raised button while pressed in light theme
    400: Color(0xFFBDBDBD),
    500: Color(0xFF9E9E9E),
    600: Color(0xFF757575),
    700: Color(0xFF616161),
    800: Color(0xFF424242),
    850: Color(0xFF303030), // only for background color in dark theme
    900: Color(0xFF212121),
  });

  /// blueGrey Material palette value.
  static const MaterialColor blueGrey = MaterialColor(0xFF607D8B, <int, Color>{
    50: Color(0xFFECEFF1),
    100: Color(0xFFCFD8DC),
    200: Color(0xFFB0BEC5),
    300: Color(0xFF90A4AE),
    400: Color(0xFF78909C),
    500: Color(0xFF607D8B),
    600: Color(0xFF546E7A),
    700: Color(0xFF455A64),
    800: Color(0xFF37474F),
    900: Color(0xFF263238),
  });

  /// primaries Material palette value.
  static const List<MaterialColor> primaries = <MaterialColor>[
    red,
    pink,
    purple,
    deepPurple,
    indigo,
    blue,
    lightBlue,
    cyan,
    teal,
    green,
    lightGreen,
    lime,
    yellow,
    amber,
    orange,
    deepOrange,
    brown,
    // The grey swatch is intentionally omitted because when picking a color
    // randomly from this list to colorize an application, picking grey suddenly
    // makes the app look disabled.
    blueGrey,
  ];

  /// accents Material palette value.
  static const List<MaterialAccentColor> accents = <MaterialAccentColor>[
    redAccent,
    pinkAccent,
    purpleAccent,
    deepPurpleAccent,
    indigoAccent,
    blueAccent,
    lightBlueAccent,
    cyanAccent,
    tealAccent,
    greenAccent,
    lightGreenAccent,
    limeAccent,
    yellowAccent,
    amberAccent,
    orangeAccent,
    deepOrangeAccent,
  ];
}
