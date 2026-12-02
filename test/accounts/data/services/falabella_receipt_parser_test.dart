import 'package:flutter_test/flutter_test.dart';
import 'package:capitalflow/accounts/data/services/falabella_receipt_parser.dart';
import 'package:capitalflow/accounts/domain/entities/receipt_draft.dart';

void main() {
  group('FalabellaTransferReceiptParser', () {
    const parser = FalabellaTransferReceiptParser();

    test('extracts structured fields from transferiste layout', () {
      const text = '''
Transferiste S/ 798.00
Origen LUIS
CCI 05488880888048607838
Destinatario AGRO DISTRIBUIDORA JAEN SOCIEDAD ANONIMA CERRADA
Asunto
Banco BANCO DE CREDITO DEL PERU
CCI 00248000939411907225
Tipo de moneda Soles
Comisión Gratis
Tipo de transferencia Inmediata
Fecha 08/06/2026
Hora 07:43
Nro. de operación 060807435356
''';

      expect(parser.canParse(text), isTrue);
      final draft = parser.parse(text);

      expect(draft.source, ReceiptSource.falabella);
      expect(draft.amountCents, 79800);
      expect(draft.date, DateTime(2026, 6, 8));
      expect(
        draft.counterparty,
        'AGRO DISTRIBUIDORA JAEN SOCIEDAD ANONIMA CERRADA',
      );
      expect(draft.destination, 'BANCO DE CREDITO DEL PERU');
      expect(draft.operationNumber, '060807435356');
    });
  });

  group('FalabellaTransactionReceiptParser', () {
    const parser = FalabellaTransactionReceiptParser();

    test('extracts structured fields from transaccion realizada layout', () {
      const text = '''
TRANSACCIÓN REALIZADA
S/120.00
enmallado de palma
Cuenta cargo Cuenta Ahorro Soles
CCI 05488882888423703832
Comisión S/ 0.00
Destinatario David Rojas Mallqui
Asunto enmallado de palma
Nro. celular ••••904
Entidad Yape
CCI 00248010416350802721
Tipo de moneda Soles
Fecha 14/03/2026
Hora 08:09
Tipo de transferencia Inmediata
Nro. de operación 607308345165
''';

      expect(parser.canParse(text), isTrue);
      final draft = parser.parse(text);

      expect(draft.source, ReceiptSource.falabella);
      expect(draft.amountCents, 12000);
      expect(draft.date, DateTime(2026, 3, 14));
      expect(draft.counterparty, 'David Rojas Mallqui');
      expect(draft.destination, 'Yape');
      expect(draft.operationNumber, '607308345165');
      expect(
        draft.suggestedDescription,
        'Operacion Falabella a David Rojas Mallqui\nenmallado de palma\nDestino: Yape\nOperacion: 607308345165\nOrigen: Cuenta Ahorro Soles\nComision: S/ 0.00',
      );
    });
  });
}
