package com.demo.upimesh.repository;

import com.demo.upimesh.model.Account;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface AccountRepository extends JpaRepository<Account, Long> {
    Optional<Account> findByUpiId(String upiId);
    boolean existsByUpiId(String upiId);
    boolean existsByEmail(String email);

    List<Account> findByNameContainingIgnoreCaseOrEmailContainingIgnoreCaseOrMobileContainingOrUpiIdContainingIgnoreCase(
            String name, String email, String mobile, String upiId
    );
}
