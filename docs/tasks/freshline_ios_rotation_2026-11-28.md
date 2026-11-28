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
