// Canonical binary wire encoder for Natively MutationBatch.
//
// Conforms to docs/FFI_ABI.md, docs/MUTATION_ORDERING.md, and ARCHITECTURE.md.

import 'dart:convert';
import 'dart:typed_data';

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'navigation_wire.dart';
import 'protocol.dart';

/// Encodes canonical platform-neutral [MutationBatch]es into the contiguous,
/// deterministic Little-Endian binary wire format defined in docs/FFI_ABI.md.
class BinaryMutationBatchEncoder {
  const BinaryMutationBatchEncoder();

  /// Encodes [batch] into a self-contained [Uint8List] wire buffer.
  Uint8List encode(MutationBatch batch) {
    final payloadBuilder = BytesBuilder(copy: false);

    for (final mutation in batch.mutations) {
      _encodeMutation(payloadBuilder, mutation);
    }

    final payloadBytes = payloadBuilder.takeBytes();
    final totalLength = nativelyWireHeaderLength + payloadBytes.length;

    final headerData = ByteData(nativelyWireHeaderLength);
    headerData.setUint32(0, nativelyWireMagic, Endian.little);
    headerData.setUint32(4, nativelyWireAbiVersion, Endian.little);
    headerData.setUint32(8, batch.length, Endian.little);
    headerData.setUint32(12, payloadBytes.length, Endian.little);

    final completeBuffer = Uint8List(totalLength);
    completeBuffer.setRange(
      0,
      nativelyWireHeaderLength,
      headerData.buffer.asUint8List(),
    );
    completeBuffer.setRange(
      nativelyWireHeaderLength,
      totalLength,
      payloadBytes,
    );

    return completeBuffer;
  }

