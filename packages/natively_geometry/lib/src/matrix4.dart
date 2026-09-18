import 'dart:math' as math;
import 'dart:typed_data';

import 'offset.dart';

/// A 4x4 column-major transformation matrix.
///
/// Represents affine and projective 2D/3D transformations (translation,
/// rotation, scale, shear) compatible with standard graphics systems
/// (Metal / CoreAnimation CATransform3D, Android RenderNode / Matrix).
class Matrix4 {
  /// Constructs an uninitialized [Matrix4] with zero values.
  Matrix4.zero() : storage = Float64List(16);

  /// Constructs an identity [Matrix4].
  Matrix4.identity() : storage = Float64List(16) {
    storage[0] = 1.0;
    storage[5] = 1.0;
    storage[10] = 1.0;
    storage[15] = 1.0;
  }

  /// Constructs a [Matrix4] from a list of 16 [double] values in column-major order.
  Matrix4.fromList(List<double> values)
    : storage = Float64List.fromList(values) {
    if (values.length != 16) {
      throw ArgumentError.value(
        values.length,
        'values.length',
        'Matrix4 requires exactly 16 values in column-major order.',
      );
    }
  }

  /// Copies an existing [Matrix4].
  Matrix4.copy(Matrix4 other) : storage = Float64List.fromList(other.storage);

  /// Constructs a translation matrix from [x], [y], and [z].
  factory Matrix4.translationValues(double x, double y, double z) {
    final m = Matrix4.identity();
    m.storage[12] = x;
    m.storage[13] = y;
    m.storage[14] = z;
    return m;
  }

  /// Constructs a scaling matrix from [x], [y], and [z].
  factory Matrix4.diagonal3Values(double x, double y, double z) {
    final m = Matrix4.zero();
    m.storage[0] = x;
    m.storage[5] = y;
    m.storage[10] = z;
    m.storage[15] = 1.0;
    return m;
  }

  /// Constructs a rotation matrix around the Z-axis by [radians].
  factory Matrix4.rotationZ(double radians) {
    final m = Matrix4.identity();
    final c = math.cos(radians);
    final s = math.sin(radians);
    m.storage[0] = c;
    m.storage[1] = s;
    m.storage[4] = -s;
    m.storage[5] = c;
    return m;
  }

  /// Constructs a rotation matrix around the X-axis by [radians].
  factory Matrix4.rotationX(double radians) {
    final m = Matrix4.identity();
    final c = math.cos(radians);
    final s = math.sin(radians);
    m.storage[5] = c;
    m.storage[6] = s;
    m.storage[9] = -s;
    m.storage[10] = c;
    return m;
  }

  /// Constructs a rotation matrix around the Y-axis by [radians].
  factory Matrix4.rotationY(double radians) {
    final m = Matrix4.identity();
    final c = math.cos(radians);
    final s = math.sin(radians);
    m.storage[0] = c;
    m.storage[2] = -s;
    m.storage[8] = s;
    m.storage[10] = c;
    return m;
  }

  /// Internal 16-element column-major float64 storage.
  final Float64List storage;

  /// Returns entry at column [col] and row [row] (0-indexed).
  double entry(int row, int col) => storage[col * 4 + row];

  /// Sets entry at column [col] and row [row] (0-indexed).
  void setEntry(int row, int col, double v) {
    storage[col * 4 + row] = v;
  }

  /// Returns true if this matrix is the identity matrix.
  bool isIdentity() {
    return storage[0] == 1.0 &&
        storage[1] == 0.0 &&
        storage[2] == 0.0 &&
        storage[3] == 0.0 &&
        storage[4] == 0.0 &&
        storage[5] == 1.0 &&
        storage[6] == 0.0 &&
        storage[7] == 0.0 &&
        storage[8] == 0.0 &&
        storage[9] == 0.0 &&
        storage[10] == 1.0 &&
        storage[11] == 0.0 &&
        storage[12] == 0.0 &&
        storage[13] == 0.0 &&
        storage[14] == 0.0 &&
        storage[15] == 1.0;
  }

