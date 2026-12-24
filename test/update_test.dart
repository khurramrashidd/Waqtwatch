import 'package:flutter_test/flutter_test.dart';
import 'package:waqtwatch/kit/update_rule.dart';

void main() {
  final DateTime day0 = DateTime(2027, 1, 10, 9);
  DateTime after(int days, [int hours = 0]) =>
      day0.add(Duration(days: days, hours: hours));

  test('first sight is always a reminder, never a lock', () {
    final u = updateStep(null, installed: 1, now: day0);
    expect((u.step, u.daysLeft), (UpdateStep.remind, 7));
  });
  test('one reminder a day, then a lock after seven days', () {
    final UpdateMemory m = UpdateMemory(1, day0, day0);
    expect(updateStep(m, installed: 1, now: after(0, 5)).step, UpdateStep.none);
    final next = updateStep(m, installed: 1, now: after(1));
    expect((next.step, next.daysLeft), (UpdateStep.remind, 6));
    expect(
      updateStep(m, installed: 1, now: after(6, 23)).step,
      UpdateStep.remind,
    );
    expect(updateStep(m, installed: 1, now: after(7)).step, UpdateStep.lock);
    expect(updateStep(m, installed: 1, now: after(90)).step, UpdateStep.lock);
  });
  test('the lock still comes on a day that was already reminded', () {
    final UpdateMemory m = UpdateMemory(1, day0, after(7, -1));
    expect(updateStep(m, installed: 1, now: after(7)).step, UpdateStep.lock);
  });
  test('after updating, a later release starts a fresh seven days', () {
    final u = updateStep(UpdateMemory(1, day0), installed: 2, now: after(30));
    expect((u.step, u.daysLeft, u.memory.installed), (UpdateStep.remind, 7, 2));
  });
  test('a clock moved back does not break the count', () {
    final u = updateStep(UpdateMemory(1, after(400)), installed: 1, now: day0);
    expect((u.step, u.daysLeft), (UpdateStep.remind, 7));
  });
  test('memory survives saving, and damaged memory is ignored', () {
    final UpdateMemory m = UpdateMemory.from(
      UpdateMemory(3, day0, after(1)).toJson(),
    )!;
    expect((m.installed, m.firstSeen, m.reminded), (3, day0, after(1)));
    expect(UpdateMemory.from(UpdateMemory(3, day0).toJson())!.reminded, isNull);
    expect(UpdateMemory.from(null), isNull);
    expect(UpdateMemory.from(<Object>['x', 1, 2]), isNull);
  });
}
