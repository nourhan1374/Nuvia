import 'package:flutter_test/flutter_test.dart';
import 'package:nuvia/core/api/mock_repository.dart';
import 'package:nuvia/core/api/mock_sensor_service.dart';
import 'package:nuvia/core/models/sensor_packet.dart';

void main() {
  test('mock history produces 30 valid nights', () {
    final nights = MockRepository.nights(30);
    expect(nights.length, 30);
    for (final n in nights) {
      expect(n.score, inInclusiveRange(0, 100));
      expect(n.temperature.length, n.heartRate.length);
    }
  });

  test('mock packets carry one load value per FSR zone', () async {
    final window = await MockSensorService().watchPackets().first;
    expect(window, isNotEmpty);
    expect(window.last.fsrKg.length, kFsrZones.length);
  });

  test('raw ADXL355 stream starts with a full window', () async {
    final samples = await MockSensorService().watchAccel().first;
    expect(samples.length, 200);
  });

  test('body pressure: kg load on the FSRs is shown in mmHg', () {
    // 1 kg on one zone of 0.075 m²: 9.80665 N / 0.075 m² = 130.8 Pa = 0.98 mmHg
    expect(loadKgToMmHg(1), closeTo(0.981, 0.001));
    // 55 kg spread over 4 zones -> about 13.5 mmHg average
    expect(totalLoadToMmHg(55), closeTo(13.48, 0.01));
    expect(totalLoadToMmHg(0), 0);
  });

  test('live packets carry a body pressure in a sensible range', () async {
    final p = (await MockSensorService().watchPackets().first).last;
    expect(p.fsrMmHg.length, kFsrZones.length);
    expect(p.bodyPressure, inInclusiveRange(5, 30));
    expect(p.peakPressure, greaterThanOrEqualTo(p.bodyPressure));
  });
}
