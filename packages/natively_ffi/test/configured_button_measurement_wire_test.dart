import 'dart:convert';
import 'dart:ffi';
import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:test/test.dart';

const _context = NativeConfiguredButtonContext(
  platform: 1,
  mappingVersion: 1,
  metricContextSerial: 7,
  density: 2,
  locale: 'en',
  resourceIdentity: 'r',
);

// Handwritten little-endian fixtures from ADR-0037's byte-offset tables.
const _contextRequest =
    '4e41544d03000000010000000c000000'
    '0c0000000000000001000100';
const _contextResponse =
    '4e41545203000000010000002b000000'
    '2b00000000000000000000000100000001000000'
    '070000000000000000000000000000400200656e010072';
const _emptyRecord =
    '670000000100000001000100010000000700000000000000'
    '0100720200656e0000000000000040000000000000000000002c40'
    '9001000100000000000000000000f03f0000000000000040'
    '00000000000054400000000000000840000000000080564001000000';
const _unicodeRecord =
    '6e0000000100000001000100010000000700000000000000'
    '0100720200656e00000000000000400700476f20f09f90a600000000000000002c40'
    '9001000100000000000000000000f03f0000000000000040'
    '00000000000054400000000000000840000000000080564001000000';
const _fitResponse =
    '4e415452030000000100000034000000'
    '3400000001000000000000000000000000a054400000000000003f40'
    '000000000000000000000000000000000700000000000000';

Uint8List _hex(String value) => Uint8List.fromList([
  for (var offset = 0; offset < value.length; offset += 2)
    int.parse(value.substring(offset, offset + 2), radix: 16),
]);

NativeConfiguredButtonRequest _request(String title) =>
    NativeConfiguredButtonRequest(
      context: _context,
      title: title,
      minWidth: 2,
      maxWidth: 80,
      minHeight: 3,
      maxHeight: 90,
    );