  void _encodeMutation(BytesBuilder builder, NativeMutation mutation) {
    switch (mutation) {
      case PublicationOpenMutation(
        :final identity,
        :final oldRootId,
        :final scopeKind,
        :final additionalExitRootIds,
      ):
        const maxId = 0x7FFFFFFFFFFFFFFF;
        final ids = [
          identity.sessionEpoch,
          identity.boundaryNodeId.value,
          identity.publicationId,
          identity.expectedPublishedGeneration,
          identity.candidateRootId.value,
          oldRootId.value,
        ];
        if (ids.any((id) => id < 0 || id > maxId) ||
            identity.sessionEpoch == 0 ||
            identity.publicationId == 0 ||
            (scopeKind != 0 && scopeKind != 1) ||
            (scopeKind == 0 && identity.boundaryNodeId.value == 0) ||
            (scopeKind == 1 && identity.boundaryNodeId.value != 0) ||
            identity.candidateRootId == oldRootId) {
          throw ArgumentError('Invalid PUBLICATION OPEN identity or scope.');
        }
        var priorExit = 0;
        for (final root in additionalExitRootIds) {
          if (root.value <= priorExit ||
              root.value > maxId ||
              root == oldRootId ||
              identity.candidateRootId.value != 0 ||
              scopeKind != 0) {
            throw ArgumentError('Invalid PUBLICATION OPEN exit manifest.');
          }
          priorExit = root.value;
        }
        if (additionalExitRootIds.length > 0xFFFF) {
          throw ArgumentError('Too many PUBLICATION OPEN exit roots.');
        }
        final bodyLength = 51 + additionalExitRootIds.length * 8;
        final data = ByteData(1 + 1 + 4 + bodyLength);
        data.setUint8(0, NativeOpcode.publication.code);
        data.setUint8(1, 1);
        data.setUint32(2, bodyLength, Endian.little);
        for (var index = 0; index < 6; index++) {
          data.setUint64(6 + index * 8, ids[index], Endian.little);
        }
        data.setUint8(54, scopeKind);
        data.setUint16(55, additionalExitRootIds.length, Endian.little);
        for (var index = 0; index < additionalExitRootIds.length; index++) {
          data.setUint64(
            57 + index * 8,
            additionalExitRootIds[index].value,
            Endian.little,
          );
        }
        builder.add(data.buffer.asUint8List());
      case PublicationStageMutation(
        :final identity,
        :final stageRevision,
        :final requiredPresentations,
        :final mutations,
      ):
        const maxId = 0x7FFFFFFFFFFFFFFF;
        final ids = [
          identity.sessionEpoch,
          identity.boundaryNodeId.value,
          identity.publicationId,
          identity.expectedPublishedGeneration,
          identity.candidateRootId.value,
          stageRevision,
        ];
        if (ids.any((id) => id < 0 || id > maxId) ||
            identity.sessionEpoch == 0 ||
            identity.boundaryNodeId.value == 0 ||
            identity.publicationId == 0 ||
            stageRevision == 0 ||
            requiredPresentations.length > 0xFFFF ||
            mutations.any(
              (mutation) =>
                  mutation is PublicationOpenMutation ||
                  mutation is PublicationStageMutation ||
                  mutation is PublicationPublishMutation ||
                  mutation is PublicationAbortMutation ||
                  mutation is PublicationQueryStatusMutation,
            )) {
          throw ArgumentError('Invalid PUBLICATION STAGE identity or records.');
        }

        var priorNavigator = 0;
        var priorPresentation = 0;
        for (final entry in requiredPresentations) {
          final navigator = entry.navigatorNodeId.value;
          final presentation = entry.presentationId;
          if (navigator <= 0 ||
              navigator > maxId ||
              presentation <= 0 ||
              presentation > maxId ||
              entry.contentRootId.value <= 0 ||
              entry.contentRootId.value > maxId ||
              entry.metricsGeneration <= 0 ||
              entry.metricsGeneration > maxId ||
              navigator < priorNavigator ||
              (navigator == priorNavigator &&
                  presentation <= priorPresentation)) {
            throw ArgumentError('Invalid PUBLICATION STAGE required manifest.');
          }
          priorNavigator = navigator;
          priorPresentation = presentation;
        }

        final nested = BytesBuilder(copy: false);
        for (final mutation in mutations) {
          _encodeMutation(nested, mutation);
        }
        final nestedBytes = nested.takeBytes();
        final bodyLength =
            58 + 32 * requiredPresentations.length + nestedBytes.length;
        if (mutations.length > 0xFFFFFFFF || bodyLength > 0xFFFFFFFF) {
          throw ArgumentError('PUBLICATION STAGE exceeds wire length.');
        }
        final data = ByteData(6 + 58 + 32 * requiredPresentations.length);
        data.setUint8(0, NativeOpcode.publication.code);
        data.setUint8(1, 2);
        data.setUint32(2, bodyLength, Endian.little);
        for (var index = 0; index < 6; index++) {
          data.setUint64(6 + index * 8, ids[index], Endian.little);
        }
        data.setUint16(54, requiredPresentations.length, Endian.little);
        var offset = 56;
        for (final entry in requiredPresentations) {
          for (final id in [
            entry.navigatorNodeId.value,
            entry.presentationId,
            entry.contentRootId.value,
            entry.metricsGeneration,
          ]) {
            data.setUint64(offset, id, Endian.little);
            offset += 8;
          }
        }
        data.setUint32(offset, mutations.length, Endian.little);
        data.setUint32(offset + 4, nestedBytes.length, Endian.little);
        builder.add(data.buffer.asUint8List());
        builder.add(nestedBytes);
      case PublicationPublishMutation(
        :final identity,
        :final stageRevision,
        :final mutations,
      ):
        const maxId = 0x7FFFFFFFFFFFFFFF;
        final ids = [
          identity.sessionEpoch,
          identity.boundaryNodeId.value,
          identity.publicationId,
          identity.expectedPublishedGeneration,
          identity.candidateRootId.value,
          stageRevision,
        ];
        if (ids.any((id) => id < 0 || id > maxId) ||
            identity.sessionEpoch == 0 ||
            identity.boundaryNodeId.value == 0 ||
            identity.publicationId == 0 ||
            stageRevision == 0 ||
            mutations.any(
              (mutation) =>
                  mutation is PublicationOpenMutation ||
                  mutation is PublicationStageMutation ||
                  mutation is PublicationPublishMutation ||
                  mutation is PublicationAbortMutation ||
                  mutation is PublicationQueryStatusMutation,
            )) {
          throw ArgumentError(
            'Invalid PUBLICATION PUBLISH identity or records.',
          );
        }
        final nested = BytesBuilder(copy: false);
        for (final mutation in mutations) {
          _encodeMutation(nested, mutation);
        }
        final nestedBytes = nested.takeBytes();
        final bodyLength = 56 + nestedBytes.length;
        if (mutations.length > 0xFFFFFFFF || bodyLength > 0xFFFFFFFF) {
          throw ArgumentError('PUBLICATION PUBLISH exceeds wire length.');
        }
        final data = ByteData(6 + 56);
        data.setUint8(0, NativeOpcode.publication.code);
        data.setUint8(1, 3);
        data.setUint32(2, bodyLength, Endian.little);
        for (var index = 0; index < 6; index++) {
          data.setUint64(6 + index * 8, ids[index], Endian.little);
        }
        data.setUint32(54, mutations.length, Endian.little);
        data.setUint32(58, nestedBytes.length, Endian.little);
        builder.add(data.buffer.asUint8List());
        builder.add(nestedBytes);
      case PublicationAbortMutation(:final identity, :final reason):
        if (reason < 0 || reason > 2) {
          throw ArgumentError.value(reason, 'reason', 'Invalid ABORT reason.');
        }
        _encodePublicationIdentity(
          builder,
          identity,
          action: 4,
          reason: reason,
        );
      case PublicationQueryStatusMutation(:final identity):
        _encodePublicationIdentity(builder, identity, action: 5);
      case NavigationMutation(:final command):
        builder.addByte(NativeOpcode.navigation.code);
        builder.add(NativeNavigationCodec.encodeCommand(command));
      case CreateNodeMutation(:final id, :final viewType):
        final typeBytes = utf8.encode(viewType.value);
        if (typeBytes.length > 0xFFFF) {
          throw ArgumentError(
            'viewType string exceeds max length 65535: ${viewType.value}',
          );
        }
        final data = ByteData(1 + 8 + 2);
        data.setUint8(0, NativeOpcode.createNode.code);
        data.setUint64(1, id.value, Endian.little);
        data.setUint16(9, typeBytes.length, Endian.little);
        builder.add(data.buffer.asUint8List());
        builder.add(typeBytes);

      case DeleteNodeMutation(:final id):
        final data = ByteData(1 + 8);
        data.setUint8(0, NativeOpcode.deleteNode.code);
        data.setUint64(1, id.value, Endian.little);
        builder.add(data.buffer.asUint8List());

      case InsertChildMutation(:final parentId, :final childId, :final index):
        final data = ByteData(1 + 8 + 8 + 4);
        data.setUint8(0, NativeOpcode.insertChild.code);
        data.setUint64(1, parentId.value, Endian.little);
        data.setUint64(9, childId.value, Endian.little);
        data.setUint32(17, index, Endian.little);
        builder.add(data.buffer.asUint8List());

      case MoveChildMutation(:final parentId, :final childId, :final newIndex):
        final data = ByteData(1 + 8 + 8 + 4);
        data.setUint8(0, NativeOpcode.moveChild.code);
        data.setUint64(1, parentId.value, Endian.little);
        data.setUint64(9, childId.value, Endian.little);
        data.setUint32(17, newIndex, Endian.little);
        builder.add(data.buffer.asUint8List());

      case RemoveChildMutation(:final parentId, :final childId):
        final data = ByteData(1 + 8 + 8);
        data.setUint8(0, NativeOpcode.removeChild.code);
        data.setUint64(1, parentId.value, Endian.little);
        data.setUint64(9, childId.value, Endian.little);
        builder.add(data.buffer.asUint8List());

      case SetFrameMutation(:final id, :final frame):
        final data = ByteData(1 + 8 + 32);
        data.setUint8(0, NativeOpcode.setFrame.code);
        data.setUint64(1, id.value, Endian.little);
        data.setFloat64(9, frame.left, Endian.little);
        data.setFloat64(17, frame.top, Endian.little);
        data.setFloat64(25, frame.width, Endian.little);
        data.setFloat64(33, frame.height, Endian.little);
        builder.add(data.buffer.asUint8List());

      case SetPropertyMutation(:final id, :final name, :final value):
        final nameBytes = utf8.encode(name);
        if (nameBytes.length > 0xFFFF) {
          throw ArgumentError('Property name exceeds max length 65535: $name');
        }
        final prefix = ByteData(1 + 8 + 2);
        prefix.setUint8(0, NativeOpcode.setProperty.code);
        prefix.setUint64(1, id.value, Endian.little);
        prefix.setUint16(9, nameBytes.length, Endian.little);
        builder.add(prefix.buffer.asUint8List());
        builder.add(nameBytes);
        _encodePropertyValue(builder, value);

      case RegisterEventMutation(:final id, :final eventType):
        final eventBytes = utf8.encode(eventType);
        if (eventBytes.length > 0xFFFF) {
          throw ArgumentError('eventType exceeds max length 65535: $eventType');
        }
        final data = ByteData(1 + 8 + 2);
        data.setUint8(0, NativeOpcode.registerEvent.code);
        data.setUint64(1, id.value, Endian.little);
        data.setUint16(9, eventBytes.length, Endian.little);
        builder.add(data.buffer.asUint8List());
        builder.add(eventBytes);

      case UnregisterEventMutation(:final id, :final eventType):
        final eventBytes = utf8.encode(eventType);
        if (eventBytes.length > 0xFFFF) {
          throw ArgumentError('eventType exceeds max length 65535: $eventType');
        }
        final data = ByteData(1 + 8 + 2);
        data.setUint8(0, NativeOpcode.unregisterEvent.code);
        data.setUint64(1, id.value, Endian.little);
        data.setUint16(9, eventBytes.length, Endian.little);
        builder.add(data.buffer.asUint8List());
        builder.add(eventBytes);

      case ScrollToMutation(
        :final id,
        :final offset,
        :final animated,
        :final duration,
        :final curveId,
      ):
        if (offset.isNaN || offset.isInfinite || offset < 0.0) {
          throw ArgumentError('Invalid scroll offset: $offset');
        }
        if (animated) {
          if (duration.isNegative) {
            throw ArgumentError('Invalid animation duration: $duration');
          }
          final micros = duration.inMicroseconds;
          if (micros > 0xFFFFFFFF) {
            throw ArgumentError(
              'Animation duration exceeds max uint32 microseconds: $duration',
            );
          }
          if (curveId < 0 || curveId > 4) {
            throw ArgumentError('Invalid curve identifier: $curveId');
          }
          final data = ByteData(1 + 8 + 8 + 1 + 4 + 1);
          data.setUint8(0, NativeOpcode.scrollTo.code);
          data.setUint64(1, id.value, Endian.little);
          data.setFloat64(9, offset, Endian.little);
          data.setUint8(17, 1);
          data.setUint32(18, micros, Endian.little);
          data.setUint8(22, curveId);
          builder.add(data.buffer.asUint8List());
        } else {
          final data = ByteData(1 + 8 + 8 + 1);
          data.setUint8(0, NativeOpcode.scrollTo.code);
          data.setUint64(1, id.value, Endian.little);
          data.setFloat64(9, offset, Endian.little);
          data.setUint8(17, 0);
          builder.add(data.buffer.asUint8List());
        }

      case MenuActiveMutation(:final id, :final owner, :final active):
        if (owner <= 0 || owner > 0x7fffffffffffffff) {
          throw ArgumentError('Invalid menu owner.');
        }
        final data = ByteData(18);
        data.setUint8(0, NativeOpcode.menuActive.code);
        data.setUint64(1, id.value, Endian.little);
        data.setUint64(9, owner, Endian.little);
        data.setUint8(17, active ? 1 : 0);
        builder.add(data.buffer.asUint8List());

      case SearchActiveMutation(:final id, :final active):
        final data = ByteData(10);
        data.setUint8(0, NativeOpcode.searchActive.code);
        data.setUint64(1, id.value, Endian.little);
        data.setUint8(9, active ? 1 : 0);
        builder.add(data.buffer.asUint8List());

      case CorrectScrollOffsetMutation(:final id, :final delta):
        if (!delta.isFinite) {
          throw ArgumentError('Invalid scroll correction: $delta');
        }
        final data = ByteData(1 + 8 + 8);
        data.setUint8(0, NativeOpcode.correctScrollOffset.code);
        data.setUint64(1, id.value, Endian.little);
        data.setFloat64(9, delta, Endian.little);
        builder.add(data.buffer.asUint8List());

      case EnsureVisibleMutation(
        :final id,
        :final descendantRect,
        :final scrollPadding,
        :final viewportInsets,
        :final animated,
        :final duration,
        :final curveId,
      ):
        final scalars = <double>[
          descendantRect.left,
          descendantRect.top,
          descendantRect.width,
          descendantRect.height,
          scrollPadding.left,
          scrollPadding.top,
          scrollPadding.right,
          scrollPadding.bottom,
          viewportInsets.left,
          viewportInsets.top,
          viewportInsets.right,
          viewportInsets.bottom,
        ];
        if (scalars.any((value) => !value.isFinite) ||
            descendantRect.width < 0.0 ||
            descendantRect.height < 0.0 ||
            scrollPadding.left < 0.0 ||
            scrollPadding.top < 0.0 ||
            scrollPadding.right < 0.0 ||
            scrollPadding.bottom < 0.0 ||
            viewportInsets.left < 0.0 ||
            viewportInsets.top < 0.0 ||
            viewportInsets.right < 0.0 ||
            viewportInsets.bottom < 0.0) {
          throw ArgumentError('Invalid ENSURE_VISIBLE geometry: $mutation');
        }
        if (duration.isNegative || duration.inMicroseconds > 0xFFFFFFFF) {
          throw ArgumentError('Invalid animation duration: $duration');
        }
        if (curveId < 0 || curveId > 4) {
          throw ArgumentError('Invalid curve identifier: $curveId');
        }
        final suffixLength = animated ? 5 : 0;
        final data = ByteData(1 + 8 + 12 * 8 + 1 + suffixLength);
        data.setUint8(0, NativeOpcode.ensureVisible.code);
        data.setUint64(1, id.value, Endian.little);
        var byteOffset = 9;
        for (final value in scalars) {
          data.setFloat64(byteOffset, value, Endian.little);
          byteOffset += 8;
        }
        data.setUint8(byteOffset, animated ? 1 : 0);
        byteOffset += 1;
        if (animated) {
          data.setUint32(byteOffset, duration.inMicroseconds, Endian.little);
          data.setUint8(byteOffset + 4, curveId);
        }
        builder.add(data.buffer.asUint8List());
    }
  }

