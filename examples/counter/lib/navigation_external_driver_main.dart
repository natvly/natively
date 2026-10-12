import 'package:external_router_driver/external_router_driver.dart';
import 'package:natively/natively.dart';

void main() {
  runApp(NativeApp.router(router: ExternalRouterDriver()));
}
