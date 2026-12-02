enum ReceiptSource { yape, bcp, falabella, unknown }

class ReceiptDraft {
  final ReceiptSource source;
  final int? amountCents;
  final DateTime? date;
  final String? counterparty;
  final String? destination;
  final String? operationNumber;
  final String? suggestedDescription;
  final String rawText;

  const ReceiptDraft({
    required this.source,
    required this.rawText,
    this.amountCents,
    this.date,
    this.counterparty,
    this.destination,
    this.operationNumber,
    this.suggestedDescription,
  });
}
