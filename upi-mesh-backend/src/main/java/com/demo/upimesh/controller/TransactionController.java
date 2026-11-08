package com.demo.upimesh.controller;

import com.demo.upimesh.model.Transaction;
import com.demo.upimesh.repository.TransactionRepository;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
@RequestMapping("/api/transactions")
public class TransactionController {

    @Autowired private TransactionRepository transactions;

    @GetMapping
    public List<Transaction> recent() {
        return transactions.findTop50ByOrderBySettledAtDesc();
    }
}
