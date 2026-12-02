class ReceiptImportPayload {
  final String path;
  final String? mimeType;

  const ReceiptImportPayload({required this.path, this.mimeType});

  String get dedupeKey => '$path|${mimeType ?? ''}';
}