void main() {
  test('label variant capability leaves existing context bytes intact', () {
    for (final capability in [null, 1, 2]) {
      final bindings = _Bindings(3, labelVariantsVersion: capability);
      final context = FfiMeasurementTransport(
        bindings: bindings,
      ).queryButtonContext();
      expect(context.labelButtonVariantsVersion, capability ?? 0);
      expect(bindings.observedRequests.single, _hex(_contextRequest));
    }
  });

  test(
    'UIKit badge capability leaves navigation tiers and measurement bytes intact',
    () {
      for (final tier in [12, 13, 14, 16]) {
        for (final badge in [null, 1]) {
          final bindings = _Bindings(
            3,
            navigationTier: tier,
            badgeVersion: badge,
          );
          final context = FfiMeasurementTransport(
            bindings: bindings,
          ).queryButtonContext();

          expect(context.navigationBarOptionsVersion, tier);
          expect(context.iosNavigationBarBadgeAppearanceVersion, badge ?? 0);
          expect(bindings.observedRequests.single, _hex(_contextRequest));
        }
      }
    },
  );

  test(
    'UIKit bar paint negotiation leaves measurement and badge options intact',
    () {
      for (final capability in [null, 0, 1, 2]) {
        final bindings = _Bindings(
          3,
          navigationTier: 13,
          badgeVersion: 1,
          barAppearanceVersion: capability,
        );
        final context = FfiMeasurementTransport(
          bindings: bindings,
        ).queryButtonContext();

        expect(context.navigationBarOptionsVersion, 13);
        expect(context.iosNavigationBarBadgeAppearanceVersion, 1);
        expect(context.iosNavigationBarAppearanceVersion, capability ?? 0);
        expect(bindings.observedRequests.single, _hex(_contextRequest));
      }
    },
  );

  test(
    'AppBar paint capability leaves context bytes and navigation intact',
    () {
      for (final capability in [null, 0, 1, 2, 3]) {
        final bindings = _Bindings(
          3,
          navigationTier: 13,
          paintVersion: capability,
        );
        final context = FfiMeasurementTransport(
          bindings: bindings,
        ).queryButtonContext();

        expect(context.appBarPaintVersion, capability ?? 0);
        expect(context.navigationBarOptionsVersion, 13);
        expect(bindings.observedRequests.single, _hex(_contextRequest));
      }
    },
  );

  test('AppBar status capability is independent of context and paint', () {
    for (final version in [null, 0, 1]) {
      final bindings = _Bindings(
        3,
        paintVersion: 3,
        statusIconVersion: version,
      );
      final context = FfiMeasurementTransport(
        bindings: bindings,
      ).queryButtonContext();
      expect(context.appBarStatusIconVersion, version ?? 0);
      expect(context.appBarPaintVersion, 3);
      expect(bindings.observedRequests.single, _hex(_contextRequest));
    }
  });

  test('compact AppBar surface capability leaves context bytes unchanged', () {
    for (final version in [null, 1, 2]) {
      final bindings = _Bindings(
        3,
        paintVersion: 2,
        edgeSurfaceVersion: version,
      );
      final context = FfiMeasurementTransport(
        bindings: bindings,
      ).queryButtonContext();

      expect(context.appBarEdgeSurfaceVersion, version ?? 0);
      expect(context.appBarPaintVersion, 2);
      expect(bindings.observedRequests.single, _hex(_contextRequest));
    }
  });

  test('glass capability leaves the existing context packet intact', () {
    for (final (glass, fallback) in [
      (null, null),
      (0, 1),
      (1, null),
      (2, 0),
      (3, 2),
    ]) {
      final bindings = _Bindings(
        3,
        glassVersion: glass,
        glassFallback: fallback,
      );
      final context = FfiMeasurementTransport(
        bindings: bindings,
      ).queryButtonContext();
      expect(context.iosGlassVersion, glass ?? 0);
      expect(context.glassFallbackVersion, fallback ?? 0);
      expect(bindings.observedRequests.single, _hex(_contextRequest));
    }
  });

  test('standalone persistent Search capability leaves other tiers intact', () {
    for (final version in [null, 0, 1, 2]) {
      final bindings = _Bindings(
        3,
        navigationTier: 12,
        badgeVersion: 1,
        persistentSearchVersion: version,
      );
      final context = FfiMeasurementTransport(
        bindings: bindings,
      ).queryButtonContext();

      expect(context.navigationBarOptionsVersion, 12);
      expect(context.iosNavigationBarBadgeAppearanceVersion, 1);
      expect(context.iosStandalonePersistentSearchVersion, version ?? 0);
      expect(bindings.observedRequests.single, _hex(_contextRequest));
    }
  });

  test('image capability is independent and absent means zero', () {
    for (final version in [null, 0, 1, 2]) {
      final bindings = _Bindings(3, imageVersion: version);
      final context = FfiMeasurementTransport(
        bindings: bindings,
      ).queryButtonContext();
      expect(context.nativeImageVersion, version ?? 0);
      expect(context.mappingVersion, 1);
      expect(bindings.observedVersions, [3]);
    }
  });

  test('menu capability is independent of unchanged measurement records', () {
    for (final version in [null, 0, 1, 2, 3, 4, 5, 6]) {
      final bindings = _Bindings(3, menuVersion: version);
      final context = FfiMeasurementTransport(
        bindings: bindings,
      ).queryButtonContext();
      expect(context.appBarMenuVersion, version ?? 0);
      expect(context.mappingVersion, 1);
      expect(bindings.observedVersions, [3]);
    }
  });

  test(
    'subtree capability is independent, missing and unknown stay explicit',
    () {
      for (final version in [null, 0, 1, 2]) {
        final bindings = _Bindings(3, subtreeVersion: version);
        final context = FfiMeasurementTransport(
          bindings: bindings,
        ).queryButtonContext();
        expect(context.appBarSubtreeVersion, version ?? 0);
        expect(context.mappingVersion, 1);
        expect(context.appBarButtonHostingVersion, 0);
        expect(context.staticAppBarMeasurementVersion, 0);
        expect(bindings.observedVersions, [3]);
      }
    },
  );

  test(
    'scroll dismissal capability does not upgrade measurement or button mapping',
    () {
      for (final version in [null, 0, 1, 2]) {
        final bindings = _Bindings(3, scrollDismissalVersion: version);
        final context = FfiMeasurementTransport(
          bindings: bindings,
        ).queryButtonContext();
        expect(context.scrollKeyboardDismissalVersion, version ?? 0);
        expect(context.mappingVersion, 1);
        expect(context.appBarSearchVersion, 0);
        expect(bindings.observedVersions, [3]);
      }
    },
  );

  test('hidden release capability is independent and missing means zero', () {
    for (final version in [null, 0, 1, 2]) {
      final bindings = _Bindings(3, releaseVersion: version);
      final context = FfiMeasurementTransport(
        bindings: bindings,
      ).queryButtonContext();
      expect(context.searchResultsReleasePublication, version ?? 0);
      expect(context.appBarSearchVersion, 0);
      expect(context.appBarSearchResultsLifecycleVersion, 0);
      expect(context.mappingVersion, 1);
      expect(bindings.observedVersions, [3]);
    }
  });

  test(
    'results lifetime capability is independent of measurement and button mapping',
    () {
      for (final version in [null, 0, 1, 2]) {
        final bindings = _Bindings(3, resultsLifecycleVersion: version);
        final transport = FfiMeasurementTransport(bindings: bindings);
        final context = transport.queryButtonContext();
        expect(context.appBarSearchResultsLifecycleVersion, version ?? 0);
        expect(context.appBarSearchVersion, 0);
        expect(context.mappingVersion, 1);
        expect(bindings.observedVersions, [3]);
      }
    },
  );

  test(
    'v10 numeric version is separate and mandatory; legacy context omits it',
    () {
      const decoder = NativelyMeasurementDecoder();
      final bytes = _hex(
        '4e4154520a0000000100000037000000'
        '3700000000000000000000000100000008000000'
        '070000000000000000000000000000400200656e010072'
        '1a0000000000000001000000',
      );
      final context = decoder.decodeButtonContext(bytes, version: 10);
      expect(context.resourceIdentity, 'r');
      expect(context.osMajorVersion, 26);
      expect(context.osMinorVersion, 0);
      expect(context.osPatchVersion, 1);
      expect(
        decoder.decodeButtonContext(_hex(_contextResponse)).osMajorVersion,
        isNull,
      );
      for (final length in [bytes.length - 1, bytes.length - 12]) {
        final truncated = Uint8List.fromList(bytes.take(length).toList());
        final data = ByteData.sublistView(truncated);
        data.setUint32(12, length - 16, Endian.little);
        data.setUint32(16, length - 16, Endian.little);
        expect(
          () => decoder.decodeButtonContext(truncated, version: 10),
          throwsA(isA<NativelyWireFormatException>()),
        );
      }
    },
  );

  test(
    'typography capability selects v13 independently of content mapping',
    () {
      for (final capability in [null, 0, 1, 2]) {
        final bindings = _Bindings(
          3,
          contentVersion: 5,
          typographyVersion: capability,
          platform: 2,
        );
        final transport = FfiMeasurementTransport(bindings: bindings);
        final context = transport.queryButtonContext();
        expect(context.mappingVersion, 3);
        expect(context.nativeButtonTypographyVersion, capability ?? 0);
        final request = NativeConfiguredButtonRequest(
          context: context,
          typographyVersion: 1,
          title: 'Save',
          fontSize: 0,
          fontWeight: 0,
          fontStyle: 255,
        );
        if (capability == 1) {
          expect(transport.measureButtonBatch([request]).single.width, 82.5);
          expect(bindings.observedVersions, [5, 13]);
        } else {
          expect(
            () => transport.measureButtonBatch([request]),
            throwsUnsupportedError,
          );
          expect(bindings.observedVersions, [5]);
        }
      }
    },
  );

  test('body extent negotiates v23 and mixed batches retain request order', () {
    for (final (platform, capability) in [(1, 2), (1, 3), (2, 2), (2, 3)]) {
      final bindings = _Bindings(
        3,
        contentVersion: platform == 1 ? 11 : 5,
        subtreeVersion: capability,
        platform: platform,
      );
      final transport = FfiMeasurementTransport(bindings: bindings);
      final context = transport.queryButtonContext();
      final ordinary = NativeConfiguredButtonRequest(
        context: context,
        title: 'Save',
      );
      final composed = NativeConfiguredButtonRequest(
        context: context,
        title: '',
        family: 2,
        preferredContentWidth: 32,
        preferredContentHeight: 24,
      );
      final results = transport.measureButtonBatch([
        ordinary,
        composed,
        ordinary,
      ]);
      expect(results.map((r) => r.width), [82.5, 82.5, 82.5]);
      expect(
        bindings.observedVersions,
        platform == 1 ? [11, 11, 23, 11] : [5, 5, 23, 5],
      );
      expect(transport.measuredLeafCount, 3);
    }
  });

  test(
    'body fitting fails before exchange without exact subtree capability',
    () {
      for (final capability in [null, 0, 1, 4]) {
        final bindings = _Bindings(
          3,
          contentVersion: 11,
          subtreeVersion: capability,
        );
        final transport = FfiMeasurementTransport(bindings: bindings);
        final context = transport.queryButtonContext();
        expect(
          () => transport.measureButtonBatch([
            NativeConfiguredButtonRequest(
              context: context,
              title: '',
              family: 2,
              preferredContentWidth: 32,
              preferredContentHeight: 24,
            ),
          ]),
          throwsUnsupportedError,
        );
        expect(bindings.observedVersions, [11]);
      }
    },
  );

  test('composed symbol fitting uses v26 only on capability 3', () {
    for (final capability in [null, 1, 2, 3, 4]) {
      final bindings = _Bindings(
        3,
        contentVersion: 11,
        subtreeVersion: capability,
      );
      final transport = FfiMeasurementTransport(bindings: bindings);
      final context = transport.queryButtonContext();
      final glyph = NativeConfiguredButtonRequest(
        context: context,
        title: '',
        family: 2,
        iconTag: 4,
        iconSymbol: 'phone',
        iconFontWeight: 400,
        iconSize: 0,
        glyphFit: (owner: 37, appearanceFlags: 5),
      );
      if (capability == 3) {
        final body = NativeConfiguredButtonRequest(
          context: context,
          title: '',
          family: 2,
          preferredContentWidth: 32,
          preferredContentHeight: 24,
        );
        final results = transport.measureButtonBatch([glyph, body, glyph]);
        expect(results.map((result) => result.width), [82.5, 82.5, 82.5]);
        expect(bindings.observedVersions, [11, 26, 23, 26]);
        expect(transport.measuredLeafCount, 3);
        final bytes = bindings.observedRequests[1];
        final data = ByteData.sublistView(bytes);
        expect(data.getUint32(12, Endian.little), bytes.length - 16);
        expect(data.getUint16(20, Endian.little), 1);
        expect(data.getUint64(bytes.length - 12, Endian.little), 37);
        expect(data.getUint32(bytes.length - 4, Endian.little), 5);
      } else {
        expect(
          () => transport.measureButtonBatch([glyph]),
          throwsUnsupportedError,
        );
        expect(bindings.observedVersions, [11]);
      }
    }
  });

  const encoder = NativelyMeasurementEncoder();
  const decoder = NativelyMeasurementDecoder();

  test('v4 exact asymmetric padding golden and versioned context/results', () {
    const context = NativeConfiguredButtonContext(
      platform: 1,
      mappingVersion: 2,
      metricContextSerial: 7,
      density: 2,
      locale: 'en',
      resourceIdentity: 'r',
    );
    const request = NativeConfiguredButtonRequest(
      context: context,
      title: '',
      minWidth: 2,
      maxWidth: 80,
      minHeight: 3,
      maxHeight: 90,
      paddingMode: 1,
      paddingLeft: 7,
      paddingTop: 3,
      paddingRight: 13,
      paddingBottom: 5,
    );
    // 136 fixed bytes plus three resource/locale bytes; mapping 2 at offset 12.
    const record =
        '8b0000000100000001000100020000000700000000000000'
        '0100720200656e0000000000000040000000000000000000002c40'
        '9001000100000000000000000000f03f0000000000000040'
        '00000000000054400000000000000840000000000080564001000000'
        '010000000000000000001c4000000000000008400000000000002a400000000000001440';
    expect(
      encoder.encodeButtons([request]),
      _hex('4e41544d04000000010000008b000000$record'),
    );
    expect(
      encoder.encodeButtonContext(version: 4),
      _hex('4e41544d04000000010000000c0000000c0000000000000001000100'),
    );
    final response = _hex(_contextResponse)
      ..[4] = 4
      ..[32] = 2;
    expect(decoder.decodeButtonContext(response, version: 4).mappingVersion, 2);
    final fit = _hex(_fitResponse)..[4] = 4;
    expect(decoder.decodeButtons(fit, [7], version: 4).single.width, 82.5);
    expect(
      () => decoder.decodeButtons(fit, [7]),
      throwsA(isA<NativelyWireFormatException>()),
    );
    expect(
      encoder.encodeButtons([], version: 4),
      _hex('4e41544d040000000000000000000000'),
    );
  });

  test(
    'v4 padding validation and legacy profile cannot carry styled padding',
    () {
      const context = NativeConfiguredButtonContext(
        platform: 1,
        mappingVersion: 2,
        metricContextSerial: 7,
        density: 2,
        locale: 'en',
        resourceIdentity: 'r',
      );
      for (final mode in [-1, 0, 2]) {
        expect(
          () => encoder.encodeButtons([
            NativeConfiguredButtonRequest(
              context: context,
              title: '',
              paddingMode: mode,
              paddingLeft: 7,
            ),
          ]),
          throwsArgumentError,
        );
      }
      for (final value in [-1.0, double.nan, double.infinity]) {
        expect(
          () => encoder.encodeButtons([
            NativeConfiguredButtonRequest(
              context: context,
              title: '',
              paddingMode: 1,
              paddingBottom: value,
            ),
          ]),
          throwsArgumentError,
        );
      }
      expect(
        () => encoder.encodeButtons([
          const NativeConfiguredButtonRequest(
            context: _context,
            title: '',
            paddingMode: 1,
          ),
        ]),
        throwsArgumentError,
      );
      final native = encoder.encodeButtons([
        const NativeConfiguredButtonRequest(context: context, title: ''),
      ]);
      expect(native.sublist(native.length - 36), List<int>.filled(36, 0));
      expect(
        () => encoder.encodeButtons([
          const NativeConfiguredButtonRequest(context: context, title: ''),
          _request(''),
        ]),
        throwsArgumentError,
      );
    },
  );

  test(
    'context, empty title, Unicode and two-fit independent golden bytes',
    () {
      expect(encoder.encodeButtonContext(), _hex(_contextRequest));
      expect(
        encoder.encodeButtons([_request('')]),
        _hex('4e41544d030000000100000067000000$_emptyRecord'),
      );
      expect(
        encoder.encodeButtons([_request('Go 🐦')]),
        _hex('4e41544d03000000010000006e000000$_unicodeRecord'),
      );
      expect(
        encoder.encodeButtons([_request(''), _request('Go 🐦')]),
        _hex('4e41544d0300000002000000d5000000$_emptyRecord$_unicodeRecord'),
      );
      expect(
        encoder.encodeButtons([]),
        _hex('4e41544d030000000000000000000000'),
      );
    },
  );

  test('independently recorded context and fit responses', () {
    final context = decoder.decodeButtonContext(_hex(_contextResponse));
    expect(
      [
        context.platform,
        context.mappingVersion,
        context.metricContextSerial,
        context.density,
        context.locale,
        context.resourceIdentity,
      ],
      [1, 1, 7, 2, 'en', 'r'],
    );
    final result = decoder.decodeButtons(_hex(_fitResponse), [7]).single;
    expect(
      [result.width, result.height, result.baseline, result.status],
      [82.5, 31, null, 0],
    );
    expect(
      decoder.decodeButtons(_hex('4e415452030000000000000000000000'), []),
      isEmpty,
    );
  });

  test(
    'framing, reserved fields, stale context, UTF-8 and finite result failures',
    () {
      for (final offset in [0, 4, 8, 12, 16, 20, 22, 44, 45, 52, 60]) {
        final bytes = _hex(_fitResponse);
        bytes[offset] ^= 1;
        expect(
          () => decoder.decodeButtons(bytes, [7]),
          throwsA(isA<NativelyWireFormatException>()),
          reason: 'offset $offset',
        );
      }
      for (var length = 0; length < 68; length++) {
        expect(
          () => decoder.decodeButtons(
            Uint8List.fromList(_hex(_fitResponse).take(length).toList()),
            [7],
          ),
          throwsA(isA<NativelyWireFormatException>()),
        );
      }
      final badSize = _hex(_fitResponse);
      ByteData.sublistView(badSize).setFloat64(28, double.nan, Endian.little);
      expect(
        () => decoder.decodeButtons(badSize, [7]),
        throwsA(isA<NativelyWireFormatException>()),
      );
      final invalidUtf8 = _hex(_contextResponse)..[54] = 0xff;
      expect(
        () => decoder.decodeButtonContext(invalidUtf8),
        throwsA(isA<NativelyWireFormatException>()),
      );
      expect(
        () => decoder.decodeButtons(
          _hex('4e41545203000000010000000c0000000c0000000100000098ffffff'),
          [7],
        ),
        throwsA(
          isA<NativelyHostException>().having(
            (error) => error.errorCode,
            'code',
            -104,
          ),
        ),
      );
    },
  );

  test(
    'unbounded encoding, invalid numeric input and oversized strings fail',
    () {
      final bytes = encoder.encodeButtons([
        const NativeConfiguredButtonRequest(context: _context, title: ''),
      ]);
      final data = ByteData.sublistView(bytes);
      expect(data.getFloat64(16 + 72 + 3, Endian.little), -1);
      expect(data.getFloat64(16 + 88 + 3, Endian.little), -1);
      for (final bound in [double.nan, double.infinity, -2.0]) {
        expect(
          () => encoder.encodeButtons([
            NativeConfiguredButtonRequest(
              context: _context,
              title: '',
              maxHeight: bound,
            ),
          ]),
          throwsArgumentError,
        );
      }
      expect(
        () => encoder.encodeButtons([
          NativeConfiguredButtonRequest(context: _context, title: 'a' * 65536),
        ]),
        throwsArgumentError,
      );
    },
  );

  test(
    'AppBar hosting is independently negotiated without changing wire records',
    () {
      for (final version in [null, 0, 1, 2]) {
        final bindings = _Bindings(3, hostingVersion: version);
        final context = FfiMeasurementTransport(
          bindings: bindings,
        ).queryButtonContext();
        expect(context.appBarButtonHostingVersion, version ?? 0);
        expect(context.mappingVersion, 1);
        expect(bindings.observedVersions, [3]);
      }
    },
  );

  test('missing/wrong capability and empty batches never invoke fitting', () {
    for (final version in [null, 2, 4]) {
      final bindings = _Bindings(version);
      final transport = FfiMeasurementTransport(bindings: bindings);
      expect(transport.measureButtonBatch([]), isEmpty);
      expect(() => transport.queryButtonContext(), throwsUnsupportedError);
      expect(
        () => transport.measureButtonBatch([_request('')]),
        throwsUnsupportedError,
      );
      expect(bindings.calls, 0);
    }
  });

  test(
    'styled capability negotiates v4 while v3 clients keep their profile',
    () {
      for (final styled in [null, 3, 4, 5]) {
        final bindings = _Bindings(3, styledVersion: styled);
        final transport = FfiMeasurementTransport(bindings: bindings);
        final context = transport.queryButtonContext();
        expect(context.mappingVersion, styled == 4 ? 2 : 1);
        final result = transport.measureButtonBatch([
          NativeConfiguredButtonRequest(context: context, title: ''),
        ]);
        expect(result.single.width, 82.5);
        expect(bindings.observedVersions, styled == 4 ? [4, 4] : [3, 3]);
        transport.measureButtonBatch([_request('')]);
        expect(bindings.observedVersions.last, 3);
      }
      const styledContext = NativeConfiguredButtonContext(
        platform: 1,
        mappingVersion: 2,
        metricContextSerial: 7,
        density: 2,
        locale: 'en',
        resourceIdentity: 'r',
      );
      for (final cap in [null, 3, 5]) {
        final bindings = _Bindings(3, styledVersion: cap);
        expect(
          () => FfiMeasurementTransport(bindings: bindings).measureButtonBatch([
            const NativeConfiguredButtonRequest(
              context: styledContext,
              title: '',
            ),
          ]),
          throwsUnsupportedError,
        );
        expect(bindings.calls, 0);
      }
    },
  );

  test(
    'optional native-title capability uses v5 without changing legacy clients',
    () {
      final bindings = _Bindings(3, styledVersion: 4, contentVersion: 5);
      final transport = FfiMeasurementTransport(bindings: bindings);
      final context = transport.queryButtonContext();
      expect(context.mappingVersion, 3);
      expect(
        transport
            .measureButtonBatch([
              NativeConfiguredButtonRequest(context: context, title: 'Save'),
            ])
            .single
            .width,
        82.5,
      );
      expect(bindings.observedVersions, [5, 5]);
      transport.measureButtonBatch([_request('')]);
      expect(bindings.observedVersions.last, 3);

      for (final unsupported in [null, 4]) {
        final legacy = _Bindings(
          3,
          styledVersion: 4,
          contentVersion: unsupported,
        );
        final fallback = FfiMeasurementTransport(bindings: legacy);
        expect(fallback.queryButtonContext().mappingVersion, 2);
        expect(
          () => fallback.measureButtonBatch([
            NativeConfiguredButtonRequest(context: context, title: 'Save'),
          ]),
          throwsUnsupportedError,
        );
        expect(legacy.observedVersions, [4]);
      }
    },
  );

  test('newer content host negotiates v11 without downgrading resources', () {
    final bindings = _Bindings(3, styledVersion: 4, contentVersion: 12);
    final transport = FfiMeasurementTransport(bindings: bindings);
    final context = transport.queryButtonContext();
    expect(context.mappingVersion, 9);
    expect(context.osMajorVersion, 27);
    expect(context.osMinorVersion, 0);
    expect(context.osPatchVersion, 1);
    expect(
      transport
          .measureButtonBatch([
            NativeConfiguredButtonRequest(context: context, title: 'Save'),
          ])
          .single
          .width,
      82.5,
    );
    expect(bindings.observedVersions, [11, 11]);
  });

  test('v7 native size is distinct from an empty icon and gates old hosts', () {
    final bindings = _Bindings(3, styledVersion: 4, contentVersion: 7);
    final transport = FfiMeasurementTransport(bindings: bindings);
    final context = transport.queryButtonContext();
    expect(context.mappingVersion, 5);
    final request = NativeConfiguredButtonRequest(
      context: context,
      title: '',
      family: 2,
      style: 1,
      iconTag: 4,
      iconSymbol: 'checkmark',
      iconFontWeight: 400,
    );
    final bytes = const NativelyMeasurementEncoder().encodeButtons([request]);
    expect(ByteData.sublistView(bytes).getUint32(4, Endian.little), 7);
    expect(transport.measureButtonBatch([request]).single.width, 82.5);
    expect(bindings.observedVersions, [7, 7]);
    for (final cap in [5, 6]) {
      final old = _Bindings(3, styledVersion: 4, contentVersion: cap);
      expect(
        () => FfiMeasurementTransport(
          bindings: old,
        ).measureButtonBatch([request]),
        throwsUnsupportedError,
      );
      expect(old.calls, 0);
    }
  });

  test('ADR-0038 v6 capability carries a system symbol as its own kind', () {
    final bindings = _Bindings(3, styledVersion: 4, contentVersion: 6);
    final transport = FfiMeasurementTransport(bindings: bindings);
    final context = transport.queryButtonContext();
    expect(context.mappingVersion, 4);

    NativeConfiguredButtonRequest symbol({
      String name = 'arrow.right',
      int weight = 700,
      int tag = 3,
      NativeConfiguredButtonContext? on,
    }) => NativeConfiguredButtonRequest(
      context: on ?? context,
      title: '',
      family: 2,
      style: 1,
      iconTag: tag,
      iconSymbol: name,
      iconFontWeight: weight,
      iconSize: 24,
    );

    // Expected bytes are derived from the v5 table, not from the encoder:
    // the record prefix is 136 bytes plus its four strings, then the content.
    final request = symbol();
    final bytes = const NativelyMeasurementEncoder().encodeButtons([request]);
    final data = ByteData.sublistView(bytes);
    expect(data.getUint32(4, Endian.little), 6);
    final strings = [
      context.resourceIdentity,
      context.locale,
      '',
      '',
    ].fold<int>(0, (sum, value) => sum + utf8.encode(value).length);
    final content = 16 + 136 + strings;
    expect(bytes[content + 1], 3, reason: 'icon tag');
    expect(bytes[content + 3], 0, reason: 'mirror');
    expect(data.getUint32(content + 8, Endian.little), 0, reason: 'scalar');
    expect(data.getFloat64(content + 12, Endian.little), 24);
    expect(data.getUint32(content + 28, Endian.little), 11);
    expect(data.getUint16(content + 32, Endian.little), 700);
    expect(
      utf8.decode(bytes.sublist(content + 40, content + 51)),
      'arrow.right',
    );

    transport.measureButtonBatch([request]);
    expect(bindings.observedVersions.last, 6);

    // A symbol is never a font glyph, and needs v6.
    for (final invalid in [
      symbol(name: ''),
      symbol(weight: 0),
      symbol(weight: 450),
    ]) {
      expect(
        () => const NativelyMeasurementEncoder().encodeButtons([invalid]),
        throwsArgumentError,
      );
    }
    const v5 = NativeConfiguredButtonContext(
      platform: 1,
      mappingVersion: 3,
      metricContextSerial: 7,
      density: 3,
      locale: 'en_US',
      resourceIdentity: 'UIKit/test',
    );
    expect(
      () => const NativelyMeasurementEncoder().encodeButtons([symbol(on: v5)]),
      throwsArgumentError,
    );
  });

  test(
    'navigation artwork is negotiated independently of tab option tiers',
    () {
      for (final version in [null, 1, 2]) {
        final bindings = _Bindings(
          3,
          navigationTier: 5,
          artworkVersion: version,
        );
        final transport = FfiMeasurementTransport(bindings: bindings);

        final context = transport.queryButtonContext();
        expect(bindings.observedRequests.single, _hex(_contextRequest));

        expect(context.navigationBarOptionsVersion, 5);
        expect(context.navigationArtworkVersion, version ?? 0);
      }
    },
  );

  test('capacity is validated before reading native response memory', () {
    final bindings = _Bindings(3)..invalidLength = true;
    final transport = FfiMeasurementTransport(bindings: bindings);
    expect(
      () => transport.measureButtonBatch([_request('')]),
      throwsA(isA<NativelyWireFormatException>()),
    );
    expect(bindings.calls, 1);
    expect(transport.contextQueryCount, 0);
  });

  test(
    'platform sheet option capability leaves the measurement packet intact',
    () {
      for (final version in [null, 1, 2]) {
        final bindings = _Bindings(3, stopsVersion: version);
        final transport = FfiMeasurementTransport(bindings: bindings);

        expect(
          transport.queryButtonContext().platformSheetOptionsVersion,
          version ?? 0,
        );
        expect(bindings.observedRequests.single, _hex(_contextRequest));
      }
    },
  );
}

