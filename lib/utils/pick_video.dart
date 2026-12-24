import 'package:file_picker/file_picker.dart';

import 'breadstream.dart';

const _contentTypes = {
  'mp4': 'video/mp4',
  'm4v': 'video/x-m4v',
  'mov': 'video/quicktime',
  'mkv': 'video/x-matroska',
  'webm': 'video/webm',
  'avi': 'video/x-msvideo',
  'ts': 'video/mp2t',
};

String videoContentType(String? extension) => _contentTypes[extension?.toLowerCase()] ?? 'video/mp4';

/// Opens the system video picker. Null when dismissed. With [extensions] only
/// those file types are offered.
Future<UploadFile?> pickVideo({List<String>? extensions}) async {
  final file = extensions == null
      ? await FilePicker.pickFile(type: FileType.video)
      : await FilePicker.pickFile(type: FileType.custom, allowedExtensions: extensions);
  if (file == null) return null;
  return UploadFile(
    name: file.name,
    size: await file.length() ?? 0,
    openRead: file.readAsByteStream,
    contentType: videoContentType(file.extension),
  );
}
