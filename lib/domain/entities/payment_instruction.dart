import 'package:equatable/equatable.dart';

/// The plaintext payload that gets hybrid-encrypted into a [MeshPacket].ciphertext.
/// Field names and shape must match what `HybridCryptoService`/`BridgeIngestionService`
/// on the backend expect after RSA-OAEP + AES-256-GCM decryption.
///
/// Per the README: sender, receiver, amount, nonce, timestamp (signedAt), and a
/// pinHash (never the raw PIN) are all inside the encrypted payload.
class PaymentInstruction extends Equatable {
  final String sender; // upiId
  final String receiver; // upiId
  final double amount;
  final String nonce; // UUID, prevents ciphertext collision on repeat payments
  final int signedAt; // epoch millis, checked for freshness (<24h) by the backend
  // Requested payment screen has no PIN field, and the backend's documented
  // PaymentInstruction fields are only sender/receiver/amount/nonce/time — so no
  // pinHash here. `remarks` IS on the requested payment screen but isn't in the
  // documented field list; treat it as optional/informational until you add a
  // matching field to PaymentInstruction.java server-side (it doesn't need to
  // affect settlement logic, just persisted for display in the ledger).
  final String? remarks;

  const PaymentInstruction({
    required this.sender,
    required this.receiver,
    required this.amount,
    required this.nonce,
    required this.signedAt,
    this.remarks,
  });

  Map<String, dynamic> toJson() => {
        'sender': sender,
        'receiver': receiver,
        'amount': amount,
        'nonce': nonce,
        'signedAt': signedAt,
        if (remarks != null) 'remarks': remarks,
      };

  factory PaymentInstruction.fromJson(Map<String, dynamic> json) => PaymentInstruction(
        sender: json['sender'] as String,
        receiver: json['receiver'] as String,
        amount: (json['amount'] as num).toDouble(),
        nonce: json['nonce'] as String,
        signedAt: json['signedAt'] as int,
        remarks: json['remarks'] as String?,
      );

  @override
  List<Object?> get props => [sender, receiver, amount, nonce, signedAt, remarks];
}
