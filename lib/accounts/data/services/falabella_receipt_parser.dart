import 'package:capitalflow/accounts/data/services/receipt_parser.dart';
import 'package:capitalflow/accounts/domain/entities/receipt_draft.dart';
import 'package:capitalflow/core/utils/money.dart';

class FalabellaTransferReceiptParser extends _FalabellaReceiptParser {
  const FalabellaTransferReceiptParser();

  @override
  String get triggerPhrase => 'transferiste';

  @override
  String get descriptionPrefix => 'Transferencia Falabella';
}

class FalabellaTransactionReceiptParser extends _FalabellaReceiptParser {
  const FalabellaTransactionReceiptParser();

  @override
  String get triggerPhrase => 'transaccion realizada';

  @override
  String get descriptionPrefix => 'Operacion Falabella';
}

abstract class _FalabellaReceiptParser extends ReceiptParser {
  const _FalabellaReceiptParser();

  String get triggerPhrase;

  String get descriptionPrefix;

  @override
  ReceiptSource get source => ReceiptSource.falabella;

  @override
  bool canParse(String rawText) {
    final text = _canonical(rawText);
    final signals = <bool>[
      text.contains(triggerPhrase),
      text.contains('nro. de operacion') || text.contains('nro de operacion'),
      text.contains('destinatario'),
      text.contains('comision'),
      RegExp(r's\/\s*[0-9]', caseSensitive: false).hasMatch(rawText),
    ];
    return signals.where((signal) => signal).length >= 3 &&
        text.contains(triggerPhrase);
  }

  @override
  ReceiptDraft parse(String rawText) {
    final normalized = _normalize(rawText);
    final lines = normalized.split('\n');
    final counterparty = _extractLabeledValue(
      lines,
      patterns: const ['destinatario'],
    );
    final destination = _extractLabeledValue(
      lines,
      patterns: const ['banco', 'entidad'],
    );
    final operationNumber = _extractLabeledValue(
      lines,
      patterns: const [
        'nro. de operacion',
        'nro de operacion',
        'nro. de operación',
        'nro de operación',
      ],
    )?.replaceAll(' ', '');
    final originAccount = _extractLabeledValue(
      lines,
      patterns: const ['cuenta cargo', 'origen'],
    );
    final subject = _extractLabeledValue(
      lines,
      patterns: const ['asunto'],
    );
    final fee = _extractLabeledValue(
      lines,
      patterns: const ['comision', 'comisión'],
    );

    return ReceiptDraft(
      source: source,
      rawText: normalized,
      amountCents: _parseAmount(normalized),
      date: _parseDate(normalized),
      counterparty: counterparty,
      destination: destination,
      operationNumber: operationNumber,
      suggestedDescription: _buildDescription(
        counterparty: counterparty,
        destination: destination,
        operationNumber: operationNumber,
        originAccount: originAccount,
        subject: subject,
        fee: fee,
      ),
    );
  }

  String _buildDescription({
    required String? counterparty,
    required String? destination,
    required String? operationNumber,
    required String? originAccount,
    required String? subject,
    required String? fee,
  }) {
    final lines = <String>[];
    if (counterparty != null && counterparty.isNotEmpty) {
      lines.add('$descriptionPrefix a $counterparty');
    } else {
      lines.add(descriptionPrefix);
    }
    if (subject != null && subject.isNotEmpty) {
      lines.add(subject);
    }
    if (destination != null && destination.isNotEmpty) {
      lines.add('Destino: $destination');
    }
    if (operationNumber != null && operationNumber.isNotEmpty) {
      lines.add('Operacion: $operationNumber');
    }
    if (originAccount != null && originAccount.isNotEmpty) {
      lines.add('Origen: $originAccount');
    }
    if (fee != null && fee.isNotEmpty) {
      lines.add('Comision: $fee');
    }
    return lines.join('\n');
  }
}

String _normalize(String rawText) {
  return rawText
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n')
      .replaceAll(RegExp(r'[ \t]+'), ' ')
      .split('\n')
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .join('\n');
}

String _canonical(String value) {
  return value
      .toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u')
      .replaceAll('ñ', 'n')
      .replaceAll('¡', '')
      .replaceAll('!', '');
}

