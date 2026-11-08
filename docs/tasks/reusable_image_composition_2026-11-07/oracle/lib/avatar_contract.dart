import 'package:flutter/material.dart';

/// Flutter reference for the proposed Natively API; not a Natively implementation.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.url,
    required this.initials,
    this.size = 48,
    this.decorative = false,
  });

  final String url;
  final String initials;
  final double size;
  final bool decorative;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: ClipOval(
      child: Image.network(
        url,
        fit: BoxFit.cover,
        semanticLabel: decorative ? null : 'Profile photograph for $initials',
        excludeFromSemantics: decorative,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) =>
            frame == null
            ? ProfileInitials(initials: initials, decorative: decorative)
            : child,
        errorBuilder: (context, error, stackTrace) =>
            ProfileInitials(initials: initials, decorative: decorative),
      ),
    ),
  );
}

class ProfileInitials extends StatelessWidget {
  const ProfileInitials({
    super.key,
    required this.initials,
    this.decorative = false,
  });

  final String initials;
  final bool decorative;

  @override
  Widget build(BuildContext context) => Container(
    alignment: Alignment.center,
    decoration: const BoxDecoration(
      color: Color(0xff673ab7),
      shape: BoxShape.circle,
    ),
    child: Text(
      initials,
      semanticsLabel: decorative ? '' : 'Profile initials $initials',
      style: const TextStyle(color: Colors.white, fontSize: 18),
    ),
  );
}

class ProfileAction extends StatelessWidget {
  const ProfileAction({
    super.key,
    required this.url,
    required this.initials,
    required this.onPressed,
  });

  final String url;
  final String initials;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Open profile',
    onPressed: onPressed,
    icon: ProfileAvatar(
      url: url,
      initials: initials,
      size: 32,
      decorative: true,
    ),
  );
}

/// Provide two controlled local URLs, such as /held/a and /held/b.
class SourceReplacementExample extends StatefulWidget {
  const SourceReplacementExample({
    super.key,
    required this.sourceA,
    required this.sourceB,
    required this.onOpenProfile,
  });

  final String sourceA;
  final String sourceB;
  final VoidCallback? onOpenProfile;

  @override
  State<SourceReplacementExample> createState() =>
      _SourceReplacementExampleState();
}

class _SourceReplacementExampleState extends State<SourceReplacementExample> {
  bool _showSecond = false;

  @override
  Widget build(BuildContext context) {
    final source = _showSecond ? widget.sourceB : widget.sourceA;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ProfileAvatar(
          key: const ValueKey('body-profile'),
          url: source,
          initials: 'BE',
        ),
        SizedBox(
          width: 64,
          height: 64,
          child: ProfileAction(
            key: const ValueKey('profile-action'),
            url: source,
            initials: 'BE',
            onPressed: widget.onOpenProfile,
          ),
        ),
        TextButton(
          onPressed: () => setState(() => _showSecond = !_showSecond),
          child: const Text('Switch source'),
        ),
      ],
    );
  }
}
