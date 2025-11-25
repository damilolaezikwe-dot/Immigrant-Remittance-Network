;; title: identity-compliance
;; version: 1.0.0
;; summary: Simple registry of identities and compliance flags.
;; description: Stores KYC, sanctions, and basic metadata for principals with no cross-contract calls.

;; -----------------------------
;; constants
;; -----------------------------

(define-constant ERR-IDENTITY-EXISTS (err u500))
(define-constant ERR-IDENTITY-MISSING (err u501))
(define-constant ERR-UNAUTHORIZED (err u502))

;; -----------------------------
;; data vars
;; -----------------------------

;; A simple optional admin that can manage compliance flags. If unset,
;; any caller may modify identities which is convenient for testing.
(define-data-var admin (optional principal) none)

;; -----------------------------
;; data maps
;; -----------------------------

(define-map identities
  {identity-id: (string-ascii 64)}
  {owner: principal,
   metadata-hash: (string-ascii 64),
   kyc-verified: bool,
   blocked: bool})

;; -----------------------------
;; public functions
;; -----------------------------

;; Set the admin once. If already set, this becomes a no-op error.
(define-public (set-admin (new-admin principal))
  (match (var-get admin)
    existing ERR-UNAUTHORIZED
    (begin
      (var-set admin (some new-admin))
      (ok true))))

;; Register a new identity with an owner principal and metadata hash.
(define-public (register-identity
    (identity-id (string-ascii 64))
    (metadata-hash (string-ascii 64)))
  (match (map-get? identities {identity-id: identity-id})
    existing
      ERR-IDENTITY-EXISTS
    (begin
      (map-set identities
        {identity-id: identity-id}
        {owner: tx-sender,
         metadata-hash: metadata-hash,
         kyc-verified: false,
         blocked: false})
      (ok true))))

;; Mark an identity as KYC verified or not.
(define-public (set-kyc-status
    (identity-id (string-ascii 64))
    (verified bool))
  (let ((is-admin (match (var-get admin)
                    adm (is-eq adm tx-sender)
                    true)))
    (if (not is-admin)
        ERR-UNAUTHORIZED
        (match (map-get? identities {identity-id: identity-id})
          data
            (begin
              (map-set identities
                {identity-id: identity-id}
                {owner: (get owner data),
                 metadata-hash: (get metadata-hash data),
                 kyc-verified: verified,
                 blocked: (get blocked data)})
              (ok true))
          ERR-IDENTITY-MISSING))))

;; Block or unblock an identity for sanctions or risk reasons.
(define-public (set-blocked
    (identity-id (string-ascii 64))
    (blocked bool))
  (let ((is-admin (match (var-get admin)
                    adm (is-eq adm tx-sender)
                    true)))
    (if (not is-admin)
        ERR-UNAUTHORIZED
        (match (map-get? identities {identity-id: identity-id})
          data
            (begin
              (map-set identities
                {identity-id: identity-id}
                {owner: (get owner data),
                 metadata-hash: (get metadata-hash data),
                 kyc-verified: (get kyc-verified data),
                 blocked: blocked})
              (ok true))
          ERR-IDENTITY-MISSING))))

;; Update the metadata hash for an identity. Only the stored owner or
;; the admin may update this value.
(define-public (update-metadata
    (identity-id (string-ascii 64))
    (metadata-hash (string-ascii 64)))
  (match (map-get? identities {identity-id: identity-id})
    data
      (let ((is-admin (match (var-get admin)
                        adm (is-eq adm tx-sender)
                        false))
            (is-owner (is-eq (get owner data) tx-sender)))
        (if (or is-owner is-admin)
            (begin
              (map-set identities
                {identity-id: identity-id}
                {owner: (get owner data),
                 metadata-hash: metadata-hash,
                 kyc-verified: (get kyc-verified data),
                 blocked: (get blocked data)})
              (ok true))
            ERR-UNAUTHORIZED))
    ERR-IDENTITY-MISSING))

;; -----------------------------
;; read-only functions
;; -----------------------------

(define-read-only (get-identity (identity-id (string-ascii 64)))
  (map-get? identities {identity-id: identity-id}))

(define-read-only (is-kyc-verified (identity-id (string-ascii 64)))
  (match (map-get? identities {identity-id: identity-id})
    data (ok (get kyc-verified data))
    ERR-IDENTITY-MISSING))

(define-read-only (is-blocked (identity-id (string-ascii 64)))
  (match (map-get? identities {identity-id: identity-id})
    data (ok (get blocked data))
    ERR-IDENTITY-MISSING))

(define-read-only (is-allowed (identity-id (string-ascii 64)))
  (match (map-get? identities {identity-id: identity-id})
    data (ok (and (get kyc-verified data) (not (get blocked data))))
    ERR-IDENTITY-MISSING))
