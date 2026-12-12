import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: TaskListPage()));
}

class TaskListPage extends StatelessWidget {
  const TaskListPage({super.key});

  static const _tasks = ['Plan the trip', 'Book a train', 'Pack a bag'];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppBar(title: Text('Tasks')),

      body: ListView.builder(
        itemCount: _tasks.length,
        padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 20, 24),
        itemBuilder: (context, index) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),

            child: Row(
              children: [
                Text('${index + 1}.'),

                const SizedBox(width: 12),

                Expanded(child: Text(_tasks[index])),
              ],
            ),
          );
        },
      ),
    );
  }
}
