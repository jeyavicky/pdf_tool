// lib/core/services/convert_service.dart
import 'dart:convert';
import 'dart:async';
import 'package:http/http.dart' as http;
import 'file_service.dart';

// TODO: Replace with your actual CloudConvert API Key.
// IMPORTANT: rotate/regenerate your key in the CloudConvert dashboard if
// it was ever pasted anywhere outside your own project (chat, forum,
// screenshot, etc) - treat it like a password.
const String _apiKey = 'eyJ0eXAiOiJKV1QiLCJhbGciOiJSUzI1NiJ9.eyJhdWQiOiIxIiwianRpIjoiM2IzOTgyODBmMzQ1ZTkyMjEwNTViM2NlZWY3YjE0MWFmYjJlOTcwZDg2NzNjNjMwMTg1YjA0ZDZkZGJiODQ1ODA2NTA5YzgzM2Y2ZWJhNDciLCJpYXQiOjE3ODM0OTk1NDguMzMwMjEzLCJuYmYiOjE3ODM0OTk1NDguMzMwMjE0LCJleHAiOjQ5MzkxNzMxNDguMzI1NTg2LCJzdWIiOiI3NjIzNTk4MiIsInNjb3BlcyI6WyJ0YXNrLnJlYWQiLCJ0YXNrLndyaXRlIiwidXNlci5yZWFkIl19.lnBKTekcBzElbnAn6cbs1NkdqJ6VBtbDRW-a2m1IEB437U-Seo2Lmx59ZrDbrkOZD2dQUNRxk8oCVxTRuqv7Y4zO7xpcJGTnMDbwvlSAoayzXtPI-qR14d2W9cCeTHnR2DeCwvaQJMGa9Vu0dqikfe71eEm4IHHXRaaFcnnTbUGEZ7nNkdcfiyfcLPUSF9FMc3nHZZI1mOqO2CBS5bHCYLrweFkf-OIPDLrB1KJF80VqwDhsuthDDJKzuPtcm3MQF0Y4bv7GHpNcC4G9x0T_sH-hXRcADDVuNgpZCAi4OJmBEXkq2pkQ0BPOQyaXNK1e6WPWUUzch6l-3d95VKZ0q1VfkGaIgld04MCWgpXhpLPIOXTTkJJ8rXSIaalUcryrOOSxmqWVQNBpGlQRIG4wPbzp7wKVLSgrSm1upfULeVNsjoTyagGoBPUqDq2v7dJvrxGF0TnU1aOtT4ONBrYIONksxOPOHeK1BpeYKBnB5YGkdr7TfZ2ap1MBvpxeuSGJMcWI_0-CxlznqrYNyhEWVdvXH6MN7g0YEnHWnHbOaNbbYP2sOGMJFD2yxQ1YLlHehFfPDPMXENaznMKotqsSVou51MWav9DOJQ9xawGrjsl66Za3VYYmMIpUbUcZWNbWguU0VgRyUyGrZGIro_UPFffTN2tLDBat8lBHaAOldbU';

enum ConversionStatus { authenticating, uploading, converting, downloading, done }
extension ConversionStatusLabel on ConversionStatus {
  String get label => switch (this) {
    ConversionStatus.authenticating => 'Connecting to CloudConvert...',
    ConversionStatus.uploading      => 'Uploading file...',
    ConversionStatus.converting     => 'Converting...',
    ConversionStatus.downloading    => 'Downloading result...',
    ConversionStatus.done           => 'Done!',
  };
}

class ConversionException implements Exception {
  final String message;
  const ConversionException(this.message);
  @override String toString() => message;
}

class ConvertService {
  final FileService _fs;
  ConvertService(this._fs);

  Future<String> pdfToWord(String p, {void Function(ConversionStatus)? onStatus}) =>
      _run(path: p, outputFormat: 'docx', onStatus: onStatus);
  Future<String> wordToPdf(String p, {void Function(ConversionStatus)? onStatus}) =>
      _run(path: p, outputFormat: 'pdf', onStatus: onStatus);
  Future<String> pdfToPpt(String p, {void Function(ConversionStatus)? onStatus}) =>
      _run(path: p, outputFormat: 'pptx', onStatus: onStatus);
  Future<String> pptToPdf(String p, {void Function(ConversionStatus)? onStatus}) =>
      _run(path: p, outputFormat: 'pdf', onStatus: onStatus);
  Future<String> pdfToExcel(String p, {void Function(ConversionStatus)? onStatus}) =>
      _run(path: p, outputFormat: 'xlsx', onStatus: onStatus);
  Future<String> excelToPdf(String p, {void Function(ConversionStatus)? onStatus}) =>
      _run(path: p, outputFormat: 'pdf', onStatus: onStatus);

