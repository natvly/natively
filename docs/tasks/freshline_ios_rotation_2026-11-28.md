# iOS rotation and keyboard-free Scaffold geometry

FreshLine's splash stacks a cover image and a rectangular gradient. Both
widgets fill the route in its settled portrait and landscape orientations.
UIKit's rotation transaction interpolated their retained view frames, but the
decoration host immediately resized the two paint layers and installed a new
mask at the destination size. A subsequent run also captured a cover image
whose leaf pixel frame resolved outside the animation while its clip still
interpolated. Updating the app's image fit or Dart positioning would leave
both native timing problems in place.

The iOS decoration host keeps the existing gradient and the foreground or
background paint plane. A rectangular gradient already draws inside its own
bounds. When UIKit supplies an additive size animation for the retained view,
the host applies that timing to both layers and derives their local center
motion from the size delta. Existing shape masks still own shaped clipping.
The retained Image view resolves its native pixel fit in the same UIKit
animation context as its resized clip. Both change the existing canonical
frame application, without running an independent rotation animator.

A disposable FreshLine route put the same expanding splash inside a plain
Scaffold. No AppBar, bottom bar, outer SafeArea or focused editor was present.
In both landscape orientations, the 844 × 390 pt route offered its body only
844 × 356 pt. The app safe-area bottom was 20 pt. UIKit's hidden keyboard guide
retained the portrait bottom extent of 34 pt, which the environment observer
published as keyboard obstruction. Scaffold allocated its specified keyboard
clearance from that report.

On iOS 17 and later, the existing keyboard observer follows a private native
guide that spans the root viewport and sets `usesBottomSafeArea = false`.
UIKit then places a hidden guide at the viewport bottom, while safe-area
observation remains separate. Both keyboard sampling and the existing
off-window guide check use the same native observation. The app's own guide
keeps its configured behavior. The observer removes its private views on
detachment. iOS 15 and 16 keep the existing root-guide policy.

## Verification

- On the existing iPhone 17e simulator with iOS 26.4, drove portrait →
  landscape right → portrait → landscape left → portrait with the exact
  reported app composition. The old gradient deviated in 71 captured
  intermediate presentation samples. With the fix, all four transitions had
  no gradient size mismatch to the 0.01 pt trace precision and no image
  underfill in 192 samples. Video frames also showed continuous tint over
  the visible photo.
- The independent plain Scaffold fixture reached 844 × 390 pt in both
  landscape orientations and reported 0 pt of keyboard occlusion when
  hidden. Showing a native keyboard in portrait reported 335 pt and reduced
  the body from 844 to 509 pt. Dismissal returned the body to 844 pt and the
  keyboard inset to zero. The original app guide retained its 34/20 pt
  portrait/landscape safe-area policy.
- Eight UIKit tests passed. The resize regressions cover fitted image pixels
  and retained foreground and background gradients while their owning views
  also move.
  Additional checks cover native gradient modes, shaped decoration pixels,
  paint reparenting, occlusion through a translated route, guide lifetime
  and transaction handoff. The old host failed the retained gradient and
  image-fit tests before the fix. The optional macOS stub test build
  reported the existing ambiguous `CAShapeLayer` reference also present on
  the unchanged baseline.

Dart owns the final geometry. The iOS host maps that geometry to retained
paint layers and translates native environment observations. UIKit owns
rotation, keyboard positioning and interpolation. There are no public API or
wire changes. Shaped or independently transformed gradient animation was
outside this verification, as were physical devices and legacy iOS runtimes.

Platform references: [UIKit view animation](https://developer.apple.com/documentation/uikit/uiview),
[Core Animation size interpolation](https://developer.apple.com/documentation/quartzcore/cabasicanimation),
and [keyboard guide safe-area policy](https://developer.apple.com/documentation/uikit/uikeyboardlayoutguide/usesbottomsafearea).

## Onboarding follow-up

FreshLine's onboarding uses an expanding-width, fixed-height card, a
`ClipRRect` around its cover photo, and shaped badge fills and borders
inside an ordinary scrolling body. A second recording shows an intermediate
cutoff during rotation. Both endpoints already had the authored photo sizes
of 400 × 342 pt in portrait and 916 × 342 pt in landscape.

On an iPhone 18 Pro Max simulator with iOS 27.0, a return to portrait sampled
the clip and photo view at 833.72 pt wide while the clip path already measured
400 pt. The adjacent badge rail was 801.72 pt wide while its fill and border
already measured 368 pt. UIKit's presentation frames for the labels and image
pixels tracked their parent frames. The rounded paint paths were the early
updates.

The existing iOS decoration host now retains the uniform inside border ring
alongside its shaped fill and explicit clip mask. The native resize timing
also drives their presentation contours and local layer geometry. The
host interpolates paths with compatible elements inside Core Animation.
Path changes with different elements use their ordinary committed update.
Paint ordering, the clip's ownership of child visibility, and Dart layout
remain in their original components.

The exact app composition completed portrait → landscape right → portrait →
landscape left → portrait. The previous host disagreed with the enclosing
view in all 63 comparable intermediate samples. The corrected host had zero
mask, rail-fill, or rail-border deviations beyond 0.05 pt in 64 intermediate
samples. The photo covered its clip, and the trailing badge kept a 6 pt
spacing from the rail throughout.

The bottom badge can lie below the initial landscape viewport because the
app keeps its authored card height. Advancing the native list to the end of
its allowed range moved the badge's bottom from y=465.17 to y=385.17 in
the 440 pt viewport. The card size and app layout were preserved.

Twelve focused UIKit tests passed, covering rounded clipping and paint during resize,
shape pixels, existing gradient and image resize, border placement, shadows,
and the keyboard observation. The old host failed the new resize regression
on the clip and paint dimensions and discarded its border ring on resize.
The iOS 27 run covers normal completed rotations. Independently transformed
decoration, shaped-gradient animation and overlapping live geometry requests
were outside this run.
