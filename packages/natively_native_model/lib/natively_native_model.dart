/// Natively Native Model library.
///
/// Owns platform-neutral representations of native nodes, properties, events, and mutations.
///
/// See `docs/MODULE_BOUNDARIES.md`, `docs/NODE_MODEL.md`, and `ARCHITECTURE.md`.
library;

export 'package:natively_geometry/natively_geometry.dart'
    show EdgeInsets, Offset, Rect, Size;

export 'src/change_set.dart' show NativeChangeSet, NativeChangeSetBuilder;
export 'src/environment.dart' show NativeEnvironmentSnapshot;
export 'src/event.dart' show NativeEventDescriptor;
export 'src/id.dart' show NativeNodeId, NativeNodeIdAllocator;
export 'src/mutation.dart'
    show
        CorrectScrollOffsetMutation,
        SearchActiveMutation,
        MenuActiveMutation,
        CreateNodeMutation,
        DeleteNodeMutation,
        EnsureVisibleMutation,
        InsertChildMutation,
        MoveChildMutation,
        MutationBatch,
        MutationConsumer,
        NativeMutation,
        PublicationOpenMutation,
        PublicationRequiredPresentation,
        PublicationStageMutation,
        PublicationPublishMutation,
        PublicationAbortMutation,
        PublicationQueryStatusMutation,
        NavigationMutation,
        RegisterEventMutation,
        RemoveChildMutation,
        ScrollToMutation,
        SetFrameMutation,
        SetPropertyMutation,
        UnregisterEventMutation;
export 'src/navigation.dart';
export 'src/node.dart' show NativeNode, NativeViewType;
export 'src/property.dart'
    show
        NativeAttributedText,
        NativeAttributedTextValue,
        NativeBoolValue,
        NativeColorValue,
        NativeColorDescriptionValue,
        NativeDoubleValue,
        NativeIntValue,
        NativeNullValue,
        NativeProperty,
        NativeRectValue,
        NativeSizeValue,
        NativeStringValue,
        NativeTextRun,
        NativeValue;
export 'src/publication.dart' show NativePublicationIdentity;
export 'src/sheet_options.dart';
export 'src/tree.dart' show NativeTreeSnapshot;
