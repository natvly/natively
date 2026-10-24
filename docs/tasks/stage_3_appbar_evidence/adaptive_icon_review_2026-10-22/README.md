# Adaptive-icon review correction — 22 October 2026

The iOS 27.0 / iPhone 18 Pro Max probe reproduced small-symbol clipping before
the correction: the 8-point download symbol's ink height was 7 points versus the
independent image's 10 points at 1x. See leaf-before.log. The corrected test uses
3x pixel sampling, checks the full ink lies within the leaf, and compares ink
extents with an independent UIKit image. It covers four symbols at 8, 12, 14, 16,
24 and 48 points. See leaf-after.log.

Frame provenance: `packages/natively_widgets/test/fixtures/ios_symbol_leaf_frames.json`
records independent UIKit natural measurements on iOS 27.0. The
`recorded native symbol metrics flow through real Dart leaf frames` test feeds
these measurements through the actual Icon layout/engine and records its committed
native-node frame. Recording is explicit via NATIVELY_RECORD_SYMBOL_FRAMES=1;
normal tests compare without writing. The native test consumes these Dart-produced
frames through SET_FRAME and independently checks that current UIKit natural
bounds still match the recorded measurements. This is paired cross-language
coverage, not a claim of a fresh hosted application flow.

The production change leaves the SF Symbol live: zero-origin attachment bounds
and a zero-size attributed text font remove unrelated text-line metrics. There is
no production rasterisation, scale adjustment or extra padding. Rasterisation is
only used to inspect test output.

Other regression checks cover undersized-parent rejection, natural/expanded
frames, weight-only mapping-6 style without native-style properties, fake-host
v10 negotiation to v9 and the regenerated Material catalogue.
