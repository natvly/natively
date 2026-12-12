import 'dart:convert';
import 'dart:io';

import 'package:natively_foundation/natively_foundation.dart';
import 'package:test/test.dart';

void main() {
  const palette = <String, Color>{
    'transparent': Colors.transparent,
    'black': Colors.black,
    'black87': Colors.black87,
    'black54': Colors.black54,
    'black45': Colors.black45,
    'black38': Colors.black38,
    'black26': Colors.black26,
    'black12': Colors.black12,
    'white': Colors.white,
    'white70': Colors.white70,
    'white60': Colors.white60,
    'white54': Colors.white54,
    'white38': Colors.white38,
    'white30': Colors.white30,
    'white24': Colors.white24,
    'white12': Colors.white12,
    'white10': Colors.white10,
    'red': Colors.red,
    'redAccent': Colors.redAccent,
    'pink': Colors.pink,
    'pinkAccent': Colors.pinkAccent,
    'purple': Colors.purple,
    'purpleAccent': Colors.purpleAccent,
    'deepPurple': Colors.deepPurple,
    'deepPurpleAccent': Colors.deepPurpleAccent,
    'indigo': Colors.indigo,
    'indigoAccent': Colors.indigoAccent,
    'blue': Colors.blue,
    'blueAccent': Colors.blueAccent,
    'lightBlue': Colors.lightBlue,
    'lightBlueAccent': Colors.lightBlueAccent,
    'cyan': Colors.cyan,
    'cyanAccent': Colors.cyanAccent,
    'teal': Colors.teal,
    'tealAccent': Colors.tealAccent,
    'green': Colors.green,
    'greenAccent': Colors.greenAccent,
    'lightGreen': Colors.lightGreen,
    'lightGreenAccent': Colors.lightGreenAccent,
    'lime': Colors.lime,
    'limeAccent': Colors.limeAccent,
    'yellow': Colors.yellow,
    'yellowAccent': Colors.yellowAccent,
    'amber': Colors.amber,
    'amberAccent': Colors.amberAccent,
    'orange': Colors.orange,
    'orangeAccent': Colors.orangeAccent,
    'deepOrange': Colors.deepOrange,
    'deepOrangeAccent': Colors.deepOrangeAccent,
    'brown': Colors.brown,
    'grey': Colors.grey,
    'blueGrey': Colors.blueGrey,
  };

  test(
    'all named primaries and shade entries match the pinned Material source',
    () {
      final local = File('test/fixtures/flutter_material_palette.json');
      final file = local.existsSync()
          ? local
          : File(
              'packages/natively_foundation/test/fixtures/flutter_material_palette.json',
            );
      final expected =
          jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
      expect(palette.keys, unorderedEquals(expected.keys));
      for (final entry in palette.entries) {
        final record = expected[entry.key] as Map<String, Object?>;
        expect(entry.value.toARGB32(), record['primary'], reason: entry.key);
        final shades = record['shades'] as Map<String, Object?>;
        if (entry.value is ColorSwatch<int>) {
          final swatch = entry.value as ColorSwatch<int>;
          expect(swatch.keys, unorderedEquals(shades.keys.map(int.parse)));
          for (final shade in shades.entries) {
            expect(
              swatch[int.parse(shade.key)]!.toARGB32(),
              shade.value,
              reason: '${entry.key}[${shade.key}]',
            );
          }
        } else {
          expect(shades, isEmpty);
        }
      }
      expect(Colors.primaries.length, 18);
      expect(Colors.accents.length, 16);
    },
  );
}
