import 'dart:math';

import 'package:hooks_riverpod/hooks_riverpod.dart';

/// 乱数（「今日の1冊」に使う。テストでは種を決めたものに差し替える）
final randomProvider = Provider<Random>((ref) => Random());