  void _encodePublicationIdentity(
    BytesBuilder builder,
    NativePublicationIdentity identity, {
    required int action,
    int? reason,
  }) {
    const maxId = 0x7FFFFFFFFFFFFFFF;
    final ids = [
      identity.sessionEpoch,
      identity.boundaryNodeId.value,
      identity.publicationId,
      identity.expectedPublishedGeneration,
      identity.candidateRootId.value,
    ];
    if (ids.any((id) => id < 0 || id > maxId) ||
        identity.sessionEpoch == 0 ||
        identity.publicationId == 0) {
      throw ArgumentError('Invalid PUBLICATION identity.');
    }
    final length = 40 + (reason == null ? 0 : 1);
    final data = ByteData(6 + length);
    data.setUint8(0, NativeOpcode.publication.code);
    data.setUint8(1, action);
    data.setUint32(2, length, Endian.little);
    for (var index = 0; index < ids.length; index++) {
      data.setUint64(6 + index * 8, ids[index], Endian.little);
    }
    if (reason != null) data.setUint8(46, reason);
    builder.add(data.buffer.asUint8List());
  }

  void _encodePropertyValue(BytesBuilder builder, NativeValue value) {
    switch (value) {
      case NativeNullValue():
        builder.addByte(NativeValueTag.nullType.code);

      case NativeBoolValue(:final value):
        final data = ByteData(2);
        data.setUint8(0, NativeValueTag.boolType.code);
        data.setUint8(1, value ? 1 : 0);
        builder.add(data.buffer.asUint8List());

      case NativeIntValue(:final value):
        final data = ByteData(1 + 8);
        data.setUint8(0, NativeValueTag.intType.code);
        data.setInt64(1, value, Endian.little);
        builder.add(data.buffer.asUint8List());

      case NativeDoubleValue(:final value):
        final data = ByteData(1 + 8);
        data.setUint8(0, NativeValueTag.doubleType.code);
        data.setFloat64(1, value, Endian.little);
        builder.add(data.buffer.asUint8List());

      case NativeStringValue(:final value):
        final strBytes = utf8.encode(value);
        if (strBytes.length > 0xFFFF) {
          throw ArgumentError('String value exceeds max length 65535: $value');
        }
        final data = ByteData(1 + 2);
        data.setUint8(0, NativeValueTag.stringType.code);
        data.setUint16(1, strBytes.length, Endian.little);
        builder.add(data.buffer.asUint8List());
        builder.add(strBytes);

      case NativeRectValue(:final value):
        final data = ByteData(1 + 32);
        data.setUint8(0, NativeValueTag.rectType.code);
        data.setFloat64(1, value.left, Endian.little);
        data.setFloat64(9, value.top, Endian.little);
        data.setFloat64(17, value.width, Endian.little);
        data.setFloat64(25, value.height, Endian.little);
        builder.add(data.buffer.asUint8List());

      case NativeSizeValue(:final value):
        final data = ByteData(1 + 16);
        data.setUint8(0, NativeValueTag.sizeType.code);
        data.setFloat64(1, value.width, Endian.little);
        data.setFloat64(9, value.height, Endian.little);
        builder.add(data.buffer.asUint8List());

      case NativeColorDescriptionValue(:final value):
        builder.addByte(NativeValueTag.colorValueType.code);
        _encodeColorRecord(builder, value);

      case NativeColorValue(:final argb):
        final data = ByteData(1 + 4);
        data.setUint8(0, NativeValueTag.colorType.code);
        data.setUint32(1, argb, Endian.little);
        builder.add(data.buffer.asUint8List());

      case NativeAttributedTextValue(:final value):
        final extended = value.runs.any((run) => run.colorValue != null);
        final strBytes = utf8.encode(value.text);
        if (strBytes.length > 0xFFFF) {
          throw ArgumentError(
            'AttributedText string exceeds max length 65535: ${value.text}',
          );
        }
        if (value.runs.length > 0xFFFF) {
          throw ArgumentError(
            'AttributedText runs count exceeds max 65535: ${value.runs.length}',
          );
        }
        final prefix = ByteData(1 + 2);
        prefix.setUint8(
          0,
          extended
              ? NativeValueTag.attributedTextValueType.code
              : NativeValueTag.attributedTextType.code,
        );
        prefix.setUint16(1, strBytes.length, Endian.little);
        builder.add(prefix.buffer.asUint8List());
        builder.add(strBytes);

        final runCountHeader = ByteData(2);
        runCountHeader.setUint16(0, value.runs.length, Endian.little);
        builder.add(runCountHeader.buffer.asUint8List());

        for (final run in value.runs) {
          final familyBytes = run.fontFamily != null
              ? utf8.encode(run.fontFamily!)
              : const <int>[];
          if (familyBytes.length > 0xFFFF) {
            throw ArgumentError(
              'AttributedText run fontFamily exceeds max length 65535: ${run.fontFamily}',
            );
          }
          final fixedRunData = ByteData(4 + 4 + 8 + 2 + 1 + 1);
          fixedRunData.setUint32(0, run.start, Endian.little);
          fixedRunData.setUint32(4, run.end, Endian.little);
          fixedRunData.setFloat64(8, run.fontSize, Endian.little);
          fixedRunData.setUint16(16, run.fontWeight, Endian.little);
          fixedRunData.setUint8(18, run.fontStyle);
          fixedRunData.setUint8(
            19,
            (run.color != null || run.colorValue != null) ? 1 : 0,
          );
          builder.add(fixedRunData.buffer.asUint8List());
          final color = run.color;
          if (run.colorValue != null && color != null) {
            throw ArgumentError('A text run cannot supply both color forms.');
          }
          if (extended && (color != null || run.colorValue != null)) {
            _encodeColorRecord(builder, run.colorValue ?? Color(color!));
          } else if (color != null) {
            final colorData = ByteData(4)..setUint32(0, color, Endian.little);
            builder.add(colorData.buffer.asUint8List());
          }

          final familyHeader = ByteData(2)
            ..setUint16(0, familyBytes.length, Endian.little);
          builder.add(familyHeader.buffer.asUint8List());
          if (familyBytes.isNotEmpty) {
            builder.add(familyBytes);
          }
        }
    }
  }

  void _encodeColorRecord(BytesBuilder builder, Color color) {
    final bytes = utf8.encode(jsonEncode(color.toColorRecord()));
    if (bytes.length > 0xffffffff) {
      throw ArgumentError('Color record exceeds wire length.');
    }
    final header = ByteData(4)..setUint32(0, bytes.length, Endian.little);
    builder.add(header.buffer.asUint8List());
    builder.add(bytes);
  }
}
