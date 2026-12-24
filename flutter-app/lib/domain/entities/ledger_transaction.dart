import 'package:equatable/equatable.dart';
import '../../core/constants/app_constants.dart';
import 'mesh_packet.dart';

class LedgerTransaction extends Equatable {
  final String txId;
  final String senderUpiId;
  final String receiverUpiId;
  final double amount;
  final FundingSource fundingSource;
  final String? remarks;
  final String route;
  final int hopCount;
  final String status; // SETTLED or REJECTED
  final String? reasonCode;
  final DateTime settledAt;
  final SignedReceipt? receipt;

  const LedgerTransaction({
    required this.txId,
    required this.senderUpiId,
    required this.receiverUpiId,
    required this.amount,
    required this.fundingSource,
    this.remarks,
    required this.route,
    required this.hopCount,
    required this.status,
    this.reasonCode,
    required this.settledAt,
    this.receipt,
  });

  factory LedgerTransaction.fromSyncJson(Map<String, dynamic> json) => LedgerTransaction(
        txId: json['txId'] as String,
        senderUpiId: json['senderUpiId'] as String,
        receiverUpiId: json['receiverUpiId'] as String,
        amount: (json['amount'] as num).toDouble(),
        fundingSource: FundingSource.fromWire(json['fundingSource'] as String?),
        remarks: json['remarks'] as String?,
        route: (json['route'] as String?) ?? 'internet',
        hopCount: (json['hopCount'] as num?)?.toInt() ?? 0,
        status: json['status'] as String,
        reasonCode: json['reasonCode'] as String?,
        settledAt: DateTime.fromMillisecondsSinceEpoch((json['settledAt'] as num).toInt()),
        receipt: json['receipt'] != null
            ? SignedReceipt.fromJson(json['receipt'] as Map<String, dynamic>)
            : null,
      );

  bool isSentBy(String upiId) => senderUpiId == upiId;
  bool isReceivedBy(String upiId) => receiverUpiId == upiId;

  @override
  List<Object?> get props => [txId, senderUpiId, receiverUpiId, amount, status, settledAt];
}
