package com.demo.upimesh.service;

import com.demo.upimesh.dto.AuthResponse;
import com.demo.upimesh.dto.LoginRequest;
import com.demo.upimesh.dto.RegisterRequest;
import com.demo.upimesh.dto.UserResponse;
import com.demo.upimesh.exception.ConflictException;
import com.demo.upimesh.exception.InvalidCredentialsException;
import com.demo.upimesh.model.Account;
import com.demo.upimesh.repository.AccountRepository;
import com.demo.upimesh.security.TokenService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;

@Service
public class AuthService {

    @Autowired private AccountRepository accounts;
    @Autowired private PasswordEncoder passwordEncoder;
    @Autowired private TokenService tokens;

    public UserResponse register(RegisterRequest req) {
        if (accounts.existsByUpiId(req.getUpiId())) {
            throw new ConflictException("UPI_ID_TAKEN");
        }
        if (accounts.existsByEmail(req.getEmail())) {
            throw new ConflictException("EMAIL_TAKEN");
        }

        Account account = new Account(
                req.getUpiId(),
                req.getName(),
                req.getEmail(),
                req.getMobile(),
                passwordEncoder.encode(req.getPassword()),
                BigDecimal.ZERO // new accounts start at ₹0 — top up isn't implemented; see README
        );
        accounts.save(account);
        return new UserResponse(account);
    }

    public AuthResponse login(LoginRequest req) {
        Account account = accounts.findByUpiId(req.getUpiId())
                .orElseThrow(() -> new InvalidCredentialsException("Invalid UPI ID or password."));

        if (!passwordEncoder.matches(req.getPassword(), account.getPasswordHash())) {
            throw new InvalidCredentialsException("Invalid UPI ID or password.");
        }

        String token = tokens.issue(account.getUpiId());
        return new AuthResponse(token, account);
    }
}
