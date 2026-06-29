import 'dart:convert';
import 'package:dio/dio.dart';

const kImageGenModels = [
  ('black-forest-labs/FLUX.1-schnell', 'FLUX.1 Schnell (fast, free)'),
  ('black-forest-labs/FLUX.1-dev', 'FLUX.1 Dev (quality)'),
  ('stabilityai/stable-diffusion-3-5-large', 'SD 3.5 Large'),
  ('Kwai-Kolors/Kolors', 'Kolors'),
];

class ImageGenService {
  ImageGenService({required String apiKey})
      : _dio = Dio(BaseOptions(
          baseUrl: 'https://api.siliconflow.cn/v1',
          headers: {
            'Authorization': 'Bearer $apiKey',
            'Content-Type': 'application/json',
          },
          receiveTimeout: const Duration(seconds: 120),
        ));

  final Dio _dio;

  Future<String> generate(String prompt,
      {String model = 'black-forest-labs/flux-schnell'}) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/images/generations',
      data: jsonEncode({
        'model': model,
        'prompt': prompt,
        'n': 1,
      }),
    );
    final data = response.data?['data'] as List<dynamic>?;
    if (data == null || data.isEmpty) throw Exception('No image returned');
    final item = data.first as Map<String, dynamic>;
    final url = item['url'] as String?;
    if (url != null) return url;
    final b64 = item['b64_json'] as String?;
    if (b64 != null) return 'data:image/png;base64,$b64';
    throw Exception('No image URL in response');
  }
}