int? _parseAmount(String text) {
  final match = RegExp(
    r's\/\s*([0-9][0-9.,]*)',
    caseSensitive: false,
  ).firstMatch(text);
  final rawAmount = match?.group(1);
  if (rawAmount == null) return null;
  return parseMoneyToCents(_normalizeAmount(rawAmount));
}

String _normalizeAmount(String rawAmount) {
  final trimmed = rawAmount.trim();
  final hasComma = trimmed.contains(',');
  final hasDot = trimmed.contains('.');
  if (hasComma && hasDot) {
    return trimmed.replaceAll(',', '');
  }
  if (hasComma) {
    return trimmed.replaceAll(',', '.');
  }
  return trimmed;
}

DateTime? _parseDate(String text) {
  final slashMatch = RegExp(
    r'(?<!\d)(\d{1,2})/(\d{1,2})/(\d{2,4})(?!\d)',
  ).firstMatch(text);
  if (slashMatch != null) {
    final day = int.tryParse(slashMatch.group(1)!);
    final month = int.tryParse(slashMatch.group(2)!);
    final year = int.tryParse(slashMatch.group(3)!);
    if (day != null && month != null && year != null) {
      return DateTime(year < 100 ? 2000 + year : year, month, day);
    }
  }

  final monthNameMatch = RegExp(
    r'(?<!\d)(\d{1,2})\s+([a-záéíóúñ.]+)\s+(\d{4})(?!\d)',
    caseSensitive: false,
  ).firstMatch(text);
  if (monthNameMatch == null) {
    return null;
  }
  final day = int.tryParse(monthNameMatch.group(1)!);
  final month = _parseSpanishMonth(monthNameMatch.group(2)!);
  final year = int.tryParse(monthNameMatch.group(3)!);
  if (day == null || month == null || year == null) {
    return null;
  }
  return DateTime(year, month, day);
}

int? _parseSpanishMonth(String rawMonth) {
  return switch (_canonical(rawMonth).replaceAll('.', '')) {
    'ene' || 'enero' => 1,
    'feb' || 'febrero' => 2,
    'mar' || 'marzo' => 3,
    'abr' || 'abril' => 4,
    'may' || 'mayo' => 5,
    'jun' || 'junio' => 6,
    'jul' || 'julio' => 7,
    'ago' || 'agosto' => 8,
    'sep' || 'sept' || 'set' || 'septiembre' || 'setiembre' => 9,
    'oct' || 'octubre' => 10,
    'nov' || 'noviembre' => 11,
    'dic' || 'diciembre' => 12,
    _ => null,
  };
}

String? _extractLabeledValue(List<String> lines, {required List<String> patterns}) {
  final canonicalPatterns = patterns.map(_canonical).toList();
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    final canonicalLine = _canonical(line);
    for (var patternIndex = 0;
        patternIndex < canonicalPatterns.length;
        patternIndex++) {
      final pattern = canonicalPatterns[patternIndex];
      if (!canonicalLine.startsWith(pattern)) {
        continue;
      }

      final originalPattern = patterns[patternIndex];
      final remainder = line.substring(originalPattern.length).trim();
      if (remainder.isNotEmpty) {
        return remainder;
      }

      for (var next = i + 1; next < lines.length; next++) {
        final candidate = lines[next].trim();
        if (candidate.isEmpty) {
          continue;
        }
        if (_looksLikeLabel(candidate, canonicalPatterns)) {
          break;
        }
        return candidate;
      }
    }
  }

  final text = lines.join('\n');
  for (final pattern in patterns) {
    final escaped = RegExp.escape(pattern).replaceAll(r'\ ', r'\s+');
    final inlineMatch = RegExp(
      '$escaped\\s*[:\\-]?\\s*([^\\n]+)',
      caseSensitive: false,
    ).firstMatch(text);
    final inlineValue = inlineMatch?.group(1)?.trim();
    if (inlineValue != null && inlineValue.isNotEmpty) {
      return inlineValue;
    }
  }
  return null;
}

bool _looksLikeLabel(String value, List<String> patterns) {
  final canonical = _canonical(value);
  return patterns.any(canonical.startsWith);
}
