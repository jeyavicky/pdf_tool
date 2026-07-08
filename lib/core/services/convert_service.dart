// lib/core/services/convert_service.dart
// iLovePDF REST API - 250 FREE/month - https://developer.ilovepdf.com
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'file_service.dart';

const String _publicKey = 'project_public_96f6af3d7f639141f972fc42ca6b42ac__53TTfbbd26bab38d5d71bb709e4130383416';

enum ConversionStatus { authenticating, uploading, converting, downloading, done }
extension ConversionStatusLabel on ConversionStatus {
  String get label => switch (this) {
    ConversionStatus.authenticating => 'Connecting...',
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
      _run(path: p, tool: 'pdfword', ext: '.docx', onStatus: onStatus);
  Future<String> wordToPdf(String p, {void Function(ConversionStatus)? onStatus}) =>
      _run(path: p, tool: 'officepdf', ext: '.pdf', onStatus: onStatus);
  Future<String> pdfToPpt(String p, {void Function(ConversionStatus)? onStatus}) =>
      _run(path: p, tool: 'pdfpowerpoint', ext: '.pptx', onStatus: onStatus);
  Future<String> pptToPdf(String p, {void Function(ConversionStatus)? onStatus}) =>
      _run(path: p, tool: 'officepdf', ext: '.pdf', onStatus: onStatus);
  Future<String> pdfToExcel(String p, {void Function(ConversionStatus)? onStatus}) =>
      _run(path: p, tool: 'pdfexcel', ext: '.xlsx', onStatus: onStatus);
  Future<String> excelToPdf(String p, {void Function(ConversionStatus)? onStatus}) =>
      _run(path: p, tool: 'officepdf', ext: '.pdf', onStatus: onStatus);

  Future<String> _run({required String path, required String tool,
    required String ext, void Function(ConversionStatus)? onStatus}) async {
    onStatus?.call(ConversionStatus.authenticating);
    final token = await _auth();
    onStatus?.call(ConversionStatus.uploading);
    final task = await _start(token, tool);
    final server = task['server'] as String;
    final taskId = task['task'] as String;
    final serverUrl = 'https://$server/v1';
    final serverFile = await _upload(token, server, taskId, path);
    onStatus?.call(ConversionStatus.converting);
    // FIX: the /process call was previously sent a hardcoded filename of
    // 'input' (no extension) for every conversion. For 'pdfword',
    // 'pdfpowerpoint', 'pdfexcel' this didn't matter - the tool name
    // itself already says "the uploaded file is a PDF, convert it to X".
    // But 'officepdf' accepts MANY input formats (doc/docx/xls/xlsx/
    // ppt/pptx/odt/ods/odp) and needs the file's real extension to know
    // which converter to run. Sending 'input' with no extension meant
    // the API couldn't detect the format, so wordToPdf/pptToPdf/
    // excelToPdf silently failed or errored. Passing the real filename
    // (e.g. "resume.docx") fixes this.
    final originalName = path.split('/').last;
    await _process(token, serverUrl, taskId, tool, serverFile, originalName);
    onStatus?.call(ConversionStatus.downloading);
    final base = _base(path);
    final out = await _download(token, serverUrl, taskId, '${base}_converted$ext');
    onStatus?.call(ConversionStatus.done);
    return out;
  }

  Future<String> _auth() async {
    final r = await http.post(Uri.parse('https://api.ilovepdf.com/v1/auth'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'public_key': _publicKey}));
    _check(r, 'Auth');
    return (jsonDecode(r.body) as Map)['token'] as String;
  }
  Future<Map<String, dynamic>> _start(String token, String tool) async {
    final r = await http.get(Uri.parse('https://api.ilovepdf.com/v1/start/$tool'),
        headers: {'Authorization': 'Bearer $token'});
    _check(r, 'Start');
    return jsonDecode(r.body) as Map<String, dynamic>;
  }
  Future<String> _upload(String token, String server, String taskId, String filePath) async {
    final req = http.MultipartRequest('POST', Uri.parse('https://$server/v1/upload'));
    req.headers['Authorization'] = 'Bearer $token';
    req.fields['task'] = taskId;
    req.files.add(await http.MultipartFile.fromPath('file', filePath));
    final r = await http.Response.fromStream(await req.send());
    _check(r, 'Upload');
    return (jsonDecode(r.body) as Map)['server_filename'] as String;
  }
  Future<void> _process(String token, String serverUrl, String taskId, String tool, String serverFile, String originalName) async {
    final r = await http.post(Uri.parse('$serverUrl/process'),
        headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
        body: jsonEncode({'task': taskId, 'tool': tool,
          'files': [{'server_filename': serverFile, 'filename': originalName}]}));
    _check(r, 'Process');
  }
  Future<String> _download(String token, String serverUrl, String taskId, String outName) async {
    final r = await http.get(Uri.parse('$serverUrl/download/$taskId'),
        headers: {'Authorization': 'Bearer $token'});
    _check(r, 'Download');
    return _fs.saveOutput(r.bodyBytes.toList(), outName);
  }
  void _check(http.Response r, String step) {
    if (r.statusCode < 200 || r.statusCode >= 300) {
      String msg = '$step failed (${r.statusCode})';
      try { msg += ': ${(jsonDecode(r.body) as Map)["message"]}'; } catch (_) {}
      throw ConversionException(msg);
    }
  }
  String _base(String path) {
    final n = path.split('/').last;
    return n.contains('.') ? n.substring(0, n.lastIndexOf('.')) : n;
  }
}
class SelfHostedConvertService {
  final String baseUrl; // e.g. http://<your-vm-ip>:8080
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