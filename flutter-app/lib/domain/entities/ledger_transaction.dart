import 'package:equatable/equatable.dart';

/// Mirrors the backend's Transaction entity JSON shape exactly (see
/// TransactionController — it serializes the JPA entity's getters
/// directly): id, packetHash, senderUpiId, receiverUpiId, amount, remarks,
/// bridgeNodeId, hopCount, settledAt.
class LedgerTransaction extends Equatable {
  final int id;
  final String packetHash;
  final String senderUpiId;
  final String receiverUpiId;
  final double amount;
  final String? remarks;
  final String bridgeNodeId;
  final int hopCount;
  final DateTime settledAt;

  const LedgerTransaction({
    required this.id,
    required this.packetHash,
    required this.senderUpiId,
    required this.receiverUpiId,
    required this.amount,
    this.remarks,
    required this.bridgeNodeId,
    required this.hopCount,
    required this.settledAt,
  });

  factory LedgerTransaction.fromJson(Map<String, dynamic> json) => LedgerTransaction(
        id: json['id'] as int,
        packetHash: json['packetHash'] as String,
        senderUpiId: json['senderUpiId'] as String,
        receiverUpiId: json['receiverUpiId'] as String,
        amount: (json['amount'] as num).toDouble(),
        remarks: json['remarks'] as String?,
        bridgeNodeId: json['bridgeNodeId'] as String,
        hopCount: json['hopCount'] as int? ?? 0,
        settledAt: DateTime.parse(json['settledAt'] as String),
      );

  bool isSentBy(String upiId) => senderUpiId == upiId;
  bool isReceivedBy(String upiId) => receiverUpiId == upiId;

  @override
  List<Object?> get props => [id, packetHash, senderUpiId, receiverUpiId, amount, settledAt];
}