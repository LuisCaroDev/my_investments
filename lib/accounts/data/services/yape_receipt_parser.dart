import 'package:capitalflow/accounts/data/services/receipt_parser.dart';
import 'package:capitalflow/accounts/domain/entities/receipt_draft.dart';
import 'package:capitalflow/core/utils/money.dart';

class YapeReceiptParser extends ReceiptParser {
  const YapeReceiptParser();

  @override
  ReceiptSource get source => ReceiptSource.yape;

  @override
  bool canParse(String rawText) {
    final text = _canonical(rawText);
    return text.contains('yape') &&
        (text.contains('yapeaste') || text.contains('datos de la transaccion'));
  }

  @override
  ReceiptDraft parse(String rawText) {
    final normalized = _normalize(rawText);
    final lines = normalized.split('\n');
    final transactionData = _extractTransactionDataBlock(lines);
    final amountCents = _parseAmount(normalized);
    final date = _parseDate(normalized);
    final recipient =
        _extractLabeledValue(
          normalized,
          patterns: const [
            'destinatario',
            'para',
            'nombre',
            'yapeaste a',
            'enviaste a',
          ],
        ) ??
        _extractRecipientFromLayout(lines);
    final phoneNumber =
        transactionData.phoneNumber ??
        _extractLabeledValue(
          normalized,
          patterns: const [
            'celular',
            'numero de celular',
            'nro de celular',
            'telefono',
          ],
          allowFallbackRegex: RegExp(r'(?<!\d)(9\d{8})(?!\d)'),
        );
    final destination =
        transactionData.destination ??
        _extractLabeledValue(
          normalized,
          patterns: const [
            'destino',
            'banco destino',
            'cuenta destino',
            'medio de pago',
          ],
        );
    final operationNumber =
        transactionData.operationNumber ??
        _extractLabeledValue(
          normalized,
          patterns: const [
            'nro de operacion',
            'nro. de operacion',
            'numero de operacion',
            'operacion',
            'codigo de operacion',
          ],
          allowFallbackRegex: RegExp(
            r'(?:operacion|operación|codigo)\s*[:#.-]?\s*([A-Z0-9-]{3,})',
            caseSensitive: false,
          ),
        );
    final freeDescription =
        _extractLabeledValue(
          normalized,
          patterns: const ['mensaje', 'descripcion', 'detalle', 'concepto'],
        ) ??
        _extractMessageFromLayout(lines);

    return ReceiptDraft(
      source: source,
      rawText: normalized,
      amountCents: amountCents,
      date: date,
      counterparty: recipient,
      destination: destination,
      operationNumber: operationNumber,
      suggestedDescription: _buildDescription(
        recipient: recipient,
        phoneNumber: phoneNumber,
        destination: destination,
        operationNumber: operationNumber,
        freeDescription: freeDescription,
      ),
    );
  }

  static String _normalize(String rawText) {
    return rawText
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceAll(RegExp(r'[ \t]+'), ' ')
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .join('\n');
  }

  static int? _parseAmount(String text) {
    final labeledMatch = RegExp(
      r'(?:s\/|monto|importe)\s*[:\-]?\s*([0-9][0-9.,]*)',
      caseSensitive: false,
    ).firstMatch(text);
    final fallbackMatch = RegExp(
      r's\/\s*([0-9][0-9.,]*)',
      caseSensitive: false,
    ).firstMatch(text);
    final rawAmount = labeledMatch?.group(1) ?? fallbackMatch?.group(1);
    if (rawAmount == null) {
      return null;
    }
    final normalized = _normalizeAmount(rawAmount);
    return parseMoneyToCents(normalized);
  }

