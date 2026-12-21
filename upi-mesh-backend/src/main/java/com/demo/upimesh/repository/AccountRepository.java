package com.demo.upimesh.repository;

import com.demo.upimesh.model.Account;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;

public interface AccountRepository extends JpaRepository<Account, Long> {
    Optional<Account> findByUpiId(String upiId);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT a FROM Account a WHERE a.upiId = :upiId")
    Optional<Account> findLockedByUpiId(@Param("upiId") String upiId);

    boolean existsByUpiId(String upiId);
    boolean existsByEmail(String email);

    List<Account> findByNameContainingIgnoreCaseOrEmailContainingIgnoreCaseOrMobileContainingOrUpiIdContainingIgnoreCase(
            String name, String email, String mobile, String upiId
    );
}