class _Bindings implements NativelyFfiBindings {
  @override
  int Function()? get iosGlassMorphVersion => null;

  @override
  int Function()? get paragraphMetricsVersion => null;

  @override
  int Function()? get decorationImageStretchVersion => null;

  @override
  int Function()? get iosGlassVersion =>
      glassVersion == null ? null : () => glassVersion!;

  @override
  int Function()? get glassFallbackVersion =>
      glassFallback == null ? null : () => glassFallback!;

  @override
  int Function()? get nativeImageAbiVersion =>
      imageVersion == null ? null : () => imageVersion!;

  @override
  int Function()? get circularProgressAbiVersion => null;

  @override
  int Function()? get passiveAppBarActionsAbiVersion => null;

  @override
  int Function()? get appBarSubtreeAbiVersion =>
      subtreeVersion == null ? null : () => subtreeVersion!;

  @override
  int Function()? get appBarSearchPlacementVersion => null;

  @override
  int Function()? get appBarSearchEntryVersion => null;

  @override
  int Function()? get nativeThemeAbiVersion => null;

  @override
  int Function()? get navigationArtworkVersion =>
      artworkVersion == null ? null : () => artworkVersion!;

  @override
  int Function()? get navigationBarOptionsVersion =>
      navigationTier == null ? null : () => navigationTier!;

