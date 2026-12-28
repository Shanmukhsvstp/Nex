import 'dart:math';
import 'dart:typed_data';

final threshold = double.parse(
  const String.fromEnvironment('NEX_VOICE_THRESHOLD', defaultValue: '0.450'),
);
const enrollmentCount = 5;
const dimension = 256;

enum Speaker { owner, unverified }

typedef Verification = ({Speaker speaker, double similarity, Duration latency});
typedef Sample = ({Float32List embedding, Duration latency});

Float32List normalize(List<double> values) {
  if (values.length != dimension) {
    throw const FormatException('Invalid speaker dimension');
  }
  final norm = sqrt(values.fold<double>(0, (sum, x) => sum + x * x));
  if (!norm.isFinite || norm == 0) {
    throw const FormatException('Invalid embedding');
  }
  return Float32List.fromList([for (final v in values) v / norm]);
}

Float32List centroid(List<Float32List> samples) {
  if (samples.length != enrollmentCount) {
    throw ArgumentError('Five samples required');
  }
  final mean = Float64List(dimension);
  for (final sample in samples) {
    final unit = normalize(sample);
    for (int i = 0; i < dimension; i++) {
      mean[i] += unit[i] / enrollmentCount;
    }
  }
  return normalize(mean);
}

Verification compare(Sample incoming, Float32List profile, {double? cutoff}) {
  cutoff ??= threshold;
  if (!cutoff.isFinite || cutoff.abs() > 1) throw ArgumentError.value(cutoff);
  final a = normalize(incoming.embedding), b = normalize(profile);
  double dot = 0, aa = 0, bb = 0;
  for (int i = 0; i < dimension; i++) {
    dot += a[i] * b[i];
    aa += a[i] * a[i];
    bb += b[i] * b[i];
  }
  final similarity = dot / sqrt(aa * bb);
  return (
    speaker: similarity >= cutoff ? Speaker.owner : Speaker.unverified,
    similarity: similarity,
    latency: incoming.latency,
  );
}
