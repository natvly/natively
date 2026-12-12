// Counter declares the public package. This file also runs as a fixture from
// the framework workspace, whose direct dependencies omit the facade.
// ignore: depend_on_referenced_packages
import 'package:natively/natively.dart';
import 'package:natively_widgets/natively_widgets.dart'
    show NativeControlRootElement;

void main() => runApp(const NativeApp(home: TasksPage()));

class TasksPage extends StatefulWidget {
  const TasksPage({super.key});

  @override
  State<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends State<TasksPage> {
  bool _showCompleted = false;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Tasks'),
      actions: [
        MenuAvailabilityAction(
          showCompleted: _showCompleted,
          onChanged: (value) => setState(() => _showCompleted = value!),
        ),
      ],
    ),
    body: Text(_showCompleted ? 'All tasks' : 'Incomplete tasks'),
  );
}

/// This application chooses a direct action when native menus are unavailable.
/// The snapshot is seeded by bootstrap before the first application build.
class MenuAvailabilityAction extends StatelessWidget {
  const MenuAvailabilityAction({
    super.key,
    required this.showCompleted,
    required this.onChanged,
    this.enabled = true,
  });

  final bool showCompleted;
  final void Function(bool?) onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    NativeControlRootElement? root;
    for (
      Element? ancestor = context as Element;
      ancestor != null;
      ancestor = ancestor.parent
    ) {
      if (ancestor is NativeControlRootElement) {
        root = ancestor;
        break;
      }
    }
    final host = root?.measurementContext;
    final version = host?.appBarMenuVersion;
    final admittedRuntime =
        host?.platform == 2 ||
        (host?.platform == 1 &&
            ((host?.osMajorVersion ?? 0) > 17 ||
                (host?.osMajorVersion == 17 &&
                    (host?.osMinorVersion ?? 0) >= 4)));
    final hasFlatAppBarMenu =
        admittedRuntime &&
        (version == 2 || version == 3 || version == 4 || version == 5) &&
        host?.appBarButtonHostingVersion == 1;

    if (!hasFlatAppBarMenu) {
      return IconButton(
        tooltip: showCompleted
            ? 'Hide completed tasks'
            : 'Show completed tasks',
        onPressed: enabled ? () => onChanged(!showCompleted) : null,
        icon: const Icon.adaptive(
          material: Icons.more_vert,
          sfSymbol: SFSymbols.ellipsis,
        ),
      );
    }

    return MenuAnchor(
      menuChildren: [
        CheckboxMenuButton(
          value: showCompleted,
          onChanged: enabled ? onChanged : null,
          child: const Text('Show Completed'),
        ),
        const MenuItemButton(onPressed: null, child: Text('Export…')),
      ],
      builder: (context, controller, child) {
        final press = enabled ? controller.open : null;
        const icon = Icon.adaptive(
          material: Icons.more_vert,
          sfSymbol: SFSymbols.ellipsis,
        );
        if (host?.platform == 1) {
          return TextButton.icon(
            onPressed: press,

            icon: icon,
            label: const Text('Task options'),
          );
        }
        return IconButton(
          onPressed: press,
          tooltip: 'Task options',
          icon: icon,
        );
      },
    );
  }
}