  @override
  int Function()? get platformSheetOptionsVersion =>
      stopsVersion == null ? null : () => stopsVersion!;

  @override
  int Function()? get iosNavigationBarAppearanceVersion =>
      barAppearanceVersion == null ? null : () => barAppearanceVersion!;

  @override
  int Function()? get iosNavigationBarBadgeAppearanceVersion =>
      badgeVersion == null ? null : () => badgeVersion!;

  @override
  int Function()? get iosStandalonePersistentSearchVersion =>
      persistentSearchVersion == null ? null : () => persistentSearchVersion!;

  @override
  int Function()? get detachedSearchVersion => null;

  @override
  int Function()? get scrollKeyboardDismissalVersion =>
      scrollDismissalVersion == null ? null : () => scrollDismissalVersion!;

  @override
  int Function()? get scrollPagingVersion => null;

  @override
  int Function()? get listSectionHeadingVersion => null;

  @override
  int Function()? get listTileVersion => null;

  @override
  int Function()? get searchResultsReleasePublication =>
      releaseVersion == null ? null : () => releaseVersion!;

  @override
  int Function()? get appBarSearchResultsLifecycleVersion =>
      resultsLifecycleVersion == null ? null : () => resultsLifecycleVersion!;

  @override
  int Function()? get appBarSearchAbiVersion => null;

