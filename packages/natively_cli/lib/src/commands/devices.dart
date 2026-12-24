import 'dart:convert';
import 'dart:io';

import '../cache/runtime_cache.dart';
import '../command_runner.dart';
import '../manifest/runtime_manifest.dart';

/// Target device category.
enum DeviceCategory { simulator, emulator, physical }

/// Normalized Natively device model.
class NativelyDevice {
  const NativelyDevice({
    required this.id,
    required this.name,
    required this.platform,
    required this.category,
    required this.status,
  });

  final String id;
  final String name;
  final String platform;
  final DeviceCategory category;
  final String status;

  String get categoryName => switch (category) {
    DeviceCategory.simulator => 'Simulator',
    DeviceCategory.emulator => 'Emulator',
    DeviceCategory.physical => 'Physical Device',
  };
}

/// Interface for device discovery to support unit testing.
abstract class DeviceDiscoveryService {
  Future<List<NativelyDevice>> discoverDevices();
}

/// Real device discovery service using managed toolchain and platform tools.
class RealDeviceDiscoveryService implements DeviceDiscoveryService {
  RealDeviceDiscoveryService({RuntimeCache? cache, RuntimeManifest? manifest})
    : cache = cache ?? RuntimeCache(),
      manifest = manifest ?? RuntimeManifest.canonical;

  final RuntimeCache cache;
  final RuntimeManifest manifest;

  @override
  Future<List<NativelyDevice>> discoverDevices() async {
    final devices = <NativelyDevice>[];

    // Try runtime-managed discovery first if installed.
    if (cache.verifyRuntime(manifest)) {
      final runtimeDir = cache.runtimeDirectory(manifest);
      final command = RuntimeCache.flutterCommand(runtimeDir.path, [
        'devices',
        '--machine',
      ]);
      if (File(command.executable).existsSync()) {
        try {
          final res = await Process.run(
            command.executable,
            command.arguments,
            environment: {
              'FLUTTER_ROOT': runtimeDir.path,
              'FLUTTER_STORAGE_BASE_URL': manifest.flutterStorageBaseUrl,
              'FLUTTER_PREBUILT_ENGINE_VERSION': manifest.flutterEngineRevision,
              'FLUTTER_REALM': '',
            },
          );
          if (res.exitCode == 0) {
            final parsed = _parseFlutterDevicesJson(res.stdout.toString());
            if (parsed.isNotEmpty) {
              return parsed;
            }
          }
        } on ProcessException {
          // Optional platform executable is absent; try the next discovery backend.
        }
      }
    }

    // Platform tool fallbacks:
    // 1. iOS Simulators on macOS via simctl
    if (Platform.isMacOS) {
      try {
        final simctlRes = await Process.run('xcrun', [
          'simctl',
          'list',
          'devices',
          'available',
          '-j',
        ]);
        if (simctlRes.exitCode == 0) {
          devices.addAll(_parseSimctlJson(simctlRes.stdout.toString()));
        }
      } on ProcessException {
        // Optional platform executable is absent; try the next discovery backend.
      }
    }

    // 2. Android devices via adb
    try {
      final adbRes = await Process.run('adb', ['devices', '-l']);
      if (adbRes.exitCode == 0) {
        devices.addAll(_parseAdbOutput(adbRes.stdout.toString()));
      }
    } on ProcessException {
      // Optional platform executable is absent; try the next discovery backend.
    }

    return devices;
  }

