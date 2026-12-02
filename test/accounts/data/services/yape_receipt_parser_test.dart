import 'package:flutter_test/flutter_test.dart';
import 'package:capitalflow/accounts/data/services/yape_receipt_parser.dart';
import 'package:capitalflow/accounts/domain/entities/receipt_draft.dart';

void main() {
  group('YapeReceiptParser', () {
    const parser = YapeReceiptParser();

    test('extracts structured fields from a Yape-like receipt', () {
      const text = '''
Yape
Monto: 25.90
Fecha: 14/06/2026
Para: Juan Perez
Celular: 987654321
Destino: BCP
Nro de operacion: 00012345
Mensaje: Almuerzo
''';

      final draft = parser.parse(text);

      expect(draft.amountCents, 2590);
      expect(draft.date, DateTime(2026, 6, 14));
      expect(draft.source, ReceiptSource.yape);
      expect(draft.counterparty, 'Juan Perez');
      expect(draft.destination, 'BCP');
      expect(draft.operationNumber, '00012345');
      expect(
        draft.suggestedDescription,
        'Yape a Juan Perez\nAlmuerzo\nCelular: 987654321\nDestino: BCP\nOperacion: 00012345',
      );
    });

    test('extracts fields from the shared Yape screenshot layout', () {
      const text = '''
¡Yapeaste!
S/300
Wendy Nov*
14 jun. 2026 | 11:32 a. m.
puntos del terreno | pracmacio
CODIGO DE SEGURIDAD
8 5 8
DATOS DE LA TRANSACCION
Nro. de celular *** *** 647
Destino Yape
Nro. de operación 09968858
''';

      final draft = parser.parse(text);

      expect(draft.amountCents, 30000);
      expect(draft.date, DateTime(2026, 6, 14));
      expect(draft.source, ReceiptSource.yape);
      expect(draft.counterparty, 'Wendy Nov*');
      expect(draft.destination, 'Yape');
      expect(draft.operationNumber, '09968858');
      expect(
        draft.suggestedDescription,
        'Yape a Wendy Nov*\npuntos del terreno | pracmacio\nCelular: *** *** 647\nDestino: Yape\nOperacion: 09968858',
      );
    });

    test('extracts fields from raw OCR with split transaction columns', () {
      const text = '''
Yapeaste!

S/300

Wendy Nov*

14 jun. 2026 |

911:32 a. m.

E puntos del terreno pracmacio

CODIGO DE SEGURIDAD

DATOS DE LA TRANSACCION

Nro. de celular

Destino

Nro. de operacion

85 8

*k* 647

Yape

09968858
''';

      final draft = parser.parse(text);

      expect(draft.amountCents, 30000);
      expect(draft.date, DateTime(2026, 6, 14));
      expect(draft.source, ReceiptSource.yape);
      expect(draft.counterparty, 'Wendy Nov*');
      expect(draft.destination, 'Yape');
      expect(draft.operationNumber, '09968858');
      expect(
        draft.suggestedDescription,
        'Yape a Wendy Nov*\npuntos del terreno pracmacio\nCelular: *** *** 647\nDestino: Yape\nOperacion: 09968858',
      );
    });
  });
}
