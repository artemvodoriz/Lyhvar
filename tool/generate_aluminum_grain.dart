// One-off generator for the anodized aluminum grain texture used as the app background.
//
// Usage (from the project root):
//   dart run tool/generate_aluminum_grain.dart
//
// Output: assets/textures/aluminum_grain.png
//
// The texture is a seamless (tileable), isotropic grain encoded as an 8-bit
// Gray+Alpha PNG:
//   * gray = 255, alpha = strength  -> lightening grain (highlight speck)
//   * gray = 0,   alpha = strength  -> darkening grain (shadow speck)
// This lets the same tile both lighten and darken any base color underneath,
// while the final intensity and tint are controlled at runtime by the widget.

import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

const int _size = 256;
const int _seed = 20261023;

/// Overall amplitude of the grain before encoding into alpha (0..1).
const double _amplitude = 0.34;

/// Mix weights of the two grain octaves.
const double _fineWeight = 0.65;
const double _softWeight = 0.55;

/// Probability and strength of sparse metallic flecks.
const double _fleckProbability = 0.0035;
const double _fleckStrength = 2.6;

void main() {
  final rnd = Random(_seed);

  // Approximately normal-distributed sample with unit standard deviation
  // (Irwin-Hall approximation using 4 uniforms).
  double gauss() {
    final sum = rnd.nextDouble() + rnd.nextDouble() + rnd.nextDouble() + rnd.nextDouble();
    return (sum - 2.0) / 0.57735;
  }

  final count = _size * _size;

  // Octave 1: per-pixel fine grain.
  final fine = Float64List(count);
  for (var i = 0; i < count; i++) {
    fine[i] = gauss();
  }

  // Octave 2: soft clustered grain (sandblasted look) via toroidal 3x3 binomial blur,
  // so the result stays perfectly seamless when tiled.
  final raw = Float64List(count);
  for (var i = 0; i < count; i++) {
    raw[i] = gauss();
  }
  final soft = _normalize(_wrapBlur3x3(raw));

  // Combine octaves and renormalize to unit deviation.
  final field = Float64List(count);
  for (var i = 0; i < count; i++) {
    field[i] = fine[i] * _fineWeight + soft[i] * _softWeight;
  }
  final grain = _normalize(field);

  // Sparse bright metallic flecks typical of anodized aluminum.
  for (var i = 0; i < count; i++) {
    if (rnd.nextDouble() < _fleckProbability) {
      grain[i] = grain[i].abs() + _fleckStrength;
    }
  }

  // Encode as Gray+Alpha scanlines (filter byte 0 per row).
  final rowBytes = 1 + _size * 2;
  final pixels = Uint8List(rowBytes * _size);
  for (var y = 0; y < _size; y++) {
    final rowStart = y * rowBytes;
    pixels[rowStart] = 0; // No PNG filter.
    for (var x = 0; x < _size; x++) {
      final v = (grain[y * _size + x] * _amplitude).clamp(-1.0, 1.0);
      final o = rowStart + 1 + x * 2;
      pixels[o] = v >= 0 ? 255 : 0;
      pixels[o + 1] = (v.abs() * 255).round();
    }
  }

  final png = _encodePng(_size, _size, pixels);
  final file = File('assets/textures/aluminum_grain.png');
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(png);
  stdout.writeln('Wrote ${file.path} (${png.length} bytes, ${_size}x$_size)');
}

/// Toroidal (wrap-around) 3x3 binomial blur: kernel [1 2 1] x [1 2 1] / 16.
Float64List _wrapBlur3x3(Float64List src) {
  const k = [1.0, 2.0, 1.0];
  final horizontal = Float64List(src.length);
  for (var y = 0; y < _size; y++) {
    for (var x = 0; x < _size; x++) {
      var acc = 0.0;
      for (var d = -1; d <= 1; d++) {
        acc += src[y * _size + (x + d) % _size] * k[d + 1];
      }
      horizontal[y * _size + x] = acc / 4.0;
    }
  }
  final out = Float64List(src.length);
  for (var y = 0; y < _size; y++) {
    for (var x = 0; x < _size; x++) {
      var acc = 0.0;
      for (var d = -1; d <= 1; d++) {
        acc += horizontal[((y + d) % _size) * _size + x] * k[d + 1];
      }
      out[y * _size + x] = acc / 4.0;
    }
  }
  return out;
}

/// Shifts the field to zero mean and scales it to unit standard deviation.
Float64List _normalize(Float64List src) {
  var mean = 0.0;
  for (final v in src) {
    mean += v;
  }
  mean /= src.length;
  var variance = 0.0;
  for (final v in src) {
    variance += (v - mean) * (v - mean);
  }
  final std = sqrt(variance / src.length);
  final out = Float64List(src.length);
  for (var i = 0; i < src.length; i++) {
    out[i] = (src[i] - mean) / std;
  }
  return out;
}

/// Minimal PNG encoder for 8-bit Gray+Alpha (color type 4) images.
Uint8List _encodePng(int width, int height, Uint8List scanlines) {
  final out = BytesBuilder();
  out.add(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);

  final ihdr = ByteData(13)
    ..setUint32(0, width)
    ..setUint32(4, height)
    ..setUint8(8, 8) // Bit depth.
    ..setUint8(9, 4) // Color type: grayscale with alpha.
    ..setUint8(10, 0) // Compression.
    ..setUint8(11, 0) // Filter.
    ..setUint8(12, 0); // Interlace.
  _writeChunk(out, 'IHDR', ihdr.buffer.asUint8List());
  _writeChunk(out, 'IDAT', Uint8List.fromList(ZLibCodec(level: 9).encode(scanlines)));
  _writeChunk(out, 'IEND', Uint8List(0));
  return out.toBytes();
}

void _writeChunk(BytesBuilder out, String type, Uint8List data) {
  final typeBytes = Uint8List.fromList(type.codeUnits);
  final length = ByteData(4)..setUint32(0, data.length);
  out.add(length.buffer.asUint8List());
  out.add(typeBytes);
  out.add(data);
  final crc = ByteData(4)..setUint32(0, _crc32([...typeBytes, ...data]));
  out.add(crc.buffer.asUint8List());
}

final List<int> _crcTable = List<int>.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
  }
  return c;
});

int _crc32(List<int> bytes) {
  var crc = 0xFFFFFFFF;
  for (final b in bytes) {
    crc = _crcTable[(crc ^ b) & 0xFF] ^ (crc >> 8);
  }
  return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
}