  @override
  int Function()? get appBarContentAbiVersion => null;

  @override
  int Function()? get appBarPaintVersion =>
      paintVersion == null ? null : () => paintVersion!;

  @override
  int Function()? get appBarEdgeSurfaceVersion =>
      edgeSurfaceVersion == null ? null : () => edgeSurfaceVersion!;

  @override
  int Function()? get appBarStatusIconVersion =>
      statusIconVersion == null ? null : () => statusIconVersion!;

  @override
  int Function()? get nativeButtonIconMetricsAbiVersion => null;

  @override
  int Function()? get labelButtonVariantsAbiVersion =>
      labelVariantsVersion == null ? null : () => labelVariantsVersion!;

  _Bindings(
    this.version, {
    this.styledVersion,
    this.paintVersion,
    this.edgeSurfaceVersion,
    this.statusIconVersion,
    this.glassVersion,
    this.glassFallback,
    this.contentVersion,
    this.hostingVersion,
    this.menuVersion,
    this.subtreeVersion,
    this.typographyVersion,
    this.labelVariantsVersion,
    this.resultsLifecycleVersion,
    this.releaseVersion,
    this.scrollDismissalVersion,
    this.imageVersion,
    this.navigationTier,
    this.artworkVersion,
    this.stopsVersion,
    this.badgeVersion,
    this.barAppearanceVersion,
    this.persistentSearchVersion,
    this.platform = 1,
  });

