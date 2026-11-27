import 'dart:io';

import 'package:natively/natively.dart';

import 'contact_row.dart';
import 'layout_steps.dart';
import 'task_list.dart';

void main() {
  final selection = File('${Directory.systemTemp.path}/natively-layout-case');
  final example = selection.existsSync()
      ? selection.readAsStringSync().trim()
      : const String.fromEnvironment(
          'NATIVELY_LAYOUT_CASE',
          defaultValue: 'name',
        );

  switch (example) {
    case 'contact':
      runApp(const NativeApp(home: ContactPage()));
    case 'list':
      runApp(const NativeApp(home: TaskListPage()));
    default:
      runApp(
        NativeApp(
          themeMode: ThemeMode.dark,
          home: LayoutExamplesPage(example: example),
        ),
      );
  }
}

class LayoutExamplesPage extends StatelessWidget {
  const LayoutExamplesPage({super.key, required this.example});

  final String example;

  static const _longName = 'Alexandria Montgomery-Wellington';

  @override
  Widget build(BuildContext context) {
    final Widget child = switch (example) {
      'name' => const ContactNameStep(),
      'padding' => const PaddedNameStep(),
      'row' => const AvatarAndNameStep(),
      'column' => const ContactLabelsStep(),
      'overflow' => const ContactWidthExample(name: _longName, fit: null),
      'ellipsis' => const ContactWidthExample(
        name: _longName,
        fit: FlexFit.tight,
      ),
      'flexible' => const ContactWidthExample(
        name: 'Maya Chen',
        fit: FlexFit.loose,
      ),
      'expanded' => const ContactWidthExample(
        name: 'Maya Chen',
        fit: FlexFit.tight,
      ),
      'axis-row' => const RowExample(spacing: 6),
      'axis-column' => const Center(child: ColumnExample()),
      'start' => const RowExample(),
      'center' => const RowExample(alignment: MainAxisAlignment.center),
      'space-between' => const RowExample(
        alignment: MainAxisAlignment.spaceBetween,
      ),
      'grid' => const GridExample(),
      'stack' => const Center(child: StackExample()),
      _ => throw ArgumentError.value(example, 'NATIVELY_LAYOUT_CASE'),
    };

    final height = switch (example) {
      'axis-row' || 'axis-column' => 116.0,
      'grid' => 108.0,
      'stack' => 74.0,
      'row' ||
      'column' ||
      'overflow' ||
      'ellipsis' ||
      'flexible' ||
      'expanded' => 70.0,
      _ => 54.0,
    };

    return Scaffold(
      appBar: const AppBar(title: Text('Layout examples')),

      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,

          child: SizedBox(
            width: 300,
            height: height,

            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xff171b26),
                border: Border.all(color: const Color(0xff70819f)),
              ),

              child: Align(alignment: Alignment.topLeft, child: child),
            ),
          ),
        ),
      ),
    );
  }
}
