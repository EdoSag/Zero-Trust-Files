import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

/// A file's type from its name. Null when unknown: the file is still kept,
/// and opened by name.
String? mimeTypeOf(String name) => _mime[p.extension(name).toLowerCase()];

const _mime = <String, String>{
  '.pdf': 'application/pdf',
  '.txt': 'text/plain',
  '.log': 'text/plain',
  '.md': 'text/markdown',
  '.markdown': 'text/markdown',
  '.csv': 'text/csv',
  '.html': 'text/html',
  '.htm': 'text/html',
  '.xml': 'application/xml',
  '.json': 'application/json',
  '.yaml': 'application/yaml',
  '.yml': 'application/yaml',
  '.zip': 'application/zip',
  '.7z': 'application/x-7z-compressed',
  '.rar': 'application/vnd.rar',
  '.tar': 'application/x-tar',
  '.gz': 'application/gzip',
  '.apk': 'application/vnd.android.package-archive',
  '.doc': 'application/msword',
  '.docx':
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  '.xls': 'application/vnd.ms-excel',
  '.xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  '.ppt': 'application/vnd.ms-powerpoint',
  '.pptx':
      'application/vnd.openxmlformats-officedocument.presentationml.presentation',
  '.odt': 'application/vnd.oasis.opendocument.text',
  '.ods': 'application/vnd.oasis.opendocument.spreadsheet',
  '.odp': 'application/vnd.oasis.opendocument.presentation',
  '.epub': 'application/epub+zip',
  '.ics': 'text/calendar',
  '.vcf': 'text/vcard',
  '.mp3': 'audio/mpeg',
  '.m4a': 'audio/mp4',
  '.aac': 'audio/aac',
  '.ogg': 'audio/ogg',
  '.opus': 'audio/ogg',
  '.flac': 'audio/flac',
  '.wav': 'audio/wav',
  '.mp4': 'video/mp4',
  '.m4v': 'video/mp4',
  '.mkv': 'video/x-matroska',
  '.webm': 'video/webm',
  '.mov': 'video/quicktime',
  '.3gp': 'video/3gpp',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.png': 'image/png',
  '.gif': 'image/gif',
  '.webp': 'image/webp',
  '.bmp': 'image/bmp',
  '.heic': 'image/heic',
  '.svg': 'image/svg+xml',
};

/// The broad kinds the lists show an icon for.
enum FileKind { image, video, audio, text, pdf, archive, document, app, other }

FileKind fileKindOf(String name, [String? mimeType]) {
  final mime = mimeType ?? mimeTypeOf(name) ?? '';
  if (mime.startsWith('image/')) return FileKind.image;
  if (mime.startsWith('video/')) return FileKind.video;
  if (mime.startsWith('audio/')) return FileKind.audio;
  if (mime == 'application/pdf') return FileKind.pdf;
  if (mime == 'application/vnd.android.package-archive') return FileKind.app;
  if (mime.startsWith('text/') ||
      mime == 'application/json' ||
      mime == 'application/xml' ||
      mime == 'application/yaml') {
    return FileKind.text;
  }
  if (const {
    'application/zip',
    'application/x-7z-compressed',
    'application/vnd.rar',
    'application/x-tar',
    'application/gzip',
  }.contains(mime)) {
    return FileKind.archive;
  }
  if (mime.contains('document') ||
      mime.contains('msword') ||
      mime.contains('ms-excel') ||
      mime.contains('ms-powerpoint') ||
      mime == 'application/epub+zip') {
    return FileKind.document;
  }
  return FileKind.other;
}

IconData iconOf(FileKind kind) => switch (kind) {
  FileKind.image => Icons.image_outlined,
  FileKind.video => Icons.movie_outlined,
  FileKind.audio => Icons.audiotrack_outlined,
  FileKind.text => Icons.article_outlined,
  FileKind.pdf => Icons.picture_as_pdf_outlined,
  FileKind.archive => Icons.folder_zip_outlined,
  FileKind.document => Icons.description_outlined,
  FileKind.app => Icons.android_outlined,
  FileKind.other => Icons.insert_drive_file_outlined,
};

/// The picture types Flutter draws by itself, so the viewer can show them
/// without handing the file to another app.
bool canShowImage(String name, [String? mimeType]) => const {
  'image/jpeg',
  'image/png',
  'image/gif',
  'image/webp',
  'image/bmp',
}.contains(mimeType ?? mimeTypeOf(name));

/// Whether the viewer can show [name] as text.
bool canShowText(String name, [String? mimeType]) =>
    fileKindOf(name, mimeType) == FileKind.text;
