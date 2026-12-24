import 'package:flutter_test/flutter_test.dart';
import 'package:parable_bloom/core/constants/animation_timing.dart';

void main() {
  test("opening drops land during framing even with the longest flight", () {
    final preview = AnimationTiming.celebrationPreview.inMilliseconds / 1000;
    const span = AnimationTiming.celebrationSpanSeconds;
    const flight = AnimationTiming.fireworkTravelBaseSeconds +
        AnimationTiming.fireworkTravelSpanSeconds;
    expect(AnimationTiming.fireworkLaunchSeconds(0, 8, span), isZero);
    final fourth = AnimationTiming.fireworkLaunchSeconds(3, 8, span);
    expect(
        fourth + flight, lessThan(AnimationTiming.levelCompleteCameraSeconds));
    expect(fourth + flight, lessThan(preview));
    final last = AnimationTiming.fireworkLaunchSeconds(7, 8, span);
    expect(last, lessThan(preview));
  });

  test('the win-card hold covers pond ripples and fireworks', () {
    final holdMs = AnimationTiming.levelCompleteReadHold.inMilliseconds;
    expect(
      holdMs,
      greaterThanOrEqualTo(
        (AnimationTiming.pondRippleSeconds * 1000).round(),
      ),
    );
    expect(
      holdMs,
      greaterThanOrEqualTo(
        (AnimationTiming.fireworksLifetimeSeconds * 1000).round(),
      ),
    );
    expect(
      AnimationTiming.vineLastCruiseSecondsPerCell,
      greaterThan(AnimationTiming.vineCruiseSecondsPerCell),
    );
    expect(AnimationTiming.vineClearCapSeconds, greaterThan(1));
  });
}
