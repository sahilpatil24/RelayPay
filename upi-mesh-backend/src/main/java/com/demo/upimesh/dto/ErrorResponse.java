package com.demo.upimesh.dto;

/** Matches what the Flutter client's DioClient.mapError() looks for:
 *  a JSON object with an "error" field. */
public class ErrorResponse {
    private final String error;

    public ErrorResponse(String error) {
        this.error = error;
    }

    public String getError() { return error; }
}
