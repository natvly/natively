import 'dart:math' as math;

import 'package:natively/natively.dart';

/// Representative Phase 11 acceptance surface exercising SingleChildScrollView,
/// ListView.builder, and GridView.builder with native interaction.
class ScrollAcceptanceSurface extends StatefulWidget {
  const ScrollAcceptanceSurface({super.key});

  @override
  State<ScrollAcceptanceSurface> createState() =>
      _ScrollAcceptanceSurfaceState();
}

class _ScrollAcceptanceSurfaceState extends State<ScrollAcceptanceSurface> {
  final ScrollController _scrollController = ScrollController();
  final ScrollController _listController = ScrollController();
  final ScrollController _gridController = ScrollController();

  int _mode =
      0; // 0: SingleChildScrollView, 1: ListView.builder, 2: GridView.builder
  int _count = 0;

  @override
  void dispose() {
    _scrollController.dispose();
    _listController.dispose();
    _gridController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          // Navigation bar to switch between scroll modes
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 36,
                    child: TextButton(
                      child: Text(_mode == 0 ? '• Single' : 'Single'),
                      onPressed: () => setState(() => _mode = 0),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 36,
                    child: TextButton(
                      child: Text(_mode == 1 ? '• ListView' : 'ListView'),
                      onPressed: () => setState(() => _mode = 1),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 36,
                    child: TextButton(
                      child: Text(_mode == 2 ? '• GridView' : 'GridView'),
                      onPressed: () => setState(() => _mode = 2),
                    ),
                  ),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('Tapped count: $_count'),
          ),

          Expanded(child: _buildSurfaceContent()),
        ],
      ),
    );
  }

  Widget _buildSurfaceContent() {
    switch (_mode) {
      case 0:
        return _buildSingleChild();
      case 1:
        return _buildListView();
      case 2:
        return _buildGridView();
      default:
        return const SizedBox();
    }
  }

  Widget _buildSingleChild() {
    // Expanded only tightens the Column main axis. Give the single-child
    // viewport an explicit infinite cross-axis request so the acceptance
    // surface exercises a full-width scroll viewport instead of shrink-wrapping
    // to its widest descendant under loose horizontal constraints.
    return SizedBox(
      width: double.infinity,
      child: Scrollbar(
        child: SingleChildScrollView(
          controller: _scrollController,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          child: Column(
            children: [
              const Text('SingleChildScrollView Header'),
              const SizedBox(height: 16),
              SizedBox(
                width: 200,
                height: 50,
                child: TextButton(
                  child: const Text('Animate to Bottom'),
                  onPressed: () async {
                    if (_scrollController.hasClients) {
                      await _scrollController.animateTo(
                        _scrollController.position.maxScrollExtent,
                        duration: const Duration(milliseconds: 900),
                        curve: Curves.easeInOut,
                      );
                    }
                  },
                ),
              ),
              const SizedBox(height: 200),
              SizedBox(
                width: 200,
                height: 50,
                child: TextButton(
                  child: const Text('Increment'),
                  onPressed: () => setState(() => _count++),
                ),
              ),
              const SizedBox(height: 500),
              const Text('Midpoint Content'),
              const SizedBox(height: 500),
              SizedBox(
                width: 200,
                height: 50,
                child: TextButton(
                  child: const Text('Jump to Top'),
                  onPressed: () => _scrollController.jumpTo(0),
                ),
              ),
              const SizedBox(height: 200),
              const Text('SingleChildScrollView Footer'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildListView() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 36,
                  child: TextButton(
                    child: const Text('Jump to 5,000'),
                    onPressed: () => _listController.jumpTo(5000 * 64.0),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: 36,
                  child: TextButton(
                    child: const Text('Jump to Top'),
                    onPressed: () => _listController.jumpTo(0.0),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Scrollbar(
            child: ListView.separated(
              controller: _listController,
              itemCount: 10000,
              // itemExtent: 64.0,
              cacheExtent: 250.0,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),

              separatorBuilder: (context, index) {
                return const SizedBox(height: 20);
              },

              itemBuilder: (context, index) {
                return SizedBox(
                  key: ValueKey('list_item_$index'),
                  height: 64.0,
                  child: Container(
                    padding: const .symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: Color(
                        0xFF000000 | math.Random(index).nextInt(0x01000000),
                      ),
                      borderRadius: const .all(.circular(10)),
                    ),
                    child: Row(
                      children: [
                        Text('Item #$index'),
                        const Expanded(child: SizedBox()),
                        SizedBox(
                          width: 72,
                          height: 36,
                          child: TextButton(
                            child: const Text('Tap'),
                            onPressed: () => setState(() => _count++),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGridView() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 36,
                  child: TextButton(
                    child: const Text('Jump to 500'),
                    onPressed: () => _gridController.jumpTo(250 * 120.0),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: 36,
                  child: TextButton(
                    child: const Text('Jump to Top'),
                    onPressed: () => _gridController.jumpTo(0.0),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Scrollbar(
            child: GridView.builder(
              controller: _gridController,
              itemCount: 1000,
              cacheExtent: 250.0,
              padding: const EdgeInsets.all(12),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 1.4,
              ),
              itemBuilder: (context, index) {
                return SizedBox(
                  key: ValueKey('grid_tile_$index'),
                  child: Column(
                    children: [
                      Text('Tile #$index'),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: 96,
                        height: 32,
                        child: TextButton(
                          child: Text('Tap $index'),
                          onPressed: () => setState(() => _count++),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
