import 'package:natively/natively.dart';

// Application-runtime fixture for ADR-0025 descendant-first scope retirement.
void main() => runApp(const _NestedRetirementFixture());

class _NestedRetirementFixture extends StatefulWidget {
  const _NestedRetirementFixture();

  @override
  State<_NestedRetirementFixture> createState() =>
      _NestedRetirementFixtureState();
}

class _NestedRetirementFixtureState extends State<_NestedRetirementFixture> {
  bool showParent = true;
  int parentGeneration = 0;
  String parentResult = 'pending';
  String childResult = 'pending';
  final List<String> settlements = [];

  void _settled(String owner, String? result) {
    if (!mounted) return;
    setState(() {
      final value = result ?? 'null';
      settlements.add('$owner:$value');
      if (owner == 'parent') {
        parentResult = value;
      } else {
        childResult = value;
      }
    });
  }

  @override
  Widget build(BuildContext context) => Container(
    color: Colors.white,
    child: Column(
      children: [
        SafeArea(
          bottom: false,
          child: SizedBox(
            width: 300,
            height: 56,
            child: TextButton(
              child: Text(showParent ? 'Remove parent' : 'Recreate parent'),
              onPressed: () => setState(() {
                if (!showParent) parentGeneration++;
                showParent = !showParent;
              }),
            ),
          ),
        ),

        Text('Parent: $parentResult; child: $childResult'),

        Text('Settlement order: ${settlements.join(', ')}'),

        Expanded(
          child: showParent
              ? Navigator(
                  key: ValueKey('parent-$parentGeneration'),
                  onGenerateInitialRoutes: (_, _) => [
                    NativePageRoute<String>(
                      builder: (_) => _ParentPage(onResult: _settled),
                    ),
                  ],
                )
              : const Text('Parent retired'),
        ),
      ],
    ),
  );
}

class _ParentPage extends StatefulWidget {
  const _ParentPage({required this.onResult});

  final void Function(String owner, String? result) onResult;

  @override
  State<_ParentPage> createState() => _ParentPageState();
}

class _ParentPageState extends State<_ParentPage> {
  bool showChild = true;
  int childGeneration = 0;

  @override
  Widget build(BuildContext context) => Container(
    color: Colors.white,
    child: Column(
      children: [
        SizedBox(
          width: 300,
          height: 56,
          child: TextButton(
            child: Text(showChild ? 'Remove child' : 'Recreate child'),
            onPressed: () => setState(() {
              if (!showChild) childGeneration++;
              showChild = !showChild;
            }),
          ),
        ),
        SizedBox(
          width: 300,
          height: 56,
          child: TextButton(
            child: const Text('Push parent detail'),
            onPressed: () => Navigator.of(context)
                .push<String>(
                  NativePageRoute<String>(
                    builder: (_) => const _DetailPage(owner: 'parent'),
                  ),
                )
                .then((result) => widget.onResult('parent', result)),
          ),
        ),
        Expanded(
          child: showChild
              ? Navigator(
                  key: ValueKey('child-$childGeneration'),
                  onGenerateInitialRoutes: (_, _) => [
                    NativePageRoute<String>(
                      builder: (_) => _ChildPage(onResult: widget.onResult),
                    ),
                  ],
                )
              : const Text('Child retired'),
        ),
      ],
    ),
  );
}

class _ChildPage extends StatelessWidget {
  const _ChildPage({required this.onResult});

  final void Function(String owner, String? result) onResult;

  @override
  Widget build(BuildContext context) => Container(
    color: Colors.white,
    child: Center(
      child: SizedBox(
        width: 250,
        height: 56,
        child: TextButton(
          child: const Text('Push child detail'),
          onPressed: () => Navigator.of(context)
              .push<String>(
                NativePageRoute<String>(
                  builder: (_) => const _DetailPage(owner: 'child'),
                ),
              )
              .then((result) => onResult('child', result)),
        ),
      ),
    ),
  );
}

class _DetailPage extends StatelessWidget {
  const _DetailPage({required this.owner});

  final String owner;

  @override
  Widget build(BuildContext context) => Container(
    color: Colors.blue,
    child: Center(
      child: SizedBox(
        width: 250,
        height: 56,
        child: TextButton(
          child: Text('Pop $owner detail'),
          onPressed: () => Navigator.of(context).pop<String>('done'),
        ),
      ),
    ),
  );
}
