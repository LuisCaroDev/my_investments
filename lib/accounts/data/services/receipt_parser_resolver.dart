import 'package:capitalflow/accounts/data/services/receipt_parser.dart';
import 'package:capitalflow/accounts/domain/entities/receipt_draft.dart';

class ReceiptParserResolver {
  final List<ReceiptParser> parsers;

  const ReceiptParserResolver({required this.parsers});

  ReceiptDraft parse(String rawText) {
    for (final parser in parsers) {
      if (parser.canParse(rawText)) {
        return parser.parse(rawText);
      }
    }

    return ReceiptDraft(
      source: ReceiptSource.unknown,
      rawText: _normalize(rawText),
    );
  }

  static String _normalize(String rawText) {
    return rawText
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .join('\n');
  }
}
