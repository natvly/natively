import 'package:natively_runtime/natively_runtime.dart';

void main() {
  // Standalone Dart has no managed debug compiler, so metadata is optional.
  final location = readWidgetCreationLocation(Object());
  if (location == null) {
    print('No creation location available');
    return;
  }
  print('${location.file}:${location.line}:${location.column}');
}
