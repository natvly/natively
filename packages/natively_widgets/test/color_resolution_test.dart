import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/color_resolution.dart';
import 'package:natively_widgets/src/native_control.dart'
    show NativeHostElement;
import 'package:natively_widgets/src/presentation_root.dart';
import 'package:test/test.dart';

final class _SnapshotService implements ColorSnapshotService {
  _SnapshotService({this.version = 1});

  @override
  final int version;

  final calls = <int>[];

  @override
  Color resolve(int nativeNodeId, Color color) {
    calls.add(nativeNodeId);
    return const Color(0xff123456);
  }
}

void main() {
  const label = Color.iosSystem(
    IOSSystemColor.label,
    fallback: Color(0xffabcdef),
  );

  (NativeControlRootElement, Element) fixture(_SnapshotService service) {
    final root = NativeControlRoot(
      colorSnapshotService: service,

      child: Container(
        color: label,

        child: const SizedBox(width: 40, height: 40),
      ),
    ).createElement();
    root.mount(null, null);
    root.layoutNode.attach(LayoutOwner());
    root.layoutNode.layout(
      const BoxConstraints.tightFor(width: 100, height: 100),
    );
    final tree = root.materialiseIncremental(const NativeTreeSnapshot.empty());
    root.acknowledgePendingMutations(snapshot: tree);
    late Element child;
    root.visitChildren((element) => child = element);
    return (root, child);
  }

  test(
    'snapshot runs after the current stack against a committed ancestor',
    () async {
      final service = _SnapshotService();
      final (root, child) = fixture(service);
      final result = resolveColor(child, label);
      expect(service.calls, isEmpty);
      expect(await result, const Color(0xff123456));
      expect(service.calls, hasLength(1));
      expect(
        root.hasCommittedNativeNode(NativeNodeId(service.calls.single)),
        isTrue,
      );
      expect(() => label.a, throwsStateError);
      root.deactivate();
      root.unmount();
    },
  );

  test('a context removed before the read never reaches native code', () async {
    final service = _SnapshotService();
    final (root, child) = fixture(service);
    final result = resolveColor(child, label);
    root.deactivate();
    root.unmount();
    await expectLater(result, throwsStateError);
    expect(service.calls, isEmpty);
  });

  test('numeric input is returned without a native query', () async {
    final service = _SnapshotService();
    final (root, child) = fixture(service);
    const value = Color.from(alpha: .7, red: .1, green: .2, blue: .3);
    expect(await resolveColor(child, value), same(value));
    expect(service.calls, isEmpty);
    root.deactivate();
    root.unmount();
  });

  test(
    'Android evaluates the authored fallback without a native color capability',
    () async {
      final service = _SnapshotService(version: 0);
      final root = NativeControlRoot(
        colorSnapshotService: service,

        child: const SizedBox(width: 40, height: 40),
      ).createElement();
      root.updateMeasurementContext(
        const ConfiguredButtonMeasurementContext(
          platform: 2,
          mappingVersion: 3,
          metricContextSerial: 1,
          density: 1,
          locale: 'en',
          resourceIdentity: 'color-fallback',
        ),
      );
      root.mount(null, null);
      late Element child;
      root.visitChildren((element) => child = element);
      final result = await resolveColor(child, label.withValues(alpha: .5));
      expect(result.toARGB32(), 0x80abcdef);
      expect(service.calls, isEmpty);
      root.deactivate();
      root.unmount();
    },
  );

  test('a pending leaf uses its nearest committed native ancestor', () async {
    final service = _SnapshotService();
    final root = NativeControlRoot(
      colorSnapshotService: service,

      child: const DecoratedBox(decoration: BoxDecoration(color: label)),
    ).createElement()..mount(null, null);
    root.layoutNode.attach(LayoutOwner());
    root.layoutNode.layout(
      const BoxConstraints.tightFor(width: 100, height: 100),
    );
    root.acknowledgePendingMutations(
      snapshot: root.materialiseIncremental(const NativeTreeSnapshot.empty()),
    );
    late NativeHostElement committed;
    root.visitChildren((element) => committed = element as NativeHostElement);
    root.update(
      NativeControlRoot(
        colorSnapshotService: service,

        child: const DecoratedBox(
          decoration: BoxDecoration(color: label),

          child: DecoratedBox(decoration: BoxDecoration(color: label)),
        ),
      ),
    );
    late Element pending;
    committed.visitChildren((element) => pending = element);
    expect(await resolveColor(pending, label), const Color(0xff123456));
    expect(service.calls, [committed.nativeId.value]);
    root.deactivate();
    root.unmount();
  });

  test(
    'an uncommitted presentation cannot borrow the opening page environment',
    () async {
      final service = _SnapshotService();
      final (root, _) = fixture(service);
      root.update(
        NativeControlRoot(
          colorSnapshotService: service,

          child: NativePresentationRoot(
            key: const ValueKey('pending-dialog'),
            environment: null,
            textDirection: TextDirection.ltr,
            content: null,
          ),
        ),
      );
      late Element pending;
      root.visitChildren((element) => pending = element);
      await expectLater(resolveColor(pending, label), throwsStateError);
      expect(service.calls, isEmpty);
      root.deactivate();
      root.unmount();
    },
  );
  test(
    'Android sources select the native UIKit fallback before snapshot',
    () async {
      final service = _SnapshotService();
      final (root, child) = fixture(service);
      const value = Color.androidSystem(
        AndroidSystemColor.onSurface,
        fallback: label,
      );
      expect(await resolveColor(child, value), const Color(0xff123456));
      expect(service.calls, hasLength(1));
      root.deactivate();
      root.unmount();
    },
  );

  test('older Android host rejects native sources before any mutation', () {
    final service = _SnapshotService();
    final (root, _) = fixture(service);
    root.updateMeasurementContext(
      const ConfiguredButtonMeasurementContext(
        platform: 2,
        mappingVersion: 3,
        metricContextSerial: 1,
        density: 1,
        locale: 'en',
        resourceIdentity: 'old-android-color-host',
      ),
    );
    expect(
      () => root.colorForHost(
        const Color.androidTheme(
          AndroidThemeColor.primary,
          fallback: Color(0xff102030),
        ),
      ),
      throwsUnsupportedError,
    );
    root.deactivate();
    root.unmount();
  });
}
