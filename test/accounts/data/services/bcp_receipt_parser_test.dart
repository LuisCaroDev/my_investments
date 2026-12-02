import 'package:flutter_test/flutter_test.dart';
import 'package:capitalflow/accounts/data/services/bcp_receipt_parser.dart';
import 'package:capitalflow/accounts/domain/entities/receipt_draft.dart';

void main() {
  group('BcpOperationReceiptParser', () {
    const parser = BcpOperationReceiptParser();

    test('extracts structured fields from a BCP operation receipt', () {
      const text = '''
BCP
¡Operación exitosa!
S/ 950.00
Lunes 01 Junio 2026 - 05:55 pm.
Enviado a
Jan C Minano C
*** **2 181
YAPE
Comisión
Gratis
Desde
Cuentas De Ahorro
**** 7037
Número de operación
05733061
''';

      final draft = parser.parse(text);

      expect(draft.source, ReceiptSource.bcp);
      expect(draft.amountCents, 95000);
      expect(draft.date, DateTime(2026, 6, 1));
      expect(draft.counterparty, 'Jan C Minano C');
      expect(draft.destination, 'YAPE');
      expect(draft.operationNumber, '05733061');
      expect(
        draft.suggestedDescription,
        'Operacion BCP a Jan C Minano C\nDestino: YAPE\nOperacion: 05733061\nDesde: Cuentas De Ahorro **** 7037\nComision: Gratis',
      );
    });
  });

  group('BcpTransferReceiptParser', () {
    const parser = BcpTransferReceiptParser();

    test(
      'matches BCP transfer OCR without explicit BCP text and split values',
      () {
        const text = '''
Enviado a
Desde
Transferencia exitosa!
S/ 1,000.00
Numero de operacion
1023
Sábado, 14 Febrero 2026 - 07:47 a.m.
Sabado, 14 Febrero 2026 07:47 a.m.
Flores Laulate E.
Moneda Soles
7037
Cuentas De Ahorro
O048428
''';

        expect(parser.canParse(text), isTrue);

        final draft = parser.parse(text);

        expect(draft.source, ReceiptSource.bcp);
        expect(draft.amountCents, 100000);
        expect(draft.date, DateTime(2026, 2, 14));
        expect(draft.counterparty, 'Flores Laulate E.');
        expect(draft.destination, 'Moneda Soles');
        expect(draft.operationNumber, '0048428');
        expect(
          draft.suggestedDescription,
          'Transferencia BCP a Flores Laulate E.\nDestino: Moneda Soles\nOperacion: 0048428\nDesde: Cuentas De Ahorro **** 7037',
        );
      },
    );
  });
}
