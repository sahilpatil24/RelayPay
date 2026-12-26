import 'package:flutter_test/flutter_test.dart';
import 'package:upi_mesh_app/core/constants/app_constants.dart';
import 'package:upi_mesh_app/data/crypto/hybrid_crypto_service.dart';
import 'package:upi_mesh_app/data/sms/sms_wire_codec.dart';
import 'package:upi_mesh_app/domain/entities/mesh_packet.dart';

void main() {
  group('MeshPacket & SmsWireCodec', () {
    test('wire JSON has zero cleartext UPI IDs, names, or amounts', () {
      const pkt = MeshPacket(
        version: 1,
        txId: 'tx-001',
        keyId: 'k_1234',
        fundingSource: FundingSource.offlineWallet,
        createdAt: 1000,
        expiresAt: 2000,
        maxHops: 5,
        hopCount: 2,
        ciphertext: 'QUJDREVGRw==',
        signature: 'U0lHTkFUVVJF',
        localAmount: 250.0,
        localCounterparty: 'bob@demo',
      );
      final wire = pkt.toWireJson();
      expect(wire.containsKey('localAmount'), isFalse);
      expect(wire.containsKey('localCounterparty'), isFalse);
      expect(wire.containsKey('sender'), isFalse);
      expect(wire['txId'], 'tx-001');
      expect(wire['hopCount'], 2);
    });

    test('canonicalPayload excludes mutable hopCount', () {
      final p1 = MeshPacket.canonicalPayload(
        version: 1,
        txId: 'tx-1',
        keyId: 'k_1',
        fundingSource: FundingSource.offlineWallet,
        createdAt: 100,
        expiresAt: 200,
        maxHops: 5,
        packetHash: 'abc',
      );
      expect(p1, 'RP1|1|tx-1|k_1|OFFLINE_WALLET|100|200|5|abc');
    });

    test('SMS codec uses colon delimiter and round-trips packet and receipt', () {
      const pkt = MeshPacket(
        txId: 'tx-sms-1',
        keyId: 'k_abc',
        fundingSource: FundingSource.offlineWallet,
        createdAt: 1000,
        expiresAt: 4600,
        maxHops: 5,
        hopCount: 1,
        ciphertext: 'CIPHER+1/2==',
        signature: 'SIG+3/4==',
      );
      final encoded = SmsWireCodec.encodePacket(pkt);
      expect(encoded.contains('|'), isFalse);
      final decoded = SmsWireCodec.decodePacket(encoded);
      expect(decoded, isNotNull);
      expect(decoded!.txId, 'tx-sms-1');
      expect(decoded.fundingSource, FundingSource.offlineWallet);
      expect(decoded.hopCount, 1);

      const receiptSms = 'RPR1:1:tx-sms-1:hash99:SETTLED::3000:RSASIG==';
      final receipt = SmsWireCodec.decodeReceipt(receiptSms);
      expect(receipt, isNotNull);
      expect(receipt!.status, 'SETTLED');
      expect(receipt.reasonCode, isNull);
    });
  });

  group('HybridCryptoService pinning', () {
    test('rejects mismatched server RSA key pin', () {
      final crypto = HybridCryptoService();
      expect(
        () => crypto.loadPublicKeyFromBase64('AAAA', expectedSha256: 'deadbeef'),
        throwsStateError,
      );
    });
  });
}