  @override
  int Function()? get staticAppBarMeasurementAbiVersion => null;

  @override
  int Function()? get nativeButtonTypographyAbiVersion =>
      typographyVersion == null ? null : () => typographyVersion!;

  final int? version;
  final int? styledVersion;
  final int? paintVersion;
  final int? edgeSurfaceVersion;
  final int? statusIconVersion;
  final int? glassVersion;
  final int? glassFallback;
  final int? contentVersion;
  final int? hostingVersion;
  final int? menuVersion;
  final int? subtreeVersion;
  final int? typographyVersion;
  final int? labelVariantsVersion;
  final int? resultsLifecycleVersion;
  final int? releaseVersion;
  final int? scrollDismissalVersion;
  final int? imageVersion;
  final int? navigationTier;
  final int? artworkVersion;
  final int? stopsVersion;
  final int? badgeVersion;
  final int? barAppearanceVersion;
  final int? persistentSearchVersion;
  final int platform;
  final observedVersions = <int>[];
  final observedRequests = <Uint8List>[];
  bool invalidLength = false;
  int calls = 0;

  @override
  int Function()? get appBarMenuAbiVersion =>
      menuVersion == null ? null : () => menuVersion!;

  @override
  int Function()? get appBarButtonHostingAbiVersion =>
      hostingVersion == null ? null : () => hostingVersion!;

