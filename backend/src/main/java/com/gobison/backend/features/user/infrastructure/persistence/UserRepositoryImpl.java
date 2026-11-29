package com.gobison.backend.features.user.infrastructure.persistence;

import com.gobison.backend.features.user.domain.model.User;
import com.gobison.backend.features.user.domain.repository.UserRepository;
import jakarta.persistence.EntityManager;
import jakarta.persistence.EntityNotFoundException;
import jakarta.persistence.PersistenceContext;

import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.util.Collection;
import java.util.Map;
import java.util.Optional;
import java.util.stream.Collectors;

//implements the domain interface by calling the JPA repository and converting between User and UserEntity
@Repository
public class UserRepositoryImpl implements UserRepository {

    @PersistenceContext
    private EntityManager entityManager;

    @Override
    @Transactional
    public User create(User user) {
        UserEntity entity = new UserEntity(user.getEmail(), user.getPassword(),
                user.getFirstName(), user.getLastName(), user.isVerified());
        entity.setAvatarColor(user.getAvatarColor());
        entityManager.persist(entity);
        entityManager.flush();
        return toDomain(entity);
    }

    private final UserJpaRepository jpaRepository;

    public UserRepositoryImpl(UserJpaRepository jpaRepository) {
        this.jpaRepository = jpaRepository;
    }

    @Override
    public Optional<User> findByEmail(String email) {
        return jpaRepository.findByEmail(email)
                .map(this::toDomain);
    }

    @Override
    @Transactional(propagation = Propagation.MANDATORY)
    public Optional<User> lockActiveByEmail(String email) {
        return jpaRepository.lockActiveByEmail(email).map(this::toDomain);
    }

    @Override
    public Map<String, User> findAllByEmail(Collection<String> emails) {
        return jpaRepository.findAllById(emails).stream()
                .collect(Collectors.toMap(UserEntity::getEmail, this::toDomain));
    }

    @Override
    public User save(User user) {
        UserEntity entity = new UserEntity(
                user.getEmail(),
                user.getPassword(),
                user.getFirstName(),
                user.getLastName(),
                user.isVerified()
        );
        entity.setVerificationCode(user.getVerificationCode());
        entity.setDeleted(user.isDeleted());
        entity.setPronouns(user.getPronouns());
        entity.setAge(ageToPersist(user));
        entity.setDateOfBirth(user.getDateOfBirth());
        entity.setDescription(user.getDescription());
        entity.setAvatarColor(user.getAvatarColor());

        UserEntity saved = jpaRepository.save(entity);

        return toDomain(saved);
    }

    @Override
    public boolean existsByEmail(String email) {
        return jpaRepository.existsByEmail(email);
    }

    @Override
    @Transactional
    public void deleteByEmail(String email) {
        jpaRepository.deleteByEmail(email);
    }

    @Override
    @Transactional
    public User update(User user) {
        UserEntity entity = jpaRepository.findByEmail(user.getEmail())
                .orElseThrow(() -> new EntityNotFoundException(
                        "User not found: " + user.getEmail()));

        entity.setFirstName(user.getFirstName());
        entity.setLastName(user.getLastName());
        entity.setPronouns(user.getPronouns());
        entity.setAge(ageToPersist(user));
        entity.setDateOfBirth(user.getDateOfBirth());
        entity.setDescription(user.getDescription());
        entity.setAvatarColor(user.getAvatarColor());

        return toDomain(jpaRepository.save(entity));
    }

    private Integer ageToPersist(User user) {
        // A birthday is the source of truth; calculate age when reading the profile.
        // Keep legacy age values only for records that do not have a birthday.
        return user.getDateOfBirth() == null ? user.getAge() : null;
    }

    private User toDomain(UserEntity entity) {
        User user = new User(
                entity.getEmail(),
                entity.getPassword(),
                entity.getFirstName(),
                entity.getLastName(),
                entity.isVerified()
        );
        user.setVerificationCode(entity.getVerificationCode());
        user.setDeleted(entity.isDeleted());
        user.setPronouns(entity.getPronouns());
        user.setAge(entity.getAge());
        user.setDateOfBirth(entity.getDateOfBirth());
        user.setDescription(entity.getDescription());
        user.setAvatarColor(entity.getAvatarColor());
        return user;
    }
}
