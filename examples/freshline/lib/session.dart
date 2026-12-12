import 'package:natively/natively.dart';

enum Workspace { newBusiness, activeBusiness }

enum ShipmentStatus { booked, delivered }

const supplierName = 'Adeyemi Family Farms';
const shipmentId = 'SHP-0918';
const shipmentTotal = '₦214,600';

class DemoSession extends ChangeNotifier {
  DemoSession(this.workspace)
    : _payoutAdded = workspace == Workspace.activeBusiness,
      _followsProducers = workspace == Workspace.activeBusiness;

  final Workspace workspace;

  bool _payoutAdded;
  bool _followsProducers;
  ShipmentStatus? _shipment;

  bool get payoutAdded => _payoutAdded;
  bool get followsProducers => _followsProducers;
  ShipmentStatus? get shipment => _shipment;

  bool get hasPipeline =>
      workspace == Workspace.activeBusiness || shipment != null;

  void addPayout() {
    if (payoutAdded) return;
    _payoutAdded = true;
    notifyListeners();
  }

  void followProducers() {
    if (followsProducers) return;
    _followsProducers = true;
    notifyListeners();
  }

  bool book() {
    if (shipment != null) return false;
    _shipment = ShipmentStatus.booked;
    notifyListeners();
    return true;
  }

  void confirmDelivery() {
    if (shipment != ShipmentStatus.booked) return;
    _shipment = ShipmentStatus.delivered;
    notifyListeners();
  }
}

/// The in-memory account controls admission independently of demo data changes.
class WorkspaceAccess {
  WorkspaceAccess([this._session]);

  DemoSession? _session;

  DemoSession? get session => _session;

  Future<void> signIn(BuildContext context, Workspace workspace) async {
    if (_session != null) return;
    final next = DemoSession(workspace);
    _session = next;
    try {
      await Navigator.goPath(context, '/workspace');
    } catch (_) {
      _session = null;
      next.dispose();
      rethrow;
    }
  }

  Future<void> signOut(BuildContext context) async {
    final previous = _session;
    if (previous == null) return;
    _session = null;
    try {
      await Navigator.goPath(context, '/');
    } catch (_) {
      _session = previous;
      rethrow;
    }
    previous.dispose();
  }
}

/// A retained route captures its admitted session. During sign-out, existing
/// pages can finish native departure without reading a new account's data.
class WorkspacePage extends StatefulWidget {
  const WorkspacePage(this.access, {super.key, required this.builder});

  final WorkspaceAccess access;
  final Widget Function(DemoSession session) builder;

  @override
  State<WorkspacePage> createState() => _WorkspacePageState();
}

class _WorkspacePageState extends State<WorkspacePage> {
  late final _session = widget.access.session;

  @override
  Widget build(BuildContext context) {
    final session = _session;
    return session == null ? const Scaffold() : widget.builder(session);
  }
}
