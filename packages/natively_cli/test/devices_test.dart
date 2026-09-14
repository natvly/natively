import 'dart:convert';

import 'package:natively_cli/natively_cli.dart';
import 'package:test/test.dart';

class _FakeDeviceDiscovery implements DeviceDiscoveryService {
  _FakeDeviceDiscovery(this.devices);

  final List<NativelyDevice> devices;

  @override
  Future<List<NativelyDevice>> discoverDevices() async => devices;
}

void main() {
  group('DevicesCommand', () {
    test('handles empty device list gracefully', () async {
      final discovery = _FakeDeviceDiscovery([]);
      final command = DevicesCommand(service: discovery);

      final outLines = <String>[];
      final code = await command.run([], onOut: outLines.add);
      expect(code, equals(0));
      final text = outLines.join('\n');
      expect(
        text,
        contains('No supported connected devices or simulators found.'),
      );
    });

    test('prints formatted tabular list of devices and simulators', () async {
      final discovery = _FakeDeviceDiscovery([
        const NativelyDevice(
          id: 'apple-sim-1',
          name: 'iPhone 16 Pro',
          platform: 'iOS',
          category: DeviceCategory.simulator,
          status: 'Booted',
        ),
        const NativelyDevice(
          id: 'android-emu-1',
          name: 'Pixel 8 Emulator',
          platform: 'Android',
          category: DeviceCategory.emulator,
          status: 'device',
        ),
      ]);

      final command = DevicesCommand(service: discovery);
      final outLines = <String>[];
      final code = await command.run([], onOut: outLines.add);
      expect(code, equals(0));

      final text = outLines.join('\n');
      expect(text, contains('Found 2 connected device(s) or simulator(s)'));
      expect(text, contains('iPhone 16 Pro'));
      expect(text, contains('apple-sim-1'));
      expect(text, contains('iOS'));
      expect(text, contains('Simulator'));
      expect(text, contains('Pixel 8 Emulator'));
      expect(text, contains('android-emu-1'));
      expect(text, contains('Android'));
      expect(text, contains('Emulator'));
    });

    test('supports --machine machine-readable JSON output', () async {
      final discovery = _FakeDeviceDiscovery([
        const NativelyDevice(
          id: 'apple-sim-1',
          name: 'iPhone 16 Pro',
          platform: 'iOS',
          category: DeviceCategory.simulator,
          status: 'Booted',
        ),
      ]);

      final command = DevicesCommand(service: discovery);
      final outLines = <String>[];
      final code = await command.run(['--machine'], onOut: outLines.add);
      expect(code, equals(0));

      final jsonStr = outLines.join('');
      final decoded = (jsonDecode(jsonStr) as List<dynamic>)
          .cast<Map<String, dynamic>>();
      expect(decoded.length, equals(1));
      expect(decoded[0]['id'], equals('apple-sim-1'));
      expect(decoded[0]['name'], equals('iPhone 16 Pro'));
      expect(decoded[0]['platform'], equals('iOS'));
      expect(decoded[0]['category'], equals('Simulator'));
    });
  });
}
