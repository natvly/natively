import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:natively_layout/natively_layout.dart';
import 'package:test/test.dart';

Future<void> main() async {
  final library = await Isolate.resolvePackageUri(
    Uri.parse('package:natively_layout/natively_layout.dart'),
  );
  final fixture =
      jsonDecode(
            File.fromUri(
              library!.resolve(
                '../../../docs/tasks/reusable_image_composition_2026-11-07/evidence/flutter-image-sizing.json',
              ),
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;

  for (final value in fixture['cases'] as List) {
    final sample = value as Map<String, dynamic>;
    test('pinned Flutter sizing: ${sample['name']}', () {
      final bounds = sample['constraints'] as Map<String, dynamic>;
      final result = sample['result'] as List;
      final node = ImageLayoutNode()
        ..configure(
          pixelSize: sample['pixelWidth'] == null
              ? null
              : Size(
                  (sample['pixelWidth'] as num).toDouble(),
                  (sample['pixelHeight'] as num).toDouble(),
                ),
          scale: (sample['scale'] as num).toDouble(),
          width: (sample['width'] as num?)?.toDouble(),
          height: (sample['height'] as num?)?.toDouble(),
        );
      node.layout(
        BoxConstraints(
          minWidth: (bounds['minWidth'] as num).toDouble(),
          maxWidth: (bounds['maxWidth'] as num?)?.toDouble() ?? double.infinity,
          minHeight: (bounds['minHeight'] as num).toDouble(),
          maxHeight:
              (bounds['maxHeight'] as num?)?.toDouble() ?? double.infinity,
        ),
      );
      expect(node.size.width, closeTo(result[0] as num, 1e-9));
      expect(node.size.height, closeTo(result[1] as num, 1e-9));
    });
  }

  test('generated finite constraints always contain the result', () {
    final random = Random(48);
    final node = ImageLayoutNode();
    for (var index = 0; index < 2000; index++) {
      final minWidth = random.nextDouble() * 100;
      final minHeight = random.nextDouble() * 100;
      final bounds = BoxConstraints(
        minWidth: minWidth,
        maxWidth: minWidth + random.nextDouble() * 300,
        minHeight: minHeight,
        maxHeight: minHeight + random.nextDouble() * 300,
      );
      node.configure(
        pixelSize: index.isEven
            ? Size(1 + random.nextDouble() * 500, 1 + random.nextDouble() * 500)
            : null,
        scale: 0.1 + random.nextDouble() * 5,
        width: index % 3 == 0 ? random.nextDouble() * 500 : null,
        height: index % 5 == 0 ? random.nextDouble() * 500 : null,
      );
      node.layout(bounds);
      expect(
        node.size.width,
        inInclusiveRange(bounds.minWidth, bounds.maxWidth),
      );
      expect(
        node.size.height,
        inInclusiveRange(bounds.minHeight, bounds.maxHeight),
      );
    }
  });
}
