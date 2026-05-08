import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

class WhisperDownloadProgress {
  const WhisperDownloadProgress({
    required this.fileIndex,
    required this.fileCount,
    required this.fileFraction,
  });

  final int fileIndex;
  final int fileCount;
  final double fileFraction;

  double get overallFraction => (fileIndex + fileFraction) / fileCount;
}

/// Downloads the three sherpa-onnx whisper-tiny.en files (~40 MB total).
///
/// Files: encoder.int8.onnx, decoder.int8.onnx, tokens.txt
class WhisperDownloaderService {
  WhisperDownloaderService({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;

  static const _hfBase =
      'https://huggingface.co/csukuangfj/sherpa-onnx-whisper-tiny.en/resolve/main';

  static const _fileNames = [
    'tiny.en-encoder.int8.onnx',
    'tiny.en-decoder.int8.onnx',
    'tiny.en-tokens.txt',
  ];

  Future<String> modelDir() async {
    final base = await getApplicationSupportDirectory();
    return '${base.path}/whisper-tiny-en';
  }

  Future<String> encoderPath() async => '${await modelDir()}/${_fileNames[0]}';
  Future<String> decoderPath() async => '${await modelDir()}/${_fileNames[1]}';
  Future<String> tokensPath() async => '${await modelDir()}/${_fileNames[2]}';

  Future<bool> isDownloaded() async {
    final dir = await modelDir();
    for (final name in _fileNames) {
      if (!await File('$dir/$name').exists()) return false;
    }
    return true;
  }

  Future<void> delete() async {
    final dir = Directory(await modelDir());
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  Stream<WhisperDownloadProgress> download({CancelToken? cancelToken}) async* {
    final dir = await modelDir();
    await Directory(dir).create(recursive: true);

    for (int i = 0; i < _fileNames.length; i++) {
      final name = _fileNames[i];
      final dest = '$dir/$name';

      if (await File(dest).exists()) {
        yield WhisperDownloadProgress(
            fileIndex: i, fileCount: _fileNames.length, fileFraction: 1.0);
        continue;
      }

      final part = '$dest.part';
      final controller = StreamController<double>();

      unawaited(() async {
        try {
          await _dio.download(
            '$_hfBase/$name',
            part,
            cancelToken: cancelToken,
            onReceiveProgress: (received, total) {
              if (total > 0 && !controller.isClosed) {
                controller.add(received / total);
              }
            },
            options: Options(
              followRedirects: true,
              receiveTimeout: const Duration(minutes: 10),
            ),
          );
          await File(part).rename(dest);
        } catch (e, s) {
          if (!controller.isClosed) controller.addError(e, s);
        } finally {
          if (!controller.isClosed) await controller.close();
        }
      }());

      await for (final fraction in controller.stream) {
        yield WhisperDownloadProgress(
            fileIndex: i, fileCount: _fileNames.length, fileFraction: fraction);
      }
    }
  }
}