  Future<String> _run({required String path, required String outputFormat, void Function(ConversionStatus)? onStatus}) async {
    try {
      onStatus?.call(ConversionStatus.authenticating);

      // 1. Create a Job
      final jobResponse = await http.post(
        Uri.parse('https://api.cloudconvert.com/v2/jobs'),
        headers: {
          'Authorization': 'Bearer $_apiKey',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          "tasks": {
            "import-file": {"operation": "import/upload"},
            "convert-file": {
              "operation": "convert",
              "input": "import-file",
              "output_format": outputFormat,
            },
            "export-file": {"operation": "export/url", "input": "convert-file"}
          }
        }),
      );

      if (jobResponse.statusCode != 201) {
        throw ConversionException('Failed to create job: ${jobResponse.body}');
      }

      final jobData = jsonDecode(jobResponse.body)['data'];
      final jobId = jobData['id'];

      // FIX: the import/upload task's result is normally already present
      // in the job-creation response itself (CloudConvert returns it
      // immediately, no polling needed to *get* the upload URL - polling
      // is for the CONVERT step, not this one). We still poll briefly
      // here defensively in case it's not immediately populated, but the
      // path being checked was wrong (see below), so it never matched.
      Map<String, dynamic>? uploadTask;
      int attempts = 0;
      while (attempts < 10) {
        final pollRes = await http.get(
          Uri.parse('https://api.cloudconvert.com/v2/jobs/$jobId'),
          headers: {'Authorization': 'Bearer $_apiKey'},
        );
        final pollData = jsonDecode(pollRes.body)['data'];
        final tasks = pollData['tasks'] as List;
        uploadTask = tasks.firstWhere((t) => t['name'] == 'import-file');

        // FIX: the upload URL lives at result.form.url, NOT result.url.
        // result.url never exists, so this condition was always false
        // and the loop always ran the full 10 attempts before falling
        // through to the null-assignment crash below.
        final form = uploadTask!['result']?['form'];
        if (form != null && form['url'] != null) {
          break;
        }

        if (uploadTask['status'] == 'error') {
          throw ConversionException('Import task failed: ${uploadTask['message']}');
        }

        await Future.delayed(const Duration(milliseconds: 500));
        attempts++;
      }

      final form = uploadTask?['result']?['form'];
      if (form == null || form['url'] == null) {
        throw ConversionException('CloudConvert upload server not ready (timeout).');
      }

      // 2. Upload file
      onStatus?.call(ConversionStatus.uploading);
      // FIX: correct JSON paths - the upload URL is result.form.url, and
      // the required multipart fields (signature, expires, etc) are
      // under result.form.parameters, not result.form itself (which
      // also contains the 'url' key we don't want posted as a field).
      final String uploadUrl = form['url'] as String;
      final Map<String, dynamic> uploadParams =
      Map<String, dynamic>.from(form['parameters'] as Map);

      final uploadReq = http.MultipartRequest('POST', Uri.parse(uploadUrl));
      uploadParams.forEach((k, v) => uploadReq.fields[k] = v.toString());
      uploadReq.files.add(await http.MultipartFile.fromPath('file', path));

      final uploadRes = await http.Response.fromStream(await uploadReq.send());
      if (uploadRes.statusCode < 200 || uploadRes.statusCode >= 300) {
        throw ConversionException('Upload failed: ${uploadRes.body}');
      }

      // 3. Poll for conversion result
      onStatus?.call(ConversionStatus.converting);
      String? downloadUrl;

      while (true) {
        await Future.delayed(const Duration(seconds: 2));
        final pollRes = await http.get(
          Uri.parse('https://api.cloudconvert.com/v2/jobs/$jobId'),
          headers: {'Authorization': 'Bearer $_apiKey'},
        );

        final pollData = jsonDecode(pollRes.body)['data'];
        final status = pollData['status'];

        if (status == 'finished') {
          final exportTask = (pollData['tasks'] as List).firstWhere((t) => t['name'] == 'export-file');
          downloadUrl = exportTask['result']['files'][0]['url'];
          break;
        } else if (status == 'error') {
          final tasks = pollData['tasks'] as List;
          final errorTask = tasks.firstWhere((t) => t['status'] == 'error', orElse: () => tasks.last);
          throw ConversionException('Conversion failed: ${errorTask['message'] ?? 'Unknown error'}');
        }
      }

      // 4. Download
      onStatus?.call(ConversionStatus.downloading);
      final downloadRes = await http.get(Uri.parse(downloadUrl!));
      final base = path.split('/').last.split('.').first;
      final outName = '${base}_converted.$outputFormat';

      final result = await _fs.saveOutput(downloadRes.bodyBytes.toList(), outName);
      onStatus?.call(ConversionStatus.done);
      return result;

    } catch (e, stackTrace) {
      print('Error: $e');
      print(stackTrace);
      if (e is ConversionException) rethrow;
      throw ConversionException('CloudConvert Error: $e');
    }
  }
}

/// Client for a self-hosted converter (e.g. Stirling-PDF running on your
/// own VM) as a free, unlimited alternative to CloudConvert/iLovePDF.
class SelfHostedConvertService {
  final String baseUrl;
  SelfHostedConvertService(this.baseUrl);

  Future<String> convert(String filePath, String endpointPath, FileService fs, String outExt) async {
    final req = http.MultipartRequest('POST', Uri.parse('$baseUrl$endpointPath'));
    req.files.add(await http.MultipartFile.fromPath('fileInput', filePath));
    final r = await http.Response.fromStream(await req.send());
    if (r.statusCode != 200) {
      throw Exception('Convert failed (${r.statusCode}): ${r.body}');
    }
    final base = filePath.split('/').last.split('.').first;
    return fs.saveOutput(r.bodyBytes.toList(), '${base}_converted$outExt');
  }
}