  /// Multiplies this matrix in place by a translation of [x], [y], and [z].
  void translate(double x, [double y = 0.0, double z = 0.0]) {
    final tx = storage[0] * x + storage[4] * y + storage[8] * z + storage[12];
    final ty = storage[1] * x + storage[5] * y + storage[9] * z + storage[13];
    final tz = storage[2] * x + storage[6] * y + storage[10] * z + storage[14];
    final tw = storage[3] * x + storage[7] * y + storage[11] * z + storage[15];
    storage[12] = tx;
    storage[13] = ty;
    storage[14] = tz;
    storage[15] = tw;
  }

  /// Multiplies this matrix in place by scaling factors [x], [y], and [z].
  void scale(double x, [double? y, double? z]) {
    final sy = y ?? x;
    final sz = z ?? 1.0;
    storage[0] *= x;
    storage[1] *= x;
    storage[2] *= x;
    storage[3] *= x;
    storage[4] *= sy;
    storage[5] *= sy;
    storage[6] *= sy;
    storage[7] *= sy;
    storage[8] *= sz;
    storage[9] *= sz;
    storage[10] *= sz;
    storage[11] *= sz;
  }

  /// Multiplies this matrix in place by a rotation around the Z-axis by [radians].
  void rotateZ(double radians) {
    final c = math.cos(radians);
    final s = math.sin(radians);
    final m0 = storage[0];
    final m1 = storage[1];
    final m2 = storage[2];
    final m3 = storage[3];
    final m4 = storage[4];
    final m5 = storage[5];
    final m6 = storage[6];
    final m7 = storage[7];

    storage[0] = m0 * c + m4 * s;
    storage[1] = m1 * c + m5 * s;
    storage[2] = m2 * c + m6 * s;
    storage[3] = m3 * c + m7 * s;
    storage[4] = m0 * -s + m4 * c;
    storage[5] = m1 * -s + m5 * c;
    storage[6] = m2 * -s + m6 * c;
    storage[7] = m3 * -s + m7 * c;
  }

  /// Returns a new [Matrix4] resulting from multiplying `this * arg`.
  Matrix4 multiplied(Matrix4 arg) {
    final result = Matrix4.zero();
    final a = storage;
    final b = arg.storage;
    final r = result.storage;

    for (var i = 0; i < 4; i++) {
      final ai0 = a[i];
      final ai1 = a[i + 4];
      final ai2 = a[i + 8];
      final ai3 = a[i + 12];
      r[i] = ai0 * b[0] + ai1 * b[1] + ai2 * b[2] + ai3 * b[3];
      r[i + 4] = ai0 * b[4] + ai1 * b[5] + ai2 * b[6] + ai3 * b[7];
      r[i + 8] = ai0 * b[8] + ai1 * b[9] + ai2 * b[10] + ai3 * b[11];
      r[i + 12] = ai0 * b[12] + ai1 * b[13] + ai2 * b[14] + ai3 * b[15];
    }
    return result;
  }

  /// Matrix multiplication operator.
  Matrix4 operator *(Matrix4 other) => multiplied(other);

  /// Transforms an 2D [point] using this matrix, assuming z=0 and w=1.
  Offset map(Offset point) {
    final x = point.dx;
    final y = point.dy;
    final rx = storage[0] * x + storage[4] * y + storage[12];
    final ry = storage[1] * x + storage[5] * y + storage[13];
    final rw = storage[3] * x + storage[7] * y + storage[15];
    if (rw != 1.0 && rw != 0.0) {
      return Offset(rx / rw, ry / rw);
    }
    return Offset(rx, ry);
  }

  /// Serializes matrix storage as a comma-separated 16-element string for wire transport.
  String toWireString() => storage.join(',');

  /// Returns a clone of this matrix.
  Matrix4 clone() => Matrix4.copy(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other is! Matrix4) {
      return false;
    }
    for (var i = 0; i < 16; i++) {
      if (storage[i] != other.storage[i]) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(storage);

  @override
  String toString() {
    return '[${storage[0]}, ${storage[4]}, ${storage[8]}, ${storage[12]}]\n'
        '[${storage[1]}, ${storage[5]}, ${storage[9]}, ${storage[13]}]\n'
        '[${storage[2]}, ${storage[6]}, ${storage[10]}, ${storage[14]}]\n'
        '[${storage[3]}, ${storage[7]}, ${storage[11]}, ${storage[15]}]';
  }
}
