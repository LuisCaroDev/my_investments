import 'package:capitalflow/accounts/domain/entities/receipt_draft.dart';

abstract class ReceiptParser {
  const ReceiptParser();

  ReceiptSource get source;

  bool canParse(String rawText);

  ReceiptDraft parse(String rawText);
}
