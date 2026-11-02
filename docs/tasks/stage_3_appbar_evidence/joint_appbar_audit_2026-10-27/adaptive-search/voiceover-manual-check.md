# Physical VoiceOver check — bounded owner-assisted pass

Executed on the identified iPhone 14 Pro Max, iOS 27.2 (24B119), using a separate
Search Acceptance profile app. Counter was not replaced. Actual VoiceOver swipes
and double taps were performed by the owner; direct accessibility actions were
not substituted.

The default-disposal checklist covered discovery/editing, keyboard submission,
the dimmed result, Annual activation, asynchronous replacement, dismissal/focus
and reopening. The owner answered **“It works fine.”** This is a checklist-level
pass, not a detailed spoken transcript. Earlier the owner specifically reported
“Unavailable report result, dimmed button,” UIKit's disabled announcement.

For retention the owner reported **“New report was still visible when I closes
and open search again”** and, asked whether it was actually announced rather than
only visible, clarified **“Announced; focus usable.”** This establishes accessible
retained results after reopening. Instrumented callback/disposal counts remain
separate reused application evidence; the brief replies are not event traces.

VoiceOver was restored to its original **OFF** setting and device status verified.
A phone call interrupted participation; the app was foregrounded again. No phone
OS change, Counter replacement or physical transition recording is claimed.

[Completion evidence and prerequisites](acceptance-extended-2026-10-29/acceptance-completion-2026-10-30/README.md) ·
[Overall matrix](acceptance-extended-2026-10-29/README.md).
This bounded check does not establish every VoiceOver setting, older-runtime
behavior or complete platform acceptance. Apple's guidance is
[Performing accessibility testing for your app](https://developer.apple.com/documentation/accessibility/performing-accessibility-testing-for-your-app).

The full protocol remains below for reproducibility. Completed steps above need
not be repeated unless a fixture change invalidates them. Use actual one-finger next/previous swipes and double-tap activation throughout:

1. From “Accessible documents,” discover and open “Search documents.” Edit a
   query using VoiceOver's keyboard. Confirm query/selection are announced.
2. Swipe from the editor into results. Discover “Annual report result,”
   “Unavailable report result,” and “Retained report result.” The disabled result
   must be announced as unavailable and must not activate.
3. Focus Annual and double-tap once. Its application callback starts a short
   asynchronous update which removes that focused row and the loading label.
   Confirm focus lands coherently on surviving content, not a removed target;
   discover/activate “New report result” and the retained result. No duplicate
   activation of Annual may occur after removal.
4. Discover the native close/cancel control and dismiss. Confirm VoiceOver can
   traverse the originating page/search entry again; no stranded modal focus or
   keyboard. Under default disposal, reopening creates fresh results State after one completed-
   dismissal disposal. With explicit retention, reopening reuses State with no
   close-only disposal. Teardown disposes the current lifetime exactly once under
   either policy, with no stale callbacks.
5. Separately use `app_bar_search_acceptance.dart`: edit `report`, activate the
   actual keyboard Search key and confirm “Submission 1: report” exactly once.
   Result activation is not submission. Repeat a short discovery/dismissal check
   in the other appearance and larger text.

Retain a short recording with spoken VoiceOver output where capture permits,
the event excerpt and pass/fail per step. If application publication fails, keep
that evidence and stop that sequence; do not replace gestures with direct AX
actions or change loading/results retention to obtain a pass. The bounded actual-gesture check above is complete. Do not repeat it unless
a changed implementation invalidates that evidence. No broader all-settings or
older-runtime acceptance is inferred.
