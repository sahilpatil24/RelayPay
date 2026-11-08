package com.demo.upimesh.dto;

import com.demo.upimesh.model.Account;

/** Never includes passwordHash — this is what /api/users returns. */
public class UserResponse {
    private final String upiId;
    private final String name;
    private final String email;
    private final String mobile;

    public UserResponse(Account a) {
        this.upiId = a.getUpiId();
        this.name = a.getName();
        this.email = a.getEmail();
        this.mobile = a.getMobile();
    }

    public String getUpiId() { return upiId; }
    public String getName() { return name; }
    public String getEmail() { return email; }
    public String getMobile() { return mobile; }
}
