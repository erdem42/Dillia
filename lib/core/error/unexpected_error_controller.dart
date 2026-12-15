import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Beklenmeyen hata olduğunda true olur ve hata ekranı gösterilir.
class UnexpectedErrorController extends Notifier<bool> {
  @override
  bool build() => false;

  void report() => state = true;

  void reset() => state = false;
}

final unexpectedErrorProvider =
    NotifierProvider<UnexpectedErrorController, bool>(
  UnexpectedErrorController.new,
);
