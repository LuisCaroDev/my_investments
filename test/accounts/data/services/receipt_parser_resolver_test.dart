import 'package:flutter_test/flutter_test.dart';
import 'package:capitalflow/accounts/data/services/bcp_receipt_parser.dart';
import 'package:capitalflow/accounts/data/services/falabella_receipt_parser.dart';
import 'package:capitalflow/accounts/data/services/receipt_parser_resolver.dart';
import 'package:capitalflow/accounts/data/services/yape_receipt_parser.dart';
import 'package:capitalflow/accounts/domain/entities/receipt_draft.dart';

void main() {
  const resolver = ReceiptParserResolver(
    parsers: [
      YapeReceiptParser(),
      BcpTransferReceiptParser(),
      BcpOperationReceiptParser(),
      FalabellaTransactionReceiptParser(),
      FalabellaTransferReceiptParser(),
    ],
  );

  group('ReceiptParserResolver', () {
    test('resolves Yape receipts', () {
      const text = '''
¡Yapeaste!
S/300
Wendy Nov*
14 jun. 2026
DATOS DE LA TRANSACCION
Nro. de operación 09968858
''';

      final draft = resolver.parse(text);

      expect(draft.source, ReceiptSource.yape);
      expect(draft.operationNumber, '09968858');
    });

    test('resolves BCP receipts', () {
      const text = '''
BCP
Operación exitosa
S/ 950.00
01 Junio 2026
Número de operación
05733061
''';

      final draft = resolver.parse(text);

      expect(draft.source, ReceiptSource.bcp);
      expect(draft.operationNumber, '05733061');
    });

    test('resolves BCP transfer receipts without explicit BCP anchor', () {
      const text = '''
Enviado a
Desde
Transferencia exitosa!
S/ 1,000.00
Numero de operacion
1023
Sabado, 14 Febrero 2026 07:47 a.m.
Flores Laulate E.
Moneda Soles
7037
Cuentas De Ahorro
O048428
''';

      final draft = resolver.parse(text);

      expect(draft.source, ReceiptSource.bcp);
      expect(draft.operationNumber, '0048428');
    });

    test(
      'does not classify BCP operation with Yape destination as Yape receipt',
      () {
        const text = '''
¡Operación exitosa!
S/ 950.00
Enviado a
Jan C Minano C
YAPE
Número de operación
05733061
''';

        final draft = resolver.parse(text);

        expect(draft.source, ReceiptSource.bcp);
      },
    );

    test('resolves Falabella transaction receipts', () {
      const text = '''
TRANSACCION REALIZADA
S/120.00
Destinatario David Rojas Mallqui
Entidad Yape
Fecha 14/03/2026
Nro. de operación 607308345165
''';

      final draft = resolver.parse(text);

      expect(draft.source, ReceiptSource.falabella);
      expect(draft.operationNumber, '607308345165');
    });

    test('resolves Falabella transfer receipts', () {
      const text = '''
Transferiste S/ 798.00
Destinatario AGRO DISTRIBUIDORA JAEN SOCIEDAD ANONIMA CERRADA
Banco BANCO DE CREDITO DEL PERU
Fecha 08/06/2026
Nro. de operación 060807435356
''';

      final draft = resolver.parse(text);

      expect(draft.source, ReceiptSource.falabella);
      expect(draft.operationNumber, '060807435356');
    });

    test('falls back to unknown when no parser matches', () {
      const text = '''
Comprobante genérico
Monto 40.00
Sin anchors claros
''';

      final draft = resolver.parse(text);

      expect(draft.source, ReceiptSource.unknown);
      expect(
        draft.rawText,
        'Comprobante genérico\nMonto 40.00\nSin anchors claros',
      );
      expect(draft.amountCents, isNull);
    });
  });
}
