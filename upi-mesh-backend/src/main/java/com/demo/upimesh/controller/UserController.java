package com.demo.upimesh.controller;

import com.demo.upimesh.dto.UserResponse;
import com.demo.upimesh.exception.NotFoundException;
import com.demo.upimesh.model.Account;
import com.demo.upimesh.repository.AccountRepository;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.web.bind.annotation.*;

import java.util.List;

/** Matches Flutter's UserRemoteDataSource: GET /api/users?search=, GET /api/users/{upiId}. */
@RestController
@RequestMapping("/api/users")
public class UserController {

    @Autowired private AccountRepository accounts;

    @GetMapping
    public List<UserResponse> list(@RequestParam(required = false, defaultValue = "") String search) {
        List<Account> matches = search.isBlank()
                ? accounts.findAll()
                : accounts.findByNameContainingIgnoreCaseOrEmailContainingIgnoreCaseOrMobileContainingOrUpiIdContainingIgnoreCase(
                        search, search, search, search);
        return matches.stream().map(UserResponse::new).toList();
    }

    @GetMapping("/{upiId}")
    public UserResponse getByUpiId(@PathVariable String upiId) {
        Account account = accounts.findByUpiId(upiId)
                .orElseThrow(() -> new NotFoundException("No user with UPI ID " + upiId));
        return new UserResponse(account);
    }
}
