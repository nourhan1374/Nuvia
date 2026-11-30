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
}
