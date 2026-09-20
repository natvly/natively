// Public Flutter-compatible scrollbar support types.

/// The side of a scrollable on which a scrollbar is painted.
enum ScrollbarOrientation { left, right, top, bottom }

/// Minimal public scroll-notification contract used by
/// [ScrollNotificationPredicate].
///
/// Notification dispatch is not yet part of the Phase 11 supported surface.
class ScrollNotification {
  const ScrollNotification({this.depth = 0});

  final int depth;
}

/// A predicate used to filter scroll notifications.
typedef ScrollNotificationPredicate =
    bool Function(ScrollNotification notification);

/// Flutter-compatible default scroll-notification predicate.
bool defaultScrollNotificationPredicate(ScrollNotification notification) =>
    notification.depth == 0;
