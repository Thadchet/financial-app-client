import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Injectable "now" so date-dependent UI (cycle, "วันนี้") is testable.
final clockProvider = Provider<DateTime Function()>((_) => DateTime.now);
