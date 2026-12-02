import 'package:capitalflow/accounts/data/services/receipt_parser.dart';
import 'package:capitalflow/accounts/domain/entities/receipt_draft.dart';
import 'package:capitalflow/core/utils/money.dart';

class BcpOperationReceiptParser extends _BcpReceiptParser {
  const BcpOperationReceiptParser();

  @override
  String get triggerPhrase => 'operacion exitosa';

  @override
  String get descriptionPrefix => 'Operacion BCP';
}

class BcpTransferReceiptParser extends _BcpReceiptParser {
  const BcpTransferReceiptParser();

  @override
  String get triggerPhrase => 'transferencia exitosa';

  @override
  String get descriptionPrefix => 'Transferencia BCP';
}

abstract class _BcpReceiptParser extends ReceiptParser {
  const _BcpReceiptParser();

  String get triggerPhrase;

  String get descriptionPrefix;

  @override
  ReceiptSource get source => ReceiptSource.bcp;

  @override
  bool canParse(String rawText) {
    final text = _canonical(rawText);
    if (text.contains('bcp') && text.contains(triggerPhrase)) {
      return true;
    }
    final signals = <bool>[
      text.contains(triggerPhrase),
      text.contains('enviado a'),
      text.contains('desde'),
      text.contains('numero de operacion'),
      RegExp(r's\/\s*[0-9]', caseSensitive: false).hasMatch(rawText),
    ];
    return signals.where((signal) => signal).length >= 3 &&
        text.contains(triggerPhrase);
  }

  @override
  ReceiptDraft parse(String rawText) {
    final normalized = _normalize(rawText);
    final lines = normalized.split('\n');
    final amountCents = _parseAmount(normalized);
    final date = _parseDate(normalized);
    final counterparty = _extractCounterparty(lines);
    final destination = _extractDestination(lines);
    final operationNumber = _extractOperationNumber(lines);
    final originAccount = _extractOriginAccount(lines);
    final fee = _extractFee(lines);

    return ReceiptDraft(
      source: source,
      rawText: normalized,
      amountCents: amountCents,
      date: date,
      counterparty: counterparty,
      destination: destination,
      operationNumber: operationNumber,
      suggestedDescription: _buildDescription(
        counterparty: counterparty,
        destination: destination,
        operationNumber: operationNumber,
        originAccount: originAccount,
        fee: fee,
      ),
    );
  }

