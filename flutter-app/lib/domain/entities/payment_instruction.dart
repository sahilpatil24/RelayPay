import 'package:equatable/equatable.dart';
import '../../core/constants/app_constants.dart';

class PaymentInstruction extends Equatable {
  final String sender;
  final String receiver;
  final double amount;
  final String nonce;
  final int signedAt;
  final FundingSource fundingSource;
  final String? remarks;

  const PaymentInstruction({
    required this.sender,
    required this.receiver,
    required this.amount,
    required this.nonce,
    required this.signedAt,
    required this.fundingSource,
    this.remarks,
  });

  Map<String, dynamic> toJson() => {
        'sender': sender,
        'receiver': receiver,
        'amount': amount,
        'nonce': nonce,
        'signedAt': signedAt,
        'fundingSource': fundingSource.wireValue,
        if (remarks != null && remarks!.isNotEmpty) 'remarks': remarks,
      };

  factory PaymentInstruction.fromJson(Map<String, dynamic> json) => PaymentInstruction(
        sender: json['sender'] as String,
        receiver: json['receiver'] as String,
        amount: (json['amount'] as num).toDouble(),
        nonce: json['nonce'] as String,
        signedAt: json['signedAt'] as int,
        fundingSource: FundingSource.fromWire(json['fundingSource'] as String?),
        remarks: json['remarks'] as String?,
      );

  @override
  List<Object?> get props => [sender, receiver, amount, nonce, signedAt, fundingSource, remarks];
}
