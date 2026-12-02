import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rive/rive.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the bundled painter responds to the six login inputs', (
    _,
  ) async {
    await RiveFile.initialize();
    final bytes = await rootBundle.load('assets/nocturna-painter.riv');
    final board = RiveFile.import(bytes).mainArtboard.instance();
    final machine = StateMachineController.fromArtboard(
      board,
      'Login Machine',
    )!;
    board.addController(machine);
    final events = <String>[];
    machine.addEventListener((event) => events.add(event.name));
    void advance(int frames) {
      for (var frame = 0; frame < frames; frame++) {
        board.advance(1 / 60);
      }
    }

    Shape shape(String name) => board.component<Shape>(name)!;
    advance(2);
    final gaze = shape('Catchlight');
    machine.getBoolInput('isChecking')!.change(true);
    machine.getNumberInput('numLook')!.change(0);
    advance(18);
    final left = gaze.worldTransform[4];
    machine.getNumberInput('numLook')!.change(100);
    advance(18);
    expect(gaze.worldTransform[4], greaterThan(left + 8));
    machine.getBoolInput('isChecking')!.change(false);

    final hand = shape('Crease of thumb');
    final rest = hand.worldTransform[5];
    final privacy = machine.getBoolInput('isHandsUp')!;
    privacy.change(true);
    advance(8);
    expect(hand.worldTransform[5], inExclusiveRange(rest - 80, rest));
    privacy.change(false);
    advance(5);
    privacy.change(true);
    advance(35);
    expect(hand.worldTransform[5], lessThan(rest - 75));
    final ferrule = shape('Metal bands');
    for (final tool in [ferrule, shape('Palette grain')]) {
      expect(tool.renderOpacity, closeTo(0, 0.01));
    }
    privacy.change(false);
    advance(40);
    expect(hand.worldTransform[5], closeTo(rest, 3));
    expect(ferrule.renderOpacity, closeTo(1, 0.01));

    final brushX = ferrule.worldTransform[4];
    machine.getBoolInput('isSubmitting')!.change(true);
    advance(19);
    expect((ferrule.worldTransform[4] - brushX).abs(), greaterThan(4));
    machine.getBoolInput('isSubmitting')!.change(false);

    final lip = shape('Lip line');
    machine.getTriggerInput('trigFail')!.fire();
    advance(10);
    expect(lip.worldTransform[3], lessThan(0.8));
    advance(40);
    expect(events, isEmpty);
    machine.getTriggerInput('trigSuccess')!.fire();
    advance(14);
    expect(lip.worldTransform[3], greaterThan(1.2));
    advance(55);
    expect(events, ['loginSuccessComplete']);
  });
}
