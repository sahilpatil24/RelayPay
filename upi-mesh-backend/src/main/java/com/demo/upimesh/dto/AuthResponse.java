package com.demo.upimesh.dto;

import com.demo.upimesh.model.Account;

/** Shape the Flutter client's AuthRepositoryImpl.login() expects:
 *  {token, upiId, name, email, mobile} — token only present for login. */
public class AuthResponse {
    private final String token;
    private final String upiId;
    private final String name;
    private final String email;
    private final String mobile;

    public AuthResponse(String token, Account a) {
        this.token = token;
        this.upiId = a.getUpiId();
        this.name = a.getName();
        this.email = a.getEmail();
        this.mobile = a.getMobile();
    }

    public String getToken() { return token; }
    public String getUpiId() { return upiId; }
    public String getName() { return name; }
    public String getEmail() { return email; }
    public String getMobile() { return mobile; }
}