  List<NativelyDevice> _parseFlutterDevicesJson(String jsonStr) {
    final list = <NativelyDevice>[];
    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is List) {
        for (final item in decoded) {
          if (item is Map) {
            final targetPlatform = item['targetPlatform']?.toString() ?? '';
            if (targetPlatform.contains('ios') ||
                targetPlatform.contains('android')) {
              final isSimulator = item['emulator'] == true;
              final platform = targetPlatform.contains('ios')
                  ? 'iOS'
                  : 'Android';
              final category = isSimulator
                  ? (platform == 'iOS'
                        ? DeviceCategory.simulator
                        : DeviceCategory.emulator)
                  : DeviceCategory.physical;

              list.add(
                NativelyDevice(
                  id: item['id']?.toString() ?? '',
                  name: item['name']?.toString() ?? 'Unknown',
                  platform: platform,
                  category: category,
                  status: 'available',
                ),
              );
            }
          }
        }
      }
    } on FormatException {
      throw const FormatException("Device discovery returned invalid JSON");
    }
    return list;
  }

  List<NativelyDevice> _parseSimctlJson(String jsonStr) {
    final list = <NativelyDevice>[];
    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is Map && decoded['devices'] is Map) {
        final devicesMap = decoded['devices'] as Map;
        for (final entry in devicesMap.entries) {
          final runtimeKey = entry.key.toString();
          if (!runtimeKey.contains('iOS')) continue;
          final devList = entry.value;
          if (devList is List) {
            for (final d in devList) {
              if (d is Map && d['isAvailable'] == true) {
                list.add(
                  NativelyDevice(
                    id: d['udid']?.toString() ?? '',
                    name: d['name']?.toString() ?? 'iOS Simulator',
                    platform: 'iOS',
                    category: DeviceCategory.simulator,
                    status: d['state']?.toString() ?? 'Shutdown',
                  ),
                );
              }
            }
          }
        }
      }
    } on FormatException {
      throw const FormatException("Device discovery returned invalid JSON");
    }
    return list;
  }

  List<NativelyDevice> _parseAdbOutput(String output) {
    final list = <NativelyDevice>[];
    final lines = output.split('\n');
    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.startsWith('List of devices')) continue;
      final parts = trimmed.split(RegExp(r'\s+'));
      if (parts.length >= 2) {
        final id = parts[0];
        final state = parts[1];
        if (state == 'device') {
          final isEmulator = id.startsWith('emulator-');
          list.add(
            NativelyDevice(
              id: id,
              name: isEmulator
                  ? 'Android Emulator ($id)'
                  : 'Android Device ($id)',
              platform: 'Android',
              category: isEmulator
                  ? DeviceCategory.emulator
                  : DeviceCategory.physical,
              status: 'connected',
            ),
          );
        }
      }
    }
    return list;
  }
}

/// Lists all available targets (devices, simulators, emulators) for Natively.
class DevicesCommand extends NativelyCommand {
  const DevicesCommand({this.service});

  final DeviceDiscoveryService? service;

  @override
  String get name => 'devices';

  @override
  String get description =>
      'List connected physical devices and available simulators/emulators.';

  @override
  String get usage => 'natively devices [--machine]';

  @override
  Future<int> run(
    List<String> args, {
    void Function(String line)? onOut,
    void Function(String line)? onErr,
  }) async {
    if (args.any((arg) => arg != '--machine')) {
      (onErr ?? print)('Usage: $usage');
      return 64;
    }
    final out = onOut ?? print;
    final discovery = service ?? RealDeviceDiscoveryService();

    final devices = await discovery.discoverDevices();
    if (args.contains('--machine')) {
      final encoded = jsonEncode(
        devices
            .map(
              (d) => {
                'id': d.id,
                'name': d.name,
                'platform': d.platform,
                'category': d.categoryName,
                'status': d.status,
              },
            )
            .toList(),
      );
      out(encoded);
      return 0;
    }

    if (devices.isEmpty) {
      out('No supported connected devices or simulators found.');
      out('\nTo see available platforms, run "natively doctor".');
      return 0;
    }

    out('Found ${devices.length} connected device(s) or simulator(s):\n');

    final idLen = devices.fold(2, (m, d) => d.id.length > m ? d.id.length : m);
    final nameLen = devices.fold(
      4,
      (m, d) => d.name.length > m ? d.name.length : m,
    );
    final platLen = devices.fold(
      8,
      (m, d) => d.platform.length > m ? d.platform.length : m,
    );
    final catLen = devices.fold(
      8,
      (m, d) => d.categoryName.length > m ? d.categoryName.length : m,
    );

    final header =
        '${'Name'.padRight(nameLen)} • ${'Device ID'.padRight(idLen)} • ${'Platform'.padRight(platLen)} • ${'Category'.padRight(catLen)} • Status';
    out(header);
    out('-' * header.length);

    for (final d in devices) {
      out(
        '${d.name.padRight(nameLen)} • ${d.id.padRight(idLen)} • ${d.platform.padRight(platLen)} • ${d.categoryName.padRight(catLen)} • ${d.status}',
      );
    }

    out('\nRun your application with:\n  natively run -d <device-id>');
    return 0;
  }
}
