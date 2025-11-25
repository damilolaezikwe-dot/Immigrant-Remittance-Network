;; title: transfer-router
;; version: 1.0.0
;; summary: Routes cross-border remittances with simple fee and FX accounting.
;; description: Independent remittance routing contract with no cross-contract calls or trait usage.

;; -----------------------------
;; constants
;; -----------------------------

(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-ALREADY-EXISTS (err u409))
(define-constant ERR-INVALID-STATUS (err u422))
(define-constant ERR-NOT-SENDER (err u430))
(define-constant ERR-NOT-RECIPIENT (err u431))

(define-constant STATUS-PENDING u0)
(define-constant STATUS-CLAIMED u1)
(define-constant STATUS-CANCELLED u2)

;; -----------------------------
;; data vars
;; -----------------------------

;; simple auto-incrementing identifier for remittances
(define-data-var next-remittance-id uint u0)

;; -----------------------------
;; data maps
;; -----------------------------

;; Remittance corridors are logical routes like "USD-NGN" or "EUR-GHS".
;; The contract does not model actual token transfers, it only records
;; intended amounts and accounting metadata.
(define-map corridors
  {corridor-id: (string-ascii 32)}
  {base-asset: (string-ascii 16),
   quote-asset: (string-ascii 16),
   fee-bps: uint,
   fx-bps: uint})

;; A remittance represents an intent to transfer value from a sender to a
;; recipient over a given corridor.
(define-map remittances
  {remittance-id: uint}
  {corridor-id: (string-ascii 32),
   sender: principal,
   recipient: principal,
   amount: uint,
   fee-bps: uint,
   fx-bps: uint,
   status: uint})

;; -----------------------------
;; private helpers
;; -----------------------------

(define-private (get-next-remittance-id)
  (let ((current (var-get next-remittance-id)))
    (begin
      (var-set next-remittance-id (+ current u1))
      (+ current u1))))

;; -----------------------------
;; public functions
;; -----------------------------

;; Register a new corridor. If the corridor already exists this returns
;; ERR-ALREADY-EXISTS. There is no special authorization here so the
;; function can be used in test environments without admin setup.
(define-public (register-corridor
    (corridor-id (string-ascii 32))
    (base-asset (string-ascii 16))
    (quote-asset (string-ascii 16))
    (fee-bps uint)
    (fx-bps uint))
  (match (map-get? corridors {corridor-id: corridor-id})
    existing
      ERR-ALREADY-EXISTS
    (begin
      (map-set corridors
        {corridor-id: corridor-id}
        {base-asset: base-asset,
         quote-asset: quote-asset,
         fee-bps: fee-bps,
         fx-bps: fx-bps})
      (ok true))))

;; Quote a simple FX output amount and fee for a given corridor.
(define-public (quote-remittance
    (corridor-id (string-ascii 32))
    (amount uint))
  (match (map-get? corridors {corridor-id: corridor-id})
    corridor
      (let
        ((fee-bps (get fee-bps corridor))
         (fx-bps (get fx-bps corridor))
         (fee (/ (* amount fee-bps) u10000))
         (spread (/ (* amount fx-bps) u10000))
         (payout (- amount (+ fee spread))))
        (ok
          {payout: payout,
           fee: fee,
           spread: spread}))
    ERR-NOT-FOUND))

;; Create a new remittance intent. The tx-sender becomes the logical
;; sender. Funds movement is expected to be handled off-chain or by
;; other contracts; this contract only records the intent.
(define-public (create-remittance
    (corridor-id (string-ascii 32))
    (recipient principal)
    (amount uint))
  (match (map-get? corridors {corridor-id: corridor-id})
    corridor
      (let
        ((new-id (get-next-remittance-id))
         (fee-bps (get fee-bps corridor))
         (fx-bps (get fx-bps corridor)))
        (begin
          (map-set remittances
            {remittance-id: new-id}
            {corridor-id: corridor-id,
             sender: tx-sender,
             recipient: recipient,
             amount: amount,
             fee-bps: fee-bps,
             fx-bps: fx-bps,
             status: STATUS-PENDING})
          (ok new-id)))
    ERR-NOT-FOUND))

;; Claim a pending remittance as the designated recipient.
(define-public (claim-remittance (remittance-id uint))
  (match (map-get? remittances {remittance-id: remittance-id})
    data
      (if (not (is-eq (get recipient data) tx-sender))
          ERR-NOT-RECIPIENT
          (if (not (is-eq (get status data) STATUS-PENDING))
              ERR-INVALID-STATUS
              (begin
                (map-set remittances
                  {remittance-id: remittance-id}
                  {corridor-id: (get corridor-id data),
                   sender: (get sender data),
                   recipient: (get recipient data),
                   amount: (get amount data),
                   fee-bps: (get fee-bps data),
                   fx-bps: (get fx-bps data),
                   status: STATUS-CLAIMED})
                (ok true))))
    ERR-NOT-FOUND))

;; Cancel a pending remittance as the original sender.
(define-public (cancel-remittance (remittance-id uint))
  (match (map-get? remittances {remittance-id: remittance-id})
    data
      (if (not (is-eq (get sender data) tx-sender))
          ERR-NOT-SENDER
          (if (not (is-eq (get status data) STATUS-PENDING))
              ERR-INVALID-STATUS
              (begin
                (map-set remittances
                  {remittance-id: remittance-id}
                  {corridor-id: (get corridor-id data),
                   sender: (get sender data),
                   recipient: (get recipient data),
                   amount: (get amount data),
                   fee-bps: (get fee-bps data),
                   fx-bps: (get fx-bps data),
                   status: STATUS-CANCELLED})
                (ok true))))
    ERR-NOT-FOUND))

;; -----------------------------
;; read-only functions
;; -----------------------------

(define-read-only (get-corridor (corridor-id (string-ascii 32)))
  (map-get? corridors {corridor-id: corridor-id}))

(define-read-only (get-remittance (remittance-id uint))
  (map-get? remittances {remittance-id: remittance-id}))

(define-read-only (get-remittance-status (remittance-id uint))
  (match (map-get? remittances {remittance-id: remittance-id})
    data (ok (get status data))
    ERR-NOT-FOUND))
