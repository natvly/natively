# AppBar supplementary content — original scoped proposal

Historical proposal extracted without changing its contract wording. Its pending
approval language is superseded by [the recorded approval](../app_bar_supplementary_content_2026-11-07/APPROVALS.md).
The complete pre-relocation documents remain in the shared history archive.

## H — supplementary native leading content and predecessor back title

Expected: photo/name/status immediately after the system back/count, with the
native back action/gesture retained. Current ContactHeader is a centered titleView.
AppBar.centerTitle is explicitly a compatibility no-op on iOS. Existing leading
replaces the back; NativelyIosHost sets leftItemsSupplementBackButton=false.

Smallest proposed public extension to existing IOSAppBarStyle:

```dart
// On the predecessor's AppBar: UIKit owns the next route's back title.
AppBar(ios: const IOSAppBarStyle(backButtonTitle: '7'))

// On the conversation's AppBar: the existing passive subtree is supplementary.
AppBar(
  leading: const ContactHeader(),
  ios: const IOSAppBarStyle(leadingSupplementsBackButton: true),
  actions: [ChatOptions(/* existing callbacks */)],
)
```

Both members optional. Null/false preserve today's replacement/default behavior;
clearing restores it. backButtonTitle=null restores the predecessor's ordinary
native title. A supplied count represents fictional unread count, never route
stack depth. Android retains ordinary native navigation and ignores these explicitly
iOS-only properties. centerTitle, AppBar defaults and action controls stay unchanged.

Owners: packages/natively_widgets/lib/src/app_bar.dart and existing AppBar property
validation; native/ios/Sources/NativelyIos/NativelyIosHost.swift's AppBar binding
and native route UINavigationItem. Existing subtree slot/measurement remains the
content owner; no new native view type, touch target, navigation coordinator or
transport opcode. API property/capability representation needs the corresponding
existing model/host validation. Amend ADR-0041/0045, document defaults/clearing.

[UIKit leftItemsSupplementBackButton](https://developer.apple.com/documentation/uikit/uinavigationitem/leftitemssupplementbackbutton)
is an established public mapping, as is UINavigationItem.backButtonTitle.
Native fitting may constrain the supplementary content; assess actual allocation,
RTL, long predecessor labels, 1.6× text and back swipe before choosing responsive
example composition. Do not force a custom back control or silently suppress status.

Minimal reproduction: push the current ContactHeader title with centerTitle:false;
it remains centered. Putting it in leading removes system back. Acceptance requires
both supplementary content and native back together, retained updates/clearing,
working back/menu/gesture, larger text and no clipped name/status.
