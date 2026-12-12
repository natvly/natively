// Canonical binary wire decoder for Natively MutationBatch.
//
// Conforms to docs/FFI_ABI.md, docs/MUTATION_ORDERING.md, and ARCHITECTURE.md.

import 'dart:convert';
import 'dart:typed_data';

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'navigation_wire.dart';
import 'protocol.dart';

/// Safe bounds-checked binary wire decoder for [MutationBatch].
class BinaryMutationBatchDecoder {
  const BinaryMutationBatchDecoder();

  /// Decodes [bytes] into a canonical [MutationBatch].
  ///
  /// Throws [NativelyWireFormatException] if the buffer is malformed, truncated,
  /// has an invalid magic/version, or contains trailing unparsed bytes.
  MutationBatch decode(Uint8List bytes) {
    if (bytes.length < nativelyWireHeaderLength) {
      throw NativelyWireFormatException(
        'Buffer length (${bytes.length}) is smaller than required header length ($nativelyWireHeaderLength)',
        0,
      );
    }

    final byteData = ByteData.sublistView(bytes);

    final magic = byteData.getUint32(0, Endian.little);
    if (magic != nativelyWireMagic) {
      throw NativelyWireFormatException(
        'Invalid wire magic 0x${magic.toRadixString(16)} (expected 0x${nativelyWireMagic.toRadixString(16)})',
        0,
      );
    }

    final version = byteData.getUint32(4, Endian.little);
    if (version != nativelyWireAbiVersion) {
      throw NativelyWireFormatException(
        'Unsupported ABI version $version (expected $nativelyWireAbiVersion)',
        4,
      );
    }

    final mutationCount = byteData.getUint32(8, Endian.little);
    final payloadLength = byteData.getUint32(12, Endian.little);

    if (bytes.length != nativelyWireHeaderLength + payloadLength) {
      throw NativelyWireFormatException(
        'Buffer length mismatch: buffer is ${bytes.length} bytes, '
        'expected ${nativelyWireHeaderLength + payloadLength} bytes',
        12,
      );
    }

    var offset = nativelyWireHeaderLength;
    final mutations = <NativeMutation>[];

    for (var i = 0; i < mutationCount; i++) {
      if (offset >= bytes.length) {
        throw NativelyWireFormatException(
          'Truncated buffer: expected $mutationCount mutations, found only $i',
          offset,
        );
      }

      final rawOpcode = byteData.getUint8(offset);
      offset += 1;
      final opcode = NativeOpcode.tryFromCode(rawOpcode);
      if (opcode == null) {
        throw NativelyWireFormatException(
          'Unknown mutation opcode 0x${rawOpcode.toRadixString(16)}',
          offset - 1,
        );
      }

      switch (opcode) {
        case NativeOpcode.publication:
          _requireRemaining(bytes, offset, 5);
          final action = byteData.getUint8(offset);
          final length = byteData.getUint32(offset + 1, Endian.little);
          _requireRemaining(bytes, offset + 5, length);
          final body = offset + 5;
          const maxId = 0x7FFFFFFFFFFFFFFF;
          if (action == 1 && length >= 51) {
            final values = [
              for (var index = 0; index < 6; index++)
                byteData.getUint64(body + index * 8, Endian.little),
            ];
            final scopeKind = byteData.getUint8(body + 48);
            if (values.any((value) => value > maxId) ||
                values[0] == 0 ||
                values[2] == 0 ||
                values[4] == values[5] ||
                (scopeKind != 0 && scopeKind != 1) ||
                (scopeKind == 0 && values[1] == 0) ||
                (scopeKind == 1 && values[1] != 0)) {
              throw NativelyWireFormatException(
                'Invalid PUBLICATION OPEN identity or scope',
                body,
              );
            }
            final count = byteData.getUint16(body + 49, Endian.little);
            if (length != 51 + count * 8) {
              throw NativelyWireFormatException(
                'Invalid OPEN manifest length',
                body,
              );
            }
            final exits = <NativeNodeId>[];
            var prior = 0;
            for (var index = 0; index < count; index++) {
              final root = byteData.getUint64(
                body + 51 + index * 8,
                Endian.little,
              );
              if (root <= prior ||
                  root > maxId ||
                  root == values[5] ||
                  values[4] != 0 ||
                  scopeKind != 0) {
                throw NativelyWireFormatException(
                  'Invalid OPEN exit root',
                  body,
                );
              }
              exits.add(NativeNodeId(root));
              prior = root;
            }
            mutations.add(
              PublicationOpenMutation(
                identity: NativePublicationIdentity(
                  sessionEpoch: values[0],
                  boundaryNodeId: NativeNodeId(values[1]),
                  publicationId: values[2],
                  expectedPublishedGeneration: values[3],
                  candidateRootId: NativeNodeId(values[4]),
                ),
                oldRootId: NativeNodeId(values[5]),
                scopeKind: scopeKind,
                additionalExitRootIds: List.unmodifiable(exits),
              ),
            );
          } else if (action == 2 && length >= 58) {
            final values = [
              for (var index = 0; index < 6; index++)
                byteData.getUint64(body + index * 8, Endian.little),
            ];
            if (values.any((value) => value > maxId) ||
                values[0] == 0 ||
                values[1] == 0 ||
                values[2] == 0 ||
                values[5] == 0) {
              throw NativelyWireFormatException(
                'Invalid PUBLICATION STAGE identity',
                body,
              );
            }
            final requiredCount = byteData.getUint16(body + 48, Endian.little);
            final fixedLength = 58 + requiredCount * 32;
            if (length < fixedLength) {
              throw NativelyWireFormatException(
                'Truncated STAGE manifest',
                body,
              );
            }
            final required = <PublicationRequiredPresentation>[];
            var cursor = body + 50;
            var priorNavigator = 0;
            var priorPresentation = 0;
            for (var entry = 0; entry < requiredCount; entry++) {
              final navigator = byteData.getUint64(cursor, Endian.little);
              final presentation = byteData.getUint64(
                cursor + 8,
                Endian.little,
              );
              final contentRoot = byteData.getUint64(
                cursor + 16,
                Endian.little,
              );
              final generation = byteData.getUint64(cursor + 24, Endian.little);
              if ([
                    navigator,
                    presentation,
                    contentRoot,
                    generation,
                  ].any((value) => value == 0 || value > maxId) ||
                  navigator < priorNavigator ||
                  (navigator == priorNavigator &&
                      presentation <= priorPresentation)) {
                throw NativelyWireFormatException(
                  'Invalid PUBLICATION STAGE manifest',
                  cursor,
                );
              }
              required.add(
                PublicationRequiredPresentation(
                  navigatorNodeId: NativeNodeId(navigator),
                  presentationId: presentation,
                  contentRootId: NativeNodeId(contentRoot),
                  metricsGeneration: generation,
                ),
              );
              priorNavigator = navigator;
              priorPresentation = presentation;
              cursor += 32;
            }
            final nestedCount = byteData.getUint32(cursor, Endian.little);
            final nestedLength = byteData.getUint32(cursor + 4, Endian.little);
            if (length != fixedLength + nestedLength) {
              throw NativelyWireFormatException(
                'Invalid PUBLICATION STAGE nested length',
                cursor,
              );
            }
            final nestedPacket = Uint8List(
              nativelyWireHeaderLength + nestedLength,
            );
            final header = ByteData.sublistView(nestedPacket);
            header.setUint32(0, nativelyWireMagic, Endian.little);
            header.setUint32(4, nativelyWireAbiVersion, Endian.little);
            header.setUint32(8, nestedCount, Endian.little);
            header.setUint32(12, nestedLength, Endian.little);
            nestedPacket.setRange(
              nativelyWireHeaderLength,
              nestedPacket.length,
              bytes,
              cursor + 8,
            );
            final nested = decode(nestedPacket).mutations;
            if (nested.any(
              (mutation) =>
                  mutation is PublicationOpenMutation ||
                  mutation is PublicationStageMutation ||
                  mutation is PublicationPublishMutation ||
                  mutation is PublicationAbortMutation ||
                  mutation is PublicationQueryStatusMutation,
            )) {
              throw NativelyWireFormatException(
                'Nested PUBLICATION is forbidden',
                cursor + 8,
              );
            }
            mutations.add(
              PublicationStageMutation(
                identity: NativePublicationIdentity(
                  sessionEpoch: values[0],
                  boundaryNodeId: NativeNodeId(values[1]),
                  publicationId: values[2],
                  expectedPublishedGeneration: values[3],
                  candidateRootId: NativeNodeId(values[4]),
                ),
                stageRevision: values[5],
                requiredPresentations: required,
                mutations: nested,
              ),
            );
          } else if (action == 3 && length >= 56) {
            final values = [
              for (var index = 0; index < 6; index++)
                byteData.getUint64(body + index * 8, Endian.little),
            ];
            if (values.any((value) => value > maxId) ||
                values[0] == 0 ||
                values[1] == 0 ||
                values[2] == 0 ||
                values[5] == 0) {
              throw NativelyWireFormatException(
                'Invalid PUBLICATION PUBLISH identity',
                body,
              );
            }
            final nestedCount = byteData.getUint32(body + 48, Endian.little);
            final nestedLength = byteData.getUint32(body + 52, Endian.little);
            if (length != 56 + nestedLength) {
              throw NativelyWireFormatException(
                'Invalid PUBLICATION PUBLISH nested length',
                body + 52,
              );
            }
            final nestedPacket = Uint8List(
              nativelyWireHeaderLength + nestedLength,
            );
            final header = ByteData.sublistView(nestedPacket);
            header.setUint32(0, nativelyWireMagic, Endian.little);
            header.setUint32(4, nativelyWireAbiVersion, Endian.little);
            header.setUint32(8, nestedCount, Endian.little);
            header.setUint32(12, nestedLength, Endian.little);
            nestedPacket.setRange(
              nativelyWireHeaderLength,
              nestedPacket.length,
              bytes,
              body + 56,
            );
            final nested = decode(nestedPacket).mutations;
            if (nested.any(
              (mutation) =>
                  mutation is PublicationOpenMutation ||
                  mutation is PublicationStageMutation ||
                  mutation is PublicationPublishMutation ||
                  mutation is PublicationAbortMutation ||
                  mutation is PublicationQueryStatusMutation,
            )) {
              throw NativelyWireFormatException(
                'Nested PUBLICATION is forbidden',
                body + 56,
              );
            }
            mutations.add(
              PublicationPublishMutation(
                identity: NativePublicationIdentity(
                  sessionEpoch: values[0],
                  boundaryNodeId: NativeNodeId(values[1]),
                  publicationId: values[2],
                  expectedPublishedGeneration: values[3],
                  candidateRootId: NativeNodeId(values[4]),
                ),
                stageRevision: values[5],
                mutations: nested,
              ),
            );
          } else if ((action == 4 && length == 41) ||
              (action == 5 && length == 40)) {
            final values = [
              for (var index = 0; index < 5; index++)
                byteData.getUint64(body + index * 8, Endian.little),
            ];
            if (values.any((value) => value > maxId) ||
                values[0] == 0 ||
                values[2] == 0) {
              throw NativelyWireFormatException(
                'Invalid PUBLICATION identity',
                body,
              );
            }
            final identity = NativePublicationIdentity(
              sessionEpoch: values[0],
              boundaryNodeId: NativeNodeId(values[1]),
              publicationId: values[2],
              expectedPublishedGeneration: values[3],
              candidateRootId: NativeNodeId(values[4]),
            );
            if (action == 4) {
              final reason = byteData.getUint8(body + 40);
              if (reason > 2) {
                throw NativelyWireFormatException(
                  'Invalid PUBLICATION ABORT reason',
                  body + 40,
                );
              }
              mutations.add(
                PublicationAbortMutation(identity: identity, reason: reason),
              );
            } else {
              mutations.add(PublicationQueryStatusMutation(identity: identity));
            }
          } else {
            throw NativelyWireFormatException(
              'Unsupported or malformed PUBLICATION record',
              offset,
            );
          }
          offset += 5 + length;
        case NativeOpcode.navigation:
          _requireRemaining(bytes, offset, 5);
          final length = byteData.getUint32(offset + 1, Endian.little);
          _requireRemaining(bytes, offset + 5, length);
          mutations.add(
            NavigationMutation(
              NativeNavigationCodec.decodeCommand(
                Uint8List.sublistView(bytes, offset, offset + 5 + length),
              ),
            ),
          );
          offset += 5 + length;
        case NativeOpcode.createNode:
          _requireRemaining(bytes, offset, 8 + 2);
          final id = byteData.getUint64(offset, Endian.little);
          if (id < 0) {
            throw NativelyWireFormatException(
              'NodeId must be non-negative: $id',
              offset,
            );
          }
          offset += 8;
          final typeLen = byteData.getUint16(offset, Endian.little);
          offset += 2;
          _requireRemaining(bytes, offset, typeLen);
          final typeStr = _decodeUtf8(bytes, offset, typeLen);
          offset += typeLen;
          if (typeStr.isEmpty) {
            throw NativelyWireFormatException(
              'Empty viewType string in CREATE_NODE record',
              offset - typeLen,
            );
          }
          mutations.add(
            CreateNodeMutation(
              id: NativeNodeId(id),
              viewType: NativeViewType(typeStr),
            ),
          );

        case NativeOpcode.deleteNode:
          _requireRemaining(bytes, offset, 8);
          final id = byteData.getUint64(offset, Endian.little);
          if (id < 0) {
            throw NativelyWireFormatException(
              'NodeId must be non-negative: $id',
              offset,
            );
          }
          offset += 8;
          mutations.add(DeleteNodeMutation(id: NativeNodeId(id)));

        case NativeOpcode.insertChild:
          _requireRemaining(bytes, offset, 8 + 8 + 4);
          final parentId = byteData.getUint64(offset, Endian.little);
          if (parentId < 0) {
            throw NativelyWireFormatException(
              'parentId must be non-negative: $parentId',
              offset,
            );
          }
          offset += 8;
          final childId = byteData.getUint64(offset, Endian.little);
          if (childId < 0) {
            throw NativelyWireFormatException(
              'childId must be non-negative: $childId',
              offset,
            );
          }
          offset += 8;
          final index = byteData.getUint32(offset, Endian.little);
          offset += 4;
          mutations.add(
            InsertChildMutation(
              parentId: NativeNodeId(parentId),
              childId: NativeNodeId(childId),
              index: index,
            ),
          );

        case NativeOpcode.moveChild:
          _requireRemaining(bytes, offset, 8 + 8 + 4);
          final parentId = byteData.getUint64(offset, Endian.little);
          if (parentId < 0) {
            throw NativelyWireFormatException(
              'parentId must be non-negative: $parentId',
              offset,
            );
          }
          offset += 8;
          final childId = byteData.getUint64(offset, Endian.little);
          if (childId < 0) {
            throw NativelyWireFormatException(
              'childId must be non-negative: $childId',
              offset,
            );
          }
          offset += 8;
          final newIndex = byteData.getUint32(offset, Endian.little);
          offset += 4;
          mutations.add(
            MoveChildMutation(
              parentId: NativeNodeId(parentId),
              childId: NativeNodeId(childId),
              newIndex: newIndex,
            ),
          );

        case NativeOpcode.removeChild:
          _requireRemaining(bytes, offset, 8 + 8);
          final parentId = byteData.getUint64(offset, Endian.little);
          if (parentId < 0) {
            throw NativelyWireFormatException(
              'parentId must be non-negative: $parentId',
              offset,
            );
          }
          offset += 8;
          final childId = byteData.getUint64(offset, Endian.little);
          if (childId < 0) {
            throw NativelyWireFormatException(
              'childId must be non-negative: $childId',
              offset,
            );
          }
          offset += 8;
          mutations.add(
            RemoveChildMutation(
              parentId: NativeNodeId(parentId),
              childId: NativeNodeId(childId),
            ),
          );

        case NativeOpcode.setFrame:
          _requireRemaining(bytes, offset, 8 + 32);
          final id = byteData.getUint64(offset, Endian.little);
          if (id < 0) {
            throw NativelyWireFormatException(
              'NodeId must be non-negative: $id',
              offset,
            );
          }
          offset += 8;
          final left = byteData.getFloat64(offset, Endian.little);
          offset += 8;
          final top = byteData.getFloat64(offset, Endian.little);
          offset += 8;
          final width = byteData.getFloat64(offset, Endian.little);
          offset += 8;
          final height = byteData.getFloat64(offset, Endian.little);
          offset += 8;
          if (left.isNaN ||
              top.isNaN ||
              width.isNaN ||
              height.isNaN ||
              left.isInfinite ||
              top.isInfinite ||
              width.isInfinite ||
              height.isInfinite ||
              width < 0 ||
              height < 0) {
            throw NativelyWireFormatException(
              'Invalid frame geometry ($left, $top, $width, $height) in SET_FRAME record',
              offset - 32,
            );
          }
          mutations.add(
            SetFrameMutation(
              id: NativeNodeId(id),
              frame: Rect.fromLTWH(left, top, width, height),
            ),
          );

        case NativeOpcode.setProperty:
          _requireRemaining(bytes, offset, 8 + 2);
          final id = byteData.getUint64(offset, Endian.little);
          if (id < 0) {
            throw NativelyWireFormatException(
              'NodeId must be non-negative: $id',
              offset,
            );
          }
          offset += 8;
          final nameLen = byteData.getUint16(offset, Endian.little);
          offset += 2;
          _requireRemaining(bytes, offset, nameLen);
          final name = _decodeUtf8(bytes, offset, nameLen);
          offset += nameLen;
          _requireRemaining(bytes, offset, 1);
          final valueTag = byteData.getUint8(offset);
          offset += 1;
          final (NativeValue value, int consumed) = _decodePropertyValue(
            bytes,
            byteData,
            offset,
            valueTag,
          );
          offset += consumed;
          mutations.add(
            SetPropertyMutation(id: NativeNodeId(id), name: name, value: value),
          );

        case NativeOpcode.registerEvent:
          _requireRemaining(bytes, offset, 8 + 2);
          final id = byteData.getUint64(offset, Endian.little);
          if (id < 0) {
            throw NativelyWireFormatException(
              'NodeId must be non-negative: $id',
              offset,
            );
          }
          offset += 8;
          final eventLen = byteData.getUint16(offset, Endian.little);
          offset += 2;
          _requireRemaining(bytes, offset, eventLen);
          final eventType = _decodeUtf8(bytes, offset, eventLen);
          offset += eventLen;
          if (eventType.isEmpty) {
            throw NativelyWireFormatException(
              'Empty eventType string in REGISTER_EVENT record',
              offset - eventLen,
            );
          }
          mutations.add(
            RegisterEventMutation(id: NativeNodeId(id), eventType: eventType),
          );

        case NativeOpcode.unregisterEvent:
          _requireRemaining(bytes, offset, 8 + 2);
          final id = byteData.getUint64(offset, Endian.little);
          if (id < 0) {
            throw NativelyWireFormatException(
              'NodeId must be non-negative: $id',
              offset,
            );
          }
          offset += 8;
          final eventLen = byteData.getUint16(offset, Endian.little);
          offset += 2;
          _requireRemaining(bytes, offset, eventLen);
          final eventType = _decodeUtf8(bytes, offset, eventLen);
          offset += eventLen;
          if (eventType.isEmpty) {
            throw NativelyWireFormatException(
              'Empty eventType string in UNREGISTER_EVENT record',
              offset - eventLen,
            );
          }
          mutations.add(
            UnregisterEventMutation(id: NativeNodeId(id), eventType: eventType),
          );

        case NativeOpcode.scrollTo:
          _requireRemaining(bytes, offset, 8 + 8 + 1);
          final id = byteData.getUint64(offset, Endian.little);
          if (id < 0) {
            throw NativelyWireFormatException(
              'NodeId must be non-negative: $id',
              offset,
            );
          }
          offset += 8;
          final scrollOffset = byteData.getFloat64(offset, Endian.little);
          if (scrollOffset.isNaN ||
              scrollOffset.isInfinite ||
              scrollOffset < 0.0) {
            throw NativelyWireFormatException(
              'Invalid scroll offset in SCROLL_TO record: $scrollOffset',
              offset,
            );
          }
          offset += 8;
          final animatedByte = byteData.getUint8(offset);
          offset += 1;
          if (animatedByte != 0 && animatedByte != 1) {
            throw NativelyWireFormatException(
              'Invalid animated flag in SCROLL_TO record: $animatedByte',
              offset - 1,
            );
          }
          if (animatedByte == 1) {
            _requireRemaining(bytes, offset, 4 + 1);
            final durationMicros = byteData.getUint32(offset, Endian.little);
            offset += 4;
            final curveId = byteData.getUint8(offset);
            offset += 1;
            if (curveId > 4) {
              throw NativelyWireFormatException(
                'Invalid curve identifier in SCROLL_TO record: $curveId',
                offset - 1,
              );
            }
            mutations.add(
              ScrollToMutation(
                id: NativeNodeId(id),
                offset: scrollOffset,
                animated: true,
                duration: Duration(microseconds: durationMicros),
                curveId: curveId,
              ),
            );
          } else {
            mutations.add(
              ScrollToMutation(
                id: NativeNodeId(id),
                offset: scrollOffset,
                animated: false,
              ),
            );
          }

        case NativeOpcode.menuActive:
          _requireRemaining(bytes, offset, 17);
          final id = byteData.getUint64(offset, Endian.little);
          final owner = byteData.getUint64(offset + 8, Endian.little);
          final active = byteData.getUint8(offset + 16);
          if (owner <= 0 || owner > 0x7fffffffffffffff || active > 1) {
            throw NativelyWireFormatException(
              'Invalid MENU_ACTIVE owner/flag',
              offset,
            );
          }
          offset += 17;
          mutations.add(
            MenuActiveMutation(
              id: NativeNodeId(id),
              owner: owner,
              active: active == 1,
            ),
          );

        case NativeOpcode.searchActive:
          _requireRemaining(bytes, offset, 9);
          final id = byteData.getUint64(offset, Endian.little);
          final active = byteData.getUint8(offset + 8);
          if (active > 1) {
            throw NativelyWireFormatException(
              'Invalid SEARCH_ACTIVE flag',
              offset + 8,
            );
          }
          offset += 9;
          mutations.add(
            SearchActiveMutation(id: NativeNodeId(id), active: active == 1),
          );

        case NativeOpcode.correctScrollOffset:
          _requireRemaining(bytes, offset, 8 + 8);
          final id = byteData.getUint64(offset, Endian.little);
          offset += 8;
          final delta = byteData.getFloat64(offset, Endian.little);
          if (!delta.isFinite) {
            throw NativelyWireFormatException(
              'Invalid delta in CORRECT_SCROLL_OFFSET record: $delta',
              offset,
            );
          }
          offset += 8;
          mutations.add(
            CorrectScrollOffsetMutation(id: NativeNodeId(id), delta: delta),
          );

        case NativeOpcode.ensureVisible:
          _requireRemaining(bytes, offset, 8 + 12 * 8 + 1);
          final id = byteData.getUint64(offset, Endian.little);
          offset += 8;
          final values = List<double>.generate(12, (_) {
            final value = byteData.getFloat64(offset, Endian.little);
            offset += 8;
            return value;
          });
          if (values.any((value) => !value.isFinite) ||
              values[2] < 0.0 ||
              values[3] < 0.0 ||
              values.skip(4).any((value) => value < 0.0)) {
            throw NativelyWireFormatException(
              'Invalid geometry in ENSURE_VISIBLE record',
              offset - 12 * 8,
            );
          }
          final animatedByte = byteData.getUint8(offset++);
          if (animatedByte != 0 && animatedByte != 1) {
            throw NativelyWireFormatException(
              'Invalid animated flag in ENSURE_VISIBLE record: $animatedByte',
              offset - 1,
            );
          }
          var duration = Duration.zero;
          var curveId = 0;
          if (animatedByte == 1) {
            _requireRemaining(bytes, offset, 5);
            duration = Duration(
              microseconds: byteData.getUint32(offset, Endian.little),
            );
            offset += 4;
            curveId = byteData.getUint8(offset++);
            if (curveId > 4) {
              throw NativelyWireFormatException(
                'Invalid curve identifier in ENSURE_VISIBLE record: $curveId',
                offset - 1,
              );
            }
          }
          mutations.add(
            EnsureVisibleMutation(
              id: NativeNodeId(id),
              descendantRect: Rect.fromLTWH(
                values[0],
                values[1],
                values[2],
                values[3],
              ),
              scrollPadding: EdgeInsets.fromLTRB(
                values[4],
                values[5],
                values[6],
                values[7],
              ),
              viewportInsets: EdgeInsets.fromLTRB(
                values[8],
                values[9],
                values[10],
                values[11],
              ),
              animated: animatedByte == 1,
              duration: duration,
              curveId: curveId,
            ),
          );
      }
    }

    if (offset != bytes.length) {
      throw NativelyWireFormatException(
        'Trailing bytes in buffer: parsed $offset bytes out of ${bytes.length}',
        offset,
      );
    }

    return MutationBatch(mutations);
  }