  static String _normalizeAmount(String rawAmount) {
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

  static DateTime? _parseDate(String text) {
    final slashMatch = RegExp(
      r'(?<!\d)(\d{1,2})/(\d{1,2})/(\d{2,4})(?!\d)',
    ).firstMatch(text);
    if (slashMatch != null) {
      final day = int.tryParse(slashMatch.group(1)!);
      final month = int.tryParse(slashMatch.group(2)!);
      final rawYear = int.tryParse(slashMatch.group(3)!);
      return _buildDate(day, month, rawYear);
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
    final rawYear = int.tryParse(monthNameMatch.group(3)!);
    return _buildDate(day, month, rawYear);
  }

  static DateTime? _buildDate(int? day, int? month, int? rawYear) {
    if (day == null || month == null || rawYear == null) {
      return null;
    }
    final year = rawYear < 100 ? 2000 + rawYear : rawYear;
    if (month < 1 || month > 12 || day < 1 || day > 31) {
      return null;
    }
    return DateTime(year, month, day);
  }

  static int? _parseSpanishMonth(String rawMonth) {
    final key = _canonical(rawMonth).replaceAll('.', '');
    return switch (key) {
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

  static String? _extractLabeledValue(
    String text, {
    required List<String> patterns,
    RegExp? allowFallbackRegex,
  }) {
    for (final pattern in patterns) {
      final escaped = RegExp.escape(pattern).replaceAll(r'\ ', r'\s+');
      final inlineMatch = RegExp(
        '$escaped\\s*[:\\-]?\\s*([^\\n]+)',
        caseSensitive: false,
      ).firstMatch(text);
      final inlineValue = _cleanValue(inlineMatch?.group(1));
      if (inlineValue != null && !_looksLikeTransactionLabel(inlineValue)) {
        return inlineValue;
      }
    }

    final fallbackMatch = allowFallbackRegex?.firstMatch(text);
    if (fallbackMatch != null) {
      return _cleanValue(
        fallbackMatch.groupCount > 0
            ? fallbackMatch.group(1)
            : fallbackMatch.group(0),
      );
    }
    return null;
  }

  static String? _cleanValue(String? value) {
    final cleaned = value?.trim();
    if (cleaned == null || cleaned.isEmpty) {
      return null;
    }
    final normalized = cleaned
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .replaceAll(RegExp(r'[•·]+'), '')
        .trim();
    if (RegExp(r'^[A-Z] ', caseSensitive: false).hasMatch(normalized)) {
      final stripped = normalized.substring(2).trim();
      if (_looksLikeMessage(stripped)) {
        return stripped;
      }
    }
    return normalized;
  }

  static String _canonical(String value) {
    return value
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ñ', 'n');
  }

  static String? _extractRecipientFromLayout(List<String> lines) {
    for (var index = 0; index < lines.length; index++) {
      final currentLine = lines[index].trim();
      if (_looksLikeAmount(currentLine)) {
        for (var next = index + 1; next < lines.length; next++) {
          final candidate = lines[next].trim();
          final canonical = _canonical(candidate);
          if (candidate.isEmpty) {
            continue;
          }
          if (canonical.contains('yapeaste')) {
            continue;
          }
          if (canonical.contains('jun') ||
              canonical.contains(' a. m.') ||
              canonical.contains('p. m.') ||
              canonical.contains('codigo de seguridad') ||
              canonical.contains('datos de la transaccion')) {
            break;
          }
          if (!_looksLikeMessage(candidate) && !_looksLikeAmount(candidate)) {
            return _cleanValue(candidate);
          }
        }
      }
    }
    return null;
  }

  static String? _extractMessageFromLayout(List<String> lines) {
    final stopWords = [
      'codigo de seguridad',
      'datos de la transaccion',
      'nro de celular',
      'destino',
      'nro de operacion',
    ];

    for (final line in lines) {
      final canonical = _canonical(line);
      if (_looksLikeMessage(line)) {
        return _cleanValue(line);
      }
      if (stopWords.any(canonical.contains)) {
        break;
      }
    }
    return null;
  }

  static bool _looksLikeMessage(String line) {
    final canonical = _canonical(line);
    if (canonical.contains('yapeaste')) return false;
    if (canonical.contains('datos de la transaccion')) return false;
    if (canonical.contains('codigo de seguridad')) return false;
    if (canonical.contains('nro de')) return false;
    if (canonical.contains('destino')) return false;
    if (canonical.contains('celular')) return false;
    if (canonical.contains('operacion')) return false;
    if (_looksLikeAmount(line)) return false;
    if (RegExp(
      r'\d{1,2}\s+[a-záéíóúñ]{3,}\.?\s+\d{4}',
      caseSensitive: false,
    ).hasMatch(line)) {
      return false;
    }
    if (line.length < 4) return false;
    return line.contains('|') || canonical.contains('pracmacio');
  }

  static bool _looksLikeTransactionLabel(String line) {
    final canonical = _canonical(line);
    return canonical == 'destino' ||
        canonical == 'nro de celular' ||
        canonical == 'nro. de celular' ||
        canonical == 'nro de operacion' ||
        canonical == 'nro. de operacion' ||
        canonical == 'datos de la transaccion';
  }

  static _TransactionDataBlock _extractTransactionDataBlock(
    List<String> lines,
  ) {
    final blockStart = lines.indexWhere(
      (line) => _canonical(line).contains('datos de la transaccion'),
    );
    if (blockStart == -1) {
      return const _TransactionDataBlock();
    }

    final tail = lines.sublist(blockStart + 1);
    final values = <String>[];
    for (final line in tail) {
      final cleaned = _cleanValue(line);
      if (cleaned == null) continue;
      if (_looksLikeTransactionLabel(cleaned)) continue;
      if (_looksLikeSecurityCode(cleaned)) continue;
      values.add(cleaned);
    }

    String? phoneNumber;
    String? destination;
    String? operationNumber;

    for (final value in values) {
      if (phoneNumber == null && _looksLikePhoneMask(value)) {
        phoneNumber = _normalizeMaskedPhone(value);
        continue;
      }
      if (destination == null && _looksLikeDestinationValue(value)) {
        destination = value;
        continue;
      }
      if (operationNumber == null && _looksLikeOperationValue(value)) {
        operationNumber = value.replaceAll(' ', '');
      }
    }

    return _TransactionDataBlock(
      phoneNumber: phoneNumber,
      destination: destination,
      operationNumber: operationNumber,
    );
  }

  static bool _looksLikeSecurityCode(String value) {
    return RegExp(r'^\d(?:\s+\d){2,}$').hasMatch(value);
  }

  static bool _looksLikePhoneMask(String value) {
    final canonical = _canonical(value);
    return canonical.contains('647') &&
        (value.contains('*') || canonical.contains('k'));
  }

  static String _normalizeMaskedPhone(String value) {
    final lastDigitsMatch = RegExp(r'(\d{3,4})$').firstMatch(value);
    final lastDigits = lastDigitsMatch?.group(1);
    if (lastDigits == null) {
      return value;
    }
    return '*** *** $lastDigits';
  }

  static bool _looksLikeDestinationValue(String value) {
    final canonical = _canonical(value);
    return canonical == 'yape' ||
        canonical == 'bcp' ||
        canonical == 'interbank' ||
        canonical == 'plin';
  }

  static bool _looksLikeOperationValue(String value) {
    return RegExp(r'^\d[\d ]{4,}$').hasMatch(value);
  }

  static bool _looksLikeAmount(String line) {
    return RegExp(r's/\s*[0-9]', caseSensitive: false).hasMatch(line);
  }

  static String _buildDescription({
    required String? recipient,
    required String? phoneNumber,
    required String? destination,
    required String? operationNumber,
    required String? freeDescription,
  }) {
    final lines = <String>[];
    if (recipient != null && recipient.isNotEmpty) {
      lines.add('Yape a $recipient');
    } else {
      lines.add('Pago por Yape');
    }
    if (freeDescription != null && freeDescription.isNotEmpty) {
      lines.add(freeDescription);
    }
    if (phoneNumber != null && phoneNumber.isNotEmpty) {
      lines.add('Celular: $phoneNumber');
    }
    if (destination != null && destination.isNotEmpty) {
      lines.add('Destino: $destination');
    }
    if (operationNumber != null && operationNumber.isNotEmpty) {
      lines.add('Operacion: $operationNumber');
    }
    return lines.join('\n');
  }
}

class _TransactionDataBlock {
  final String? phoneNumber;
  final String? destination;
  final String? operationNumber;

  const _TransactionDataBlock({
    this.phoneNumber,
    this.destination,
    this.operationNumber,
  });
}
