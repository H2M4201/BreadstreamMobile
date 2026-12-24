import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../utils/breadstream.dart';
import 'auth.dart';
import 'notify.dart';

/// Shorthands for the app-wide services (the web app's useAPI, useNotify and
/// useAuth hooks).
extension Scope on BuildContext {
  BreadstreamService get api => read<BreadstreamService>();
  Notify get notify => read<Notify>();
  Auth get auth => read<Auth>();
}
