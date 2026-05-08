import 'dart:io';
import 'dart:typed_data';

import 'package:sherpa_onnx/sherpa_onnx.dart';

import 'whisper_downloader_service.dart';

class LocalTranscriptionService {
  LocalTranscriptionService({required this.downloader});

  final WhisperDownloaderService downloader;
  OfflineRecognizer? _recognizer;

  Future<OfflineRecognizer> _ensureRecognizer() async {
    if (_recognizer != null) return _recognizer!;

    final encoder = await downloader.encoderPath();
    final decoder = await downloader.decoderPath();
    final tokens = await downloader.tokensPath();

    final config = OfflineRecognizerConfig(
      model: OfflineModelConfig(
        whisper: OfflineWhisperModelConfig(
          encoder: encoder,
          decoder: decoder,
          language: 'en',
          task: 'transcribe',
        ),
        tokens: tokens,
        numThreads: 2,
      ),
    );

    _recognizer = OfflineRecognizer(config);
    return _recognizer!;
  }

  Future<String> transcribe(String audioPath) async {
    if (!await downloader.isDownloaded()) {
      throw Exception('Whisper model not downloaded. Go to Settings → Download Whisper Model.');
    }

    final recognizer = await _ensureRecognizer();
    final bytes = await File(audioPath).readAsBytes();
    final samples = _decodeWav(bytes);

    final stream = recognizer.createStream();
    stream.acceptWaveform(samples: samples, sampleRate: 16000);
    recognizer.decode(stream);
    final result = recognizer.getResult(stream);
    stream.free();

    return result.text.trim();
  }

  void dispose() {
    _recognizer?.free();
    _recognizer = null;
  }

  // Scans for the 'data' chunk rather than assuming a fixed 44-byte offset,
  // since some recorders insert extra chunks (e.g. LIST).
  static Float32List _decodeWav(Uint8List bytes) {
    int dataOffset = 44;
    for (int i = 12; i < bytes.length - 8; i++) {
      if (bytes[i] == 0x64 &&
          bytes[i + 1] == 0x61 &&
          bytes[i + 2] == 0x74 &&
          bytes[i + 3] == 0x61) {
        dataOffset = i + 8;
        break;
      }
    }
    final numSamples = (bytes.length - dataOffset) ~/ 2;
    final samples = Float32List(numSamples);
    final view = ByteData.sublistView(bytes, dataOffset);
    for (int i = 0; i < numSamples; i++) {
      samples[i] = view.getInt16(i * 2, Endian.little) / 32768.0;
    }
    return samples;
  }
}
