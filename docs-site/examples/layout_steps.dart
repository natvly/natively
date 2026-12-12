import 'package:natively/natively.dart';

import 'contact_row.dart';

class ContactNameStep extends StatelessWidget {
  const ContactNameStep({super.key});

  @override
  Widget build(BuildContext context) {
    // docs:begin name
    return const Text('Maya Chen');
    // docs:end name
  }
}

class PaddedNameStep extends StatelessWidget {
  const PaddedNameStep({super.key});

  @override
  Widget build(BuildContext context) {
    // docs:begin padding
    return const Padding(
      padding: EdgeInsetsDirectional.fromSTEB(16, 12, 16, 12),

      child: Text('Maya Chen'),
    );
    // docs:end padding
  }
}

class AvatarAndNameStep extends StatelessWidget {
  const AvatarAndNameStep({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsetsDirectional.fromSTEB(16, 12, 16, 12),

      // docs:begin row
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        spacing: 12,

        children: [ContactAvatar(), Text('Maya Chen')],
      ),
      // docs:end row
    );
  }
}

class ContactWidthExample extends StatelessWidget {
  const ContactWidthExample({super.key, required this.name, required this.fit});

  final String name;
  final FlexFit? fit;

  @override
  Widget build(BuildContext context) {
    // docs:begin fit
    final labels = ContactLabels(name: name);
    final middle = switch (fit) {
      null => labels,
      FlexFit.loose => Flexible(child: labels),
      FlexFit.tight => Expanded(child: labels),
    };
    // docs:end fit

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 12),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        spacing: 12,

        children: [
          const ContactAvatar(),

          middle,

          IconButton(
            tooltip: 'Contact details',
            onPressed: () {},

            icon: const Icon.adaptive(
              material: Icons.more_horiz,
              sfSymbol: SFSymbols.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class ContactLabels extends StatelessWidget {
  const ContactLabels({super.key, required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,

      children: [
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
        ),

        const Text('Design lead', maxLines: 1, overflow: TextOverflow.ellipsis),
      ],
    );
  }
}

class RowExample extends StatelessWidget {
  const RowExample({
    super.key,
    this.alignment = MainAxisAlignment.start,
    this.spacing = 0,
  });

  final MainAxisAlignment alignment;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    // docs:begin axis-row
    return Row(
      mainAxisAlignment: alignment,
      crossAxisAlignment: CrossAxisAlignment.center,
      spacing: spacing,

      children: const [LayoutTile('A'), LayoutTile('B'), LayoutTile('C')],
    );
    // docs:end axis-row
  }
}

class ColumnExample extends StatelessWidget {
  const ColumnExample({super.key});

  @override
  Widget build(BuildContext context) {
    // docs:begin axis-column
    return const Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      spacing: 6,

      children: [LayoutTile('A'), LayoutTile('B'), LayoutTile('C')],
    );
    // docs:end axis-column
  }
}

class GridExample extends StatelessWidget {
  const GridExample({super.key});

  @override
  Widget build(BuildContext context) {
    // docs:begin grid
    return GridView.builder(
      primary: false,
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
        mainAxisExtent: 36,
      ),
      itemCount: 6,
      itemBuilder: (context, index) => LayoutTile('${index + 1}'),
    );
    // docs:end grid
  }
}

class StackExample extends StatelessWidget {
  const StackExample({super.key});

  @override
  Widget build(BuildContext context) {
    // docs:begin stack
    return const Stack(
      children: [
        ContactAvatar(),

        Positioned(
          right: 0,
          bottom: 0,

          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Color(0xff2ed09a),
              borderRadius: BorderRadius.all(Radius.circular(6)),
            ),

            child: SizedBox(width: 12, height: 12),
          ),
        ),
      ],
    );
    // docs:end stack
  }
}

class LayoutTile extends StatelessWidget {
  const LayoutTile(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Color(0xff2458b3),
        borderRadius: BorderRadius.all(Radius.circular(5)),
      ),

      child: SizedBox(
        width: 38,
        height: 32,

        child: Center(
          child: Text(label, style: const TextStyle(color: Color(0xffffffff))),
        ),
      ),
    );
  }
}

class ContactLabelsStep extends StatelessWidget {
  const ContactLabelsStep({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsetsDirectional.fromSTEB(16, 12, 16, 12),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        spacing: 12,

        children: [
          ContactAvatar(),

          // docs:begin column
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,

            children: [
              Text(
                'Maya Chen',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
              ),

              Text('Design lead'),
            ],
          ),
          // docs:end column
        ],
      ),
    );
  }
}