  void _requireRemaining(Uint8List bytes, int offset, int required) {
    if (offset + required > bytes.length) {
      throw NativelyWireFormatException(
        'Truncated record: needs $required bytes at offset $offset, but buffer has only ${bytes.length}',
        offset,
      );
    }
  }

  String _decodeUtf8(Uint8List bytes, int offset, int length) {
    try {
      return utf8.decode(bytes.sublist(offset, offset + length));
    } catch (e) {
      throw NativelyWireFormatException(
        'Malformed UTF-8 string at offset $offset (length $length): $e',
        offset,
      );
    }
  }

  (NativeValue, int) _decodePropertyValue(
    Uint8List bytes,
    ByteData byteData,
    int offset,
    int rawValueTag,
  ) {
    final valueTag = NativeValueTag.tryFromCode(rawValueTag);
    if (valueTag == null) {
      throw NativelyWireFormatException(
        'Unknown value type tag 0x${rawValueTag.toRadixString(16)}',
        offset - 1,
      );
    }
    switch (valueTag) {
      case NativeValueTag.nullType:
        return (const NativeNullValue(), 0);

      case NativeValueTag.boolType:
        _requireRemaining(bytes, offset, 1);
        final val = byteData.getUint8(offset);
        if (val != 0 && val != 1) {
          throw NativelyWireFormatException(
            'Invalid boolean byte $val (must be 0 or 1)',
            offset,
          );
        }
        return (NativeValue.bool(val == 1), 1);

      case NativeValueTag.intType:
        _requireRemaining(bytes, offset, 8);
        final val = byteData.getInt64(offset, Endian.little);
        return (NativeValue.int(val), 8);

      case NativeValueTag.doubleType:
        _requireRemaining(bytes, offset, 8);
        final val = byteData.getFloat64(offset, Endian.little);
        if (!val.isFinite) {
          throw NativelyWireFormatException(
            'Invalid non-finite double value ($val) in SET_PROPERTY',
            offset,
          );
        }
        return (NativeValue.double(val), 8);

      case NativeValueTag.stringType:
        _requireRemaining(bytes, offset, 2);
        final strLen = byteData.getUint16(offset, Endian.little);
        _requireRemaining(bytes, offset + 2, strLen);
        final str = _decodeUtf8(bytes, offset + 2, strLen);
        return (NativeValue.string(str), 2 + strLen);

      case NativeValueTag.rectType:
        _requireRemaining(bytes, offset, 32);
        final left = byteData.getFloat64(offset, Endian.little);
        final top = byteData.getFloat64(offset + 8, Endian.little);
        final width = byteData.getFloat64(offset + 16, Endian.little);
        final height = byteData.getFloat64(offset + 24, Endian.little);
        if (left.isNaN ||
            top.isNaN ||
            width.isNaN ||
            height.isNaN ||
            left.isInfinite ||
            top.isInfinite ||
            width.isInfinite ||
            height.isInfinite ||
            width < 0 ||
            height < 0) {
          throw NativelyWireFormatException(
            'Invalid rect geometry ($left, $top, $width, $height) in SET_PROPERTY',
            offset,
          );
        }
        return (NativeValue.rect(Rect.fromLTWH(left, top, width, height)), 32);

      case NativeValueTag.sizeType:
        _requireRemaining(bytes, offset, 16);
        final width = byteData.getFloat64(offset, Endian.little);
        final height = byteData.getFloat64(offset + 8, Endian.little);
        if (width.isNaN ||
            height.isNaN ||
            width.isInfinite ||
            height.isInfinite ||
            width < 0 ||
            height < 0) {
          throw NativelyWireFormatException(
            'Invalid size geometry ($width, $height) in SET_PROPERTY',
            offset,
          );
        }
        return (NativeValue.size(Size(width, height)), 16);

      case NativeValueTag.colorType:
        _requireRemaining(bytes, offset, 4);
        final argb = byteData.getUint32(offset, Endian.little);
        return (NativeValue.color(argb), 4);

      case NativeValueTag.colorValueType:
        final (color, consumed, _) = _decodeColorRecord(
          bytes,
          byteData,
          offset,
        );
        return (NativeValue.colorValue(color), consumed);

      case NativeValueTag.attributedTextType:
      case NativeValueTag.attributedTextValueType:
        _requireRemaining(bytes, offset, 2);
        final strLen = byteData.getUint16(offset, Endian.little);
        _requireRemaining(bytes, offset + 2, strLen);
        final str = _decodeUtf8(bytes, offset + 2, strLen);
        var curOffset = offset + 2 + strLen;

        _requireRemaining(bytes, curOffset, 2);
        final runCount = byteData.getUint16(curOffset, Endian.little);
        curOffset += 2;

        final runs = <NativeTextRun>[];
        for (var i = 0; i < runCount; i++) {
          final runStartOffset = curOffset;
          _requireRemaining(bytes, curOffset, 20);
          final start = byteData.getUint32(curOffset, Endian.little);
          final end = byteData.getUint32(curOffset + 4, Endian.little);
          final fontSize = byteData.getFloat64(curOffset + 8, Endian.little);
          final fontWeight = byteData.getUint16(curOffset + 16, Endian.little);
          final fontStyle = byteData.getUint8(curOffset + 18);
          final hasColor = byteData.getUint8(curOffset + 19);
          curOffset += 20;

          if (hasColor > 1) {
            throw NativelyWireFormatException(
              'Invalid hasColor ($hasColor) in run $i',
              runStartOffset,
            );
          }

          int? colorArgb;
          Color? colorValue;
          if (hasColor == 1 &&
              valueTag == NativeValueTag.attributedTextValueType) {
            final decoded = _decodeColorRecord(bytes, byteData, curOffset);
            if (decoded.$3) {
              colorArgb = decoded.$1.toARGB32();
            } else {
              colorValue = decoded.$1;
            }
            curOffset += decoded.$2;
          } else if (hasColor == 1) {
            _requireRemaining(bytes, curOffset, 4);
            colorArgb = byteData.getUint32(curOffset, Endian.little);
            curOffset += 4;
          }

          _requireRemaining(bytes, curOffset, 2);
          final familyLen = byteData.getUint16(curOffset, Endian.little);
          curOffset += 2;
          _requireRemaining(bytes, curOffset, familyLen);
          final family = familyLen > 0
              ? _decodeUtf8(bytes, curOffset, familyLen)
              : null;
          curOffset += familyLen;

          if (start > end || end > str.length) {
            throw NativelyWireFormatException(
              'Invalid run offsets ($start..$end) for text of length ${str.length}',
              runStartOffset,
            );
          }
          if (fontSize <= 0 || !fontSize.isFinite) {
            throw NativelyWireFormatException(
              'Invalid fontSize ($fontSize) in run $i',
              runStartOffset,
            );
          }
          if (fontWeight < 100 || fontWeight > 900) {
            throw NativelyWireFormatException(
              'Invalid fontWeight ($fontWeight) in run $i',
              runStartOffset,
            );
          }
          if (fontStyle > 1) {
            throw NativelyWireFormatException(
              'Invalid fontStyle ($fontStyle) in run $i',
              runStartOffset,
            );
          }

          runs.add(
            NativeTextRun(
              start: start,
              end: end,
              fontSize: fontSize,
              fontWeight: fontWeight,
              fontStyle: fontStyle,
              fontFamily: family,
              color: colorArgb,
              colorValue: colorValue,
            ),
          );
        }

        final consumed = curOffset - offset;
        return (
          NativeValue.attributedText(
            NativeAttributedText(text: str, runs: runs),
          ),
          consumed,
        );
    }
  }

  (Color, int, bool) _decodeColorRecord(
    Uint8List bytes,
    ByteData data,
    int offset,
  ) {
    _requireRemaining(bytes, offset, 4);
    final length = data.getUint32(offset, Endian.little);
    _requireRemaining(bytes, offset + 4, length);
    try {
      final record = jsonDecode(_decodeUtf8(bytes, offset + 4, length));
      return (decodeColorRecord(record), 4 + length, record is int);
    } on FormatException {
      throw NativelyWireFormatException('Invalid COLOR_VALUE record', offset);
    } on ArgumentError {
      throw NativelyWireFormatException(
        'Invalid COLOR_VALUE component',
        offset,
      );
    }
  }
}
