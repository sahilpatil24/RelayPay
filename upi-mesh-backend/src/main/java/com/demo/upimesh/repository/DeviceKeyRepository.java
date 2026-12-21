package com.demo.upimesh.repository;

import com.demo.upimesh.model.DeviceKey;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface DeviceKeyRepository extends JpaRepository<DeviceKey, Long> {
    Optional<DeviceKey> findByKeyIdAndActiveTrue(String keyId);
    List<DeviceKey> findByUpiIdAndActiveTrue(String upiId);
}
