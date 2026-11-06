# Evidence ledger — independent probes, not production support

2026-11-04. Existing authorized emulator-5554, API36. No UiAutomation endpoint,
TalkBack toggle, emulator setting change or other task session used. adb public
input/window/log/screenshot/recording only. Native app:
org.natively.assessment.menunesting.expressive, ProbeActivity.

| Artifact | Meaning / inspection |
| --- | --- |
| expressive-child.png | Focusable native child, root entered with D-pad Down twice and Enter. Checked Notifications uses the native selected shape; disabled Export/Unavailable. Dark, LTR, one level. Inspected. |
| expressive-back-parent.png | Settled result after **one** Back from child: parent remains. Inspected, not just a frame during exit. |
| expressive-selection.png | Native status Selected Notifications after a child selection and dismissal. Log confirms one callback for that activation. Inspected. |
| expressive-transitions.mp4 | Fresh public focusable-child run, native opening/keyboard child entry, Back/re-entry, leaf selection, pointer re-entry, outside child dismissal. Inspected via 2fps contact frames plus settled captures; not a high-frame-rate motion fidelity comparison. |
| expressive-transitions-contact.png | Unlabelled chronological frames, 0.5s spacing row-major. Initial idle interval precedes input. Native exit can briefly leave only the fading child visible. This is not a separate layout implementation. |
| focusable-windows.txt | Public WindowManager state: native root and child popup; child lacks NOT_FOCUSABLE. Bounds approximately root(24,301)360x444 and child(384,451)360x300 physical pixels. |
| focusable-events.log.txt | PID6541, tested literal focusable=true build. SELECT Notifications at16:52:09.263,16:57:12.898,16:58:52.852: distinct activations, not duplicate callbacks. Each input sequence has one SELECT. |
| nonfocusable-right-key.png / nonfocusable-child-key-attempt.png | Original official-sample-style focusable=false. Right alone did not open; Enter opened; subsequent tested keys did not reach child action. Preserve negative evidence. |
| nonfocusable-events.log.txt | PID3957, SUBMENU true/false and root dismissal, no SELECT. Does not prove every possible key sequence fails. |
| failed-intent-fixture-events.log.txt | PID5396, attempt to select focusability via intent reused a stale activity/intent and selected Profile. **Fixture failure**, not evidence against focusable=true. Superseded by literal-true build and actual window flags. |
| executed-apk-sha256.txt | Hash of actually executed expressive debug APK; APK omitted to keep evidence compact. Build sources and logs under native-probe/. |

The probe source's introductory comment still describes the original
non-focusable sample; the actual executed expression is explicitly
`PopupProperties(focusable = true)`. That source was archived verbatim for
provenance, including the unused intent tag from the failed fixture. Reproduction
uses the literal expression; do not infer execution from the stale comment/tag.
The title uses native Text, submenu indicator is a literal › in native Text, and
the root native MaterialButton fills its parent. These deliberate probe-content
choices do **not** establish matched AppBar icon/avatar metrics or full native
submenu affordance/accessibility acceptance. Native components draw all surfaces.

Earlier recordings/attempts retained in the isolated /tmp project were incomplete
because startup/input and recording deadlines raced; they are not acceptance
evidence. The compact log preserves the negative/failed attempts separately.
The baseline AppCompat flavor compiled, but its early keyboard attempt also raced
startup: **no AppCompat nested-keyboard result claimed**. No production fallback
to AppCompat is proposed, since the public Expressive focusable child answered
the implementation-relevant question.

No new light/RTL/large-text/AX/body-avatar/iOS runtime claims from this probe.
No production Natively body/nested application-input result yet. Existing valid
AppBar/native-reference evidence remains linked in the parent report.

Protected-file observation: Xcode project hash stayed
38666a731608f641c3d2fc7a0837d82e9947f6f9ccef39568e7d209a4d4678ea.
Counter icon_button.dart changed concurrently from the initially recorded
6e7e9611ecec3e5cb802bc12767673a7452bd12487e0600bd8888a837a8f7dfc to
75b926c6e59ecdf9531d4821efcb5256164691d5a5cd40f19783333cdf8fffdd.
This chat did not edit either protected file or restore the concurrent change.
