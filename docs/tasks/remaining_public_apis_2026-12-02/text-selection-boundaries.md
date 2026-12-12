# WidgetSpan and SelectionArea ownership

[ADR-0020](../../adr/0020-native-text-selection-and-platform-services.md#7-selectionarea-and-widgetspan-decision)
continues to block both APIs. The implementation review found distinct
platform boundaries for the two requests.

## WidgetSpan

The pinned constructor takes `child`, `alignment`, `baseline` and `style`.
The child must retain element and native identity while its measured
placeholder affects line breaking, baseline and selection. Ellipsis or
removal must also retire the child's visible and accessible placement.

UIKit TextKit 2 can attach a live UIView with
`NSTextAttachmentViewProvider`. The existing normal paragraph uses a
UILabel, so a TextKit 2 paragraph path would need review of measurement
identity, attachment placement and the lifecycle of independently mounted
child nodes. Android's public `ReplacementSpan` owns the text placeholder's
size and paint into a Canvas. Its accessibility description on API 30+
represents text metadata for that span. An independently interactive View
would still need separate hosting and placement.

An ownership reversal would need a verified Android live-view attachment
path plus an iOS TextKit 2 path. A fresh ABI proposal would then need
typed attachment geometry inputs, placeholder order and bounds output,
and a lifecycle owner for list reuse, line clipping and accessibility.
The present attributed-text wire carries styled UTF-16 runs.

[UIKit text attachment views](https://developer.apple.com/documentation/uikit/nstextattachmentviewprovider)
and [Android ReplacementSpan](https://developer.android.com/reference/android/text/style/ReplacementSpan).

## SelectionArea

The pinned constructor takes `key`, `focusNode`, `selectionControls`,
`contextMenuBuilder`, `magnifierConfiguration`, `onSelectionChanged`
and `child`. A region can contain separate selectable children and still
produce one current selection and copy result.

UIKit and Android associate the selection range, handles and copy
interaction with a text host. Natively already exposes selection across
multiple styled runs inside one host through `SelectableText.rich`.
Selection across mounted controls would require a native region owner
that can span those independent responders, or a reviewed selection
coordinator boundary. A single-document native primitive could preserve
native selection for contiguous content, while a region that accepts
arbitrary descendants still needs the cross-host capability. The existing
selection range events have per-node identity and lifetime.

[UIKit UITextView selection](https://developer.apple.com/documentation/uikit/uitextview/selectedrange)
and [Android TextView selection](https://developer.android.com/reference/android/widget/TextView#setTextIsSelectable(boolean)).
