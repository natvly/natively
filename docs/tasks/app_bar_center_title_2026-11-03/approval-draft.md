# Proposed ADR amendment text — shared compact title preference

Historical approval draft. The owner subsequently approved its four scoped
decisions and corresponding ADR-0042 amendment in this chat on 3 November 2026.
The accepted text is appended to [ADR-0042](../../adr/0042-native-appbar-large-titles.md).
No new ADR number or wire version was reserved; no cross-chat coordination was
performed. The original decision text follows for review history.

Proposed decision:

Admit experimental nullable `AppBar.centerTitle` with a null default, controlling
only the compact title representation. On Android resolve
`android.titleAlignment` first, then shared true→center / false→logical start;
otherwise omit the request and retain the native default. Keep
`android.expandedTitleAlignment` independent. Compact native subtitles follow the
same effective compact alignment. Existing composed standard titles receive that
alignment as native Toolbar custom-child gravity; descendant layout is unchanged.

On iOS all three shared values preserve the existing UIKit title/titleView,
subtitle, large-title, search and navigation-transition mapping. Both explicit
values are documented compatibility no-ops. In particular false does not force
leading compact placement, and true does not force centered large placement.
Do not change UINavigationItem style or introduce a renderer/offset to enforce
these requests. The newly documented iOS 27.2 titleAlignment preference remains
deferred pending independent native verification/admission; this initial host
does not opt into it on newer runtimes.

Clearing reveals any remaining Android override and eventually restores the
selected native representation's default. Alignment updates preserve compatible
Element, native bar/control/root and descendant State identity. Use the existing
projection capability, mounted property/removal, measurement fields/cache and
transport framing. No new protocol, capability or interaction state is required.

Native fitting may narrow/shift/truncate titles or leave zero visible space.
Configured leading centers compact content within the remaining Toolbar, not the
whole bar; expanded CTL bounds stay independent. Existing invalid composition
combinations and search/menu rules remain unchanged. This is native compatibility,
not Flutter appearance parity or an admission of shared theme/expanded placement.

Approval should explicitly cover the four decisions in the
[proposal](README.md#6-decisions-requiring-approval). Public docs must include the
limitations adjacent to `centerTitle`, and supported-surface status changes only
after the bounded validation in that proposal passes.
