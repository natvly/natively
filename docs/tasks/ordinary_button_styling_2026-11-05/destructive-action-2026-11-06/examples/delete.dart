import 'package:natively/natively.dart';

void main() => runApp(const NativeApp(home: DeleteExample()));

class DeleteExample extends StatefulWidget {
  const DeleteExample({super.key});

  @override
  State<DeleteExample> createState() => _DeleteExampleState();
}

class _DeleteExampleState extends State<DeleteExample> {
  int selections = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text('Delete selections: $selections'),
      actions: [
        MenuAnchor(
          menuChildren: [
            MenuItemButton(
              destructive: true,
              onPressed: () => setState(() => selections++),
              leadingIcon: const Icon.adaptive(
                material: Icons.delete,
                sfSymbol: SFSymbols.trash,
              ),
              child: const Text('Delete'),
            ),
            const MenuItemButton(
              destructive: true,
              onPressed: null,
              leadingIcon: Icon.adaptive(
                material: Icons.delete,
                sfSymbol: SFSymbols.trash,
              ),
              child: Text('Delete unavailable'),
            ),
          ],
          builder: (context, controller, child) => IconButton(
            tooltip: 'Item actions',
            onPressed: controller.open,
            icon: const Icon.adaptive(
              material: Icons.more_vert,
              sfSymbol: SFSymbols.ellipsis,
            ),
          ),
        ),
      ],
    ),
    body: const Text(
      'The example only counts selections; no deletion is performed.',
    ),
  );
}
