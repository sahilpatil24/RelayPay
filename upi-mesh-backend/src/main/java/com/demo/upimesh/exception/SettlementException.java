package com.demo.upimesh.exception;

/** Thrown by SettlementService for any reason a transaction can't settle —
 *  unknown sender/receiver, insufficient balance, etc. Caught by
 *  BridgeIngestionService's existing outer try/catch (unmodified from your
 *  original file), which reports it as an INVALID outcome. */
public class SettlementException extends RuntimeException {
    public SettlementException(String message) {
        super(message);
    }
}