  String _buildDescription({
    required String? counterparty,
    required String? destination,
    required String? operationNumber,
    required String? originAccount,
    required String? fee,
  }) {
    final lines = <String>[];
    if (counterparty != null && counterparty.isNotEmpty) {
      lines.add('$descriptionPrefix a $counterparty');
    } else {
      lines.add(descriptionPrefix);
    }
    if (destination != null && destination.isNotEmpty) {
      lines.add('Destino: $destination');
    }
    if (operationNumber != null && operationNumber.isNotEmpty) {
      lines.add('Operacion: $operationNumber');
    }
    if (originAccount != null && originAccount.isNotEmpty) {
      lines.add('Desde: $originAccount');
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
  final match = RegExp(
    r'(\d{1,2})\s+([a-záéíóúñ]+)\s+(\d{4})',
    caseSensitive: false,
  ).firstMatch(text);
  if (match == null) return null;

  final day = int.tryParse(match.group(1)!);
  final month = _parseSpanishMonth(match.group(2)!);
  final year = int.tryParse(match.group(3)!);
  if (day == null || month == null || year == null) return null;
  return DateTime(year, month, day);
}

int? _parseSpanishMonth(String rawMonth) {
  return switch (_canonical(rawMonth)) {
    'enero' => 1,
    'febrero' => 2,
    'marzo' => 3,
    'abril' => 4,
    'mayo' => 5,
    'junio' => 6,
    'julio' => 7,
    'agosto' => 8,
    'septiembre' || 'setiembre' => 9,
    'octubre' => 10,
    'noviembre' => 11,
    'diciembre' => 12,
    _ => null,
  };
}

String? _extractCounterparty(List<String> lines) {
  final index = lines.indexWhere(
    (line) => _canonical(line).contains('enviado a'),
  );
  if (index == -1) return null;

  for (var i = index + 1; i < lines.length; i++) {
    final candidate = lines[i];
    final canonical = _canonical(candidate);
    if (candidate.isEmpty) continue;
    if (_looksLikeMaskedAccount(candidate)) continue;
    if (_looksLikeDestinationValue(candidate)) continue;
    if (_looksLikeDate(candidate)) continue;
    if (_looksLikeAmount(candidate)) continue;
    if (canonical.contains('comision') ||
        canonical.contains('desde') ||
        canonical.contains('numero de operacion')) {
      break;
    }
    return candidate;
  }

  final operationIndex = lines.indexWhere(
    (line) => _canonical(line).contains('numero de operacion'),
  );
  if (operationIndex != -1) {
    for (var i = operationIndex + 1; i < lines.length; i++) {
      final candidate = lines[i];
      final canonical = _canonical(candidate);
      if (_looksLikeDate(candidate) ||
          _looksLikeAmount(candidate) ||
          _looksLikeMaskedAccount(candidate) ||
          _looksLikeOriginAccountType(candidate) ||
          _looksLikeCurrency(candidate) ||
          _looksLikeOperationCode(candidate) ||
          _looksLikeShortAccountDigits(candidate)) {
        continue;
      }
      if (_looksLikePersonName(candidate)) {
        return candidate;
      }
      if (canonical.contains('transferencia exitosa') ||
          canonical.contains('operacion exitosa')) {
        continue;
      }
    }
  }

  return null;
}

String? _extractDestination(List<String> lines) {
  final index = lines.indexWhere(
    (line) => _canonical(line).contains('enviado a'),
  );
  if (index == -1) return null;

  for (var i = index + 1; i < lines.length; i++) {
    final candidate = lines[i];
    final canonical = _canonical(candidate);
    if (_looksLikeDestinationValue(candidate) ||
        _looksLikeCurrency(candidate)) {
      return candidate.replaceAll(RegExp(r'\s+'), ' ').trim();
    }
    if (canonical.contains('comision') ||
        canonical.contains('desde') ||
        canonical.contains('numero de operacion')) {
      break;
    }
  }
  for (final candidate in lines) {
    if (_looksLikeDestinationValue(candidate) || _looksLikeCurrency(candidate)) {
      return candidate.replaceAll(RegExp(r'\s+'), ' ').trim();
    }
  }
  return null;
}

String? _extractOperationNumber(List<String> lines) {
  final index = lines.indexWhere(
    (line) => _canonical(line).contains('numero de operacion'),
  );
  if (index == -1) return null;

  String? fallback;
  for (var i = index + 1; i < lines.length; i++) {
    final candidate = _normalizeOperationCode(lines[i]);
    if (_looksLikeOperationCode(candidate)) {
      fallback = candidate;
    }
    if (RegExp(r'^\d{7,}$').hasMatch(candidate)) {
      return candidate;
    }
  }

  final inline = RegExp(
    r'numero de operacion\s*([A-Z0-9 ]{6,})',
    caseSensitive: false,
  ).firstMatch(lines.join('\n'));
  final inlineCandidate = _normalizeOperationCode(inline?.group(1) ?? '');
  if (_looksLikeOperationCode(inlineCandidate)) {
    return inlineCandidate;
  }
  return fallback;
}

String? _extractOriginAccount(List<String> lines) {
  final index = lines.indexWhere((line) => _canonical(line) == 'desde');
  if (index == -1) return null;

  final parts = <String>[];
  for (var i = index + 1; i < lines.length; i++) {
    final candidate = lines[i];
    final canonical = _canonical(candidate);
    if (canonical.contains('numero de operacion')) {
      break;
    }
    if (candidate.isEmpty) continue;
    parts.add(candidate);
  }

  if (parts.isEmpty) return null;
  final joined = parts.join(' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (_looksLikeUsefulOriginAccount(joined)) {
    return joined;
  }

  final typeIndex = lines.indexWhere(
    (line) => _looksLikeOriginAccountType(line),
  );
  if (typeIndex == -1) return null;

  final accountType = lines[typeIndex];
  String? accountDigits;

  for (var i = typeIndex - 1; i >= 0; i--) {
    final candidate = lines[i];
    if (_looksLikeShortAccountDigits(candidate)) {
      accountDigits = candidate;
      break;
    }
    if (_looksLikeDate(candidate) ||
        _looksLikeAmount(candidate) ||
        _canonical(candidate).contains('numero de operacion')) {
      break;
    }
  }

  if (accountDigits == null) {
    for (var i = typeIndex + 1; i < lines.length; i++) {
      final candidate = lines[i];
      if (_looksLikeShortAccountDigits(candidate)) {
        accountDigits = candidate;
        break;
      }
    }
  }

  if (accountDigits == null) {
    return accountType;
  }
  return '$accountType **** $accountDigits';
}

String? _extractFee(List<String> lines) {
  final index = lines.indexWhere((line) => _canonical(line) == 'comision');
  if (index == -1 || index + 1 >= lines.length) return null;
  return lines[index + 1];
}

bool _looksLikeMaskedAccount(String value) {
  return RegExp(r'[*xX•]{2,}').hasMatch(value);
}

bool _looksLikeAmount(String value) {
  return RegExp(r's\/\s*[0-9]', caseSensitive: false).hasMatch(value);
}

bool _looksLikeDate(String value) {
  return RegExp(
    r'(\d{1,2})\s+[a-záéíóúñ]+(?:\s+\d{4})',
    caseSensitive: false,
  ).hasMatch(value);
}

bool _looksLikePersonName(String value) {
  if (value.length < 5) return false;
  final canonical = _canonical(value);
  if (canonical.contains('moneda') ||
      canonical.contains('cuentas') ||
      canonical.contains('transferencia') ||
      canonical.contains('operacion') ||
      canonical.contains('numero de operacion')) {
    return false;
  }
  return RegExp(r'^[A-Za-zÁÉÍÓÚÑáéíóúñ .]+$').hasMatch(value);
}

bool _looksLikeCurrency(String value) {
  final canonical = _canonical(value).replaceAll(' ', '');
  return canonical.contains('monedasoles') || canonical == 'soles';
}

bool _looksLikeOriginAccountType(String value) {
  final canonical = _canonical(value);
  return canonical.contains('cuenta') || canonical.contains('ahorro');
}

bool _looksLikeShortAccountDigits(String value) {
  return RegExp(r'^\d{4}$').hasMatch(value.replaceAll(' ', ''));
}

bool _looksLikeUsefulOriginAccount(String value) {
  final canonical = _canonical(value);
  return canonical.contains('cuenta') ||
      RegExp(r'\*{2,}\s*\d{4}').hasMatch(value);
}

bool _looksLikeOperationCode(String value) {
  return RegExp(r'^\d{6,8}$').hasMatch(value);
}

String _normalizeOperationCode(String value) {
  final trimmed = value.replaceAll(' ', '').trim();
  if (trimmed.isEmpty) return trimmed;
  return trimmed.replaceFirst(RegExp(r'^[Oo](?=\d{5,})'), '0');
}

bool _looksLikeDestinationValue(String value) {
  final canonical = _canonical(value).replaceAll(' ', '');
  return canonical == 'yape' ||
      canonical == 'bcp' ||
      canonical == 'plin' ||
      canonical == 'interbank';
}
