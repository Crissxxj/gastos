import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/core/cloud_async.dart';

void main() {
  test('un silencio después del primer dato no genera error', () async {
    final source = StreamController<int>();
    final events = <int>[];
    final errors = <Object>[];

    final subscription = withInitialTimeout(
      source.stream,
      timeout: const Duration(milliseconds: 50),
    ).listen(events.add, onError: errors.add);

    source.add(1);
    await Future<void>.delayed(const Duration(milliseconds: 120));

    expect(events, [1]);
    expect(errors, isEmpty);

    await subscription.cancel();
    await source.close();
  });

  test('avisa si el primer dato no llega, y se recupera después', () async {
    final source = StreamController<int>();
    final events = <int>[];
    final errors = <Object>[];

    final subscription = withInitialTimeout(
      source.stream,
      timeout: const Duration(milliseconds: 50),
    ).listen(events.add, onError: errors.add);

    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(errors, hasLength(1));
    expect(errors.single, isA<TimeoutException>());

    // Si el dato llega más tarde, la pantalla se recupera sola.
    source.add(7);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(events, [7]);

    await subscription.cancel();
    await source.close();
  });
}