  @override
  int Function()? get contentButtonMeasurementAbiVersion =>
      contentVersion == null ? null : () => contentVersion!;

  @override
  int Function()? get styledButtonMeasurementAbiVersion =>
      styledVersion == null ? null : () => styledVersion!;

  @override
  int Function()? get measurementAbiVersion =>
      version == null ? null : () => version!;

  @override
  NativeMeasureTextWithDiagnosticsFn? get measureTextWithDiagnostics => null;

  @override
  NativeMeasureTextFn get measureText =>
      (request, length, response, capacity, outLength) {
        calls++;
        expect(outLength.value, 0);
        if (invalidLength) {
          outLength.value = capacity + 1;
          return 0;
        }
        final input = request.asTypedList(length);
        observedRequests.add(Uint8List.fromList(input));
        final protocolVersion = ByteData.sublistView(
          input,
        ).getUint32(4, Endian.little);
        observedVersions.add(protocolVersion);
        final contextQuery =
            ByteData.sublistView(input).getUint16(20, Endian.little) == 0;
        var bytes = _hex(contextQuery ? _contextResponse : _fitResponse)
          ..[4] = protocolVersion;
        if (contextQuery) bytes[28] = platform;
        if (contextQuery && protocolVersion == 4) bytes[32] = 2;
        if (contextQuery && protocolVersion == 5) bytes[32] = 3;
        if (contextQuery && protocolVersion == 6) bytes[32] = 4;
        if (contextQuery && protocolVersion >= 7) {
          bytes[32] = protocolVersion - 2;
        }
        if (contextQuery && protocolVersion >= 10) {
          bytes = Uint8List.fromList([
            ...bytes,
            27,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            1,
            0,
            0,
            0,
          ]);
          final data = ByteData.sublistView(bytes);
          data.setUint32(12, bytes.length - 16, Endian.little);
          data.setUint32(16, bytes.length - 16, Endian.little);
        }
        response.asTypedList(bytes.length).setAll(0, bytes);
        outLength.value = bytes.length;
        return 0;
      };

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
