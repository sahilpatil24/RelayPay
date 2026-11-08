package com.demo.upimesh.dto;

import jakarta.validation.constraints.NotBlank;

public class LoginRequest {
    @NotBlank
    private String upiId;

    @NotBlank
    private String password;

    public String getUpiId() { return upiId; }
    public void setUpiId(String upiId) { this.upiId = upiId; }
    public String getPassword() { return password; }
    public void setPassword(String password) { this.password = password; }
}
