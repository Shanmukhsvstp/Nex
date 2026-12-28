import 'dart:math';
import 'dart:typed_data';
import 'package:fftea/fftea.dart';

const sampleRate = 16000;
const bins = 80;
const _size = 400, _hop = 160, _fftSize = 512;

double _mel(double hz) => 1127 * log(1 + hz / 700);

class FilterBank {
  final _fft = FFT(_fftSize);
  final _window = List.generate(
    _size,
    (i) => 0.54 - 0.46 * cos(2 * pi * i / (_size - 1)),
  );
  final _filters = List.generate(bins, (m) {
    final low = _mel(20), step = (_mel(8000) - low) / (bins + 1);
    final weights = <(int, double)>[];
    for (int k = 1; k < _fftSize ~/ 2; k++) {
      final distance =
          ((_mel(k * sampleRate / _fftSize) - low) / step - (m + 1)).abs();
      if (distance < 1) weights.add((k, 1 - distance));
    }
    return weights;
  });

  // Input is normalized PCM. Reject short, quiet or stationary signals before
  // inference. This is an activity gate, not a second speaker classifier.
  Float32List? extract(Float32List pcm) {
    if (pcm.length < sampleRate) return null;
    final frames = 1 + (pcm.length - _size) ~/ _hop;
    final output = Float32List(frames * bins);
    final sums = Float64List(bins), frame = Float64List(_fftSize);
    final power = Float64List(_fftSize ~/ 2);
    int active = 0;
    double maxEnergy = 0, minEnergy = double.infinity;
    for (int t = 0; t < frames; t++) {
      double mean = 0;
      for (int i = 0; i < _size; i++) {
        mean += frame[i] = pcm[t * _hop + i] * 32768;
      }
      mean /= _size;
      double energy = 0, previous = frame[0] - mean;
      int crossings = 0;
      for (int i = 0; i < _size; i++) {
        final value = frame[i] - mean;
        energy += value * value;
        if (previous * value < 0) crossings++;
        frame[i] = (value - 0.97 * previous) * _window[i];
        previous = value;
      }
      if (energy > _size * 64 * 64 && crossings >= 2 && crossings < 130) {
        active++;
        maxEnergy = max(maxEnergy, energy);
        minEnergy = min(minEnergy, energy);
      }
      final spectrum = _fft.realFft(frame);
      for (int k = 0; k < power.length; k++) {
        final z = spectrum[k];
        power[k] = z.x * z.x + z.y * z.y;
      }
      for (int m = 0; m < bins; m++) {
        double sum = 0;
        for (final (k, w) in _filters[m]) {
          sum += power[k] * w;
        }
        final feature = log(max(sum, 1.1920928955078125e-7));
        output[t * bins + m] = feature;
        sums[m] += feature;
      }
    }
    // At least one second of speech-like frames with changing energy.
    if (active < 100 || maxEnergy < 2 * minEnergy) return null;
    for (int i = 0; i < output.length; i++) {
      output[i] -= sums[i % bins] / frames;
    }
    return output;
  }
}
