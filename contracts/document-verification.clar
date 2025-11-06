;; Lost Document Verification System
;; A smart contract for registering and verifying lost documents on-chain

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-already-registered (err u102))
(define-constant err-not-found (err u103))
(define-constant err-already-lost (err u104))
(define-constant err-already-revoked (err u105))
(define-constant err-invalid-input (err u106))
(define-constant err-not-initialized (err u107))
(define-constant err-already-initialized (err u108))
(define-constant err-issuer-exists (err u109))
(define-constant err-not-document-holder (err u110))

;; Document status constants
(define-constant status-active u1)
(define-constant status-lost u2)
(define-constant status-revoked u3)

;; Data Variables
(define-data-var contract-admin principal contract-owner)
(define-data-var is-initialized bool false)
(define-data-var total-documents uint u0)
(define-data-var total-issuers uint u0)

;; Data Maps

;; Map to track authorized issuers
(define-map authorized-issuers
  principal
  {
    authorized: bool,
    authorized-at: uint,
    authorized-by: principal,
    documents-issued: uint,
    is-active: bool
  }
)

;; Map to store document information
(define-map documents
  (buff 32) ;; document hash as key
  {
    issuer: principal,
    holder: principal,
    document-type: (string-ascii 50),
    issue-date: uint,
    status: uint,
    metadata: (string-ascii 256),
    lost-reported-at: (optional uint),
    lost-reported-by: (optional principal),
    revoked-at: (optional uint),
    revoked-by: (optional principal),
    revocation-reason: (optional (string-ascii 256))
  }
)

;; Map to track document IDs for each holder
(define-map holder-documents
  { holder: principal, index: uint }
  (buff 32)
)

;; Map to count documents per holder
(define-map holder-document-count
  principal
  uint
)

;; Map to track issuer statistics
(define-map issuer-document-ids
  { issuer: principal, index: uint }
  (buff 32)
)

;; Map for verification attempts logging
(define-map verification-log
  { document-hash: (buff 32), verifier: principal, block: uint }
  {
    verified-at: uint,
    status-at-verification: uint
  }
)

;; Private Functions

(define-private (is-contract-admin (caller principal))
  (is-eq caller (var-get contract-admin))
)

(define-private (is-authorized-issuer (issuer principal))
  (match (map-get? authorized-issuers issuer)
    issuer-data (and (get authorized issuer-data) (get is-active issuer-data))
    false
  )
)

(define-private (increment-total-documents)
  (begin
    (var-set total-documents (+ (var-get total-documents) u1))
    (var-get total-documents)
  )
)

(define-private (increment-issuer-document-count (issuer principal))
  (match (map-get? authorized-issuers issuer)
    issuer-data
      (map-set authorized-issuers
        issuer
        (merge issuer-data { documents-issued: (+ (get documents-issued issuer-data) u1) })
      )
    false
  )
)

(define-private (get-holder-doc-count (holder principal))
  (default-to u0 (map-get? holder-document-count holder))
)

(define-private (increment-holder-doc-count (holder principal))
  (let
    (
      (current-count (get-holder-doc-count holder))
      (new-count (+ current-count u1))
    )
    (map-set holder-document-count holder new-count)
    new-count
  )
)

;; Public Functions

;; Initialize the contract
(define-public (initialize (admin principal))
  (begin
    (asserts! (not (var-get is-initialized)) err-already-initialized)
    (asserts! (is-contract-admin tx-sender) err-owner-only)
    (var-set contract-admin admin)
    (var-set is-initialized true)
    (ok true)
  )
)

;; Authorize a new issuer
(define-public (authorize-issuer (issuer principal))
  (begin
    (asserts! (var-get is-initialized) err-not-initialized)
    (asserts! (is-contract-admin tx-sender) err-owner-only)
    (asserts! (is-none (map-get? authorized-issuers issuer)) err-issuer-exists)
    (map-set authorized-issuers
      issuer
      {
        authorized: true,
        authorized-at: stacks-block-height,
        authorized-by: tx-sender,
        documents-issued: u0,
        is-active: true
      }
    )
    (var-set total-issuers (+ (var-get total-issuers) u1))
    (ok true)
  )
)

;; Revoke issuer authorization
(define-public (revoke-issuer (issuer principal))
  (begin
    (asserts! (var-get is-initialized) err-not-initialized)
    (asserts! (is-contract-admin tx-sender) err-owner-only)
    (match (map-get? authorized-issuers issuer)
      issuer-data
        (begin
          (map-set authorized-issuers
            issuer
            (merge issuer-data { is-active: false })
          )
          (ok true)
        )
      err-not-found
    )
  )
)

;; Reactivate a revoked issuer
(define-public (reactivate-issuer (issuer principal))
  (begin
    (asserts! (var-get is-initialized) err-not-initialized)
    (asserts! (is-contract-admin tx-sender) err-owner-only)
    (match (map-get? authorized-issuers issuer)
      issuer-data
        (begin
          (map-set authorized-issuers
            issuer
            (merge issuer-data { is-active: true })
          )
          (ok true)
        )
      err-not-found
    )
  )
)

;; Register a new document
(define-public (register-document
  (document-hash (buff 32))
  (holder principal)
  (document-type (string-ascii 50))
  (metadata (string-ascii 256))
  )
  (let
    (
      (holder-count (get-holder-doc-count holder))
    )
    (asserts! (var-get is-initialized) err-not-initialized)
    (asserts! (is-authorized-issuer tx-sender) err-not-authorized)
    (asserts! (is-none (map-get? documents document-hash)) err-already-registered)
    (asserts! (> (len document-type) u0) err-invalid-input)
    
    ;; Store document information
    (map-set documents
      document-hash
      {
        issuer: tx-sender,
        holder: holder,
        document-type: document-type,
        issue-date: stacks-block-height,
        status: status-active,
        metadata: metadata,
        lost-reported-at: none,
        lost-reported-by: none,
        revoked-at: none,
        revoked-by: none,
        revocation-reason: none
      }
    )
    
    ;; Track document for holder
    (map-set holder-documents
      { holder: holder, index: holder-count }
      document-hash
    )
    
    ;; Update counters
    (increment-holder-doc-count holder)
    (increment-issuer-document-count tx-sender)
    (increment-total-documents)
    
    (ok document-hash)
  )
)

;; Mark a document as lost
(define-public (mark-as-lost (document-hash (buff 32)))
  (begin
    (asserts! (var-get is-initialized) err-not-initialized)
    (match (map-get? documents document-hash)
      doc-data
        (begin
          (asserts! (is-eq (get holder doc-data) tx-sender) err-not-document-holder)
          (asserts! (is-eq (get status doc-data) status-active) err-already-lost)
          (map-set documents
            document-hash
            (merge doc-data
              {
                status: status-lost,
                lost-reported-at: (some stacks-block-height),
                lost-reported-by: (some tx-sender)
              }
            )
          )
          (ok true)
        )
      err-not-found
    )
  )
)

;; Revoke a document
(define-public (revoke-document (document-hash (buff 32)) (reason (string-ascii 256)))
  (begin
    (asserts! (var-get is-initialized) err-not-initialized)
    (match (map-get? documents document-hash)
      doc-data
        (begin
          (asserts! (or (is-eq (get issuer doc-data) tx-sender) (is-contract-admin tx-sender)) err-not-authorized)
          (asserts! (not (is-eq (get status doc-data) status-revoked)) err-already-revoked)
          (map-set documents
            document-hash
            (merge doc-data
              {
                status: status-revoked,
                revoked-at: (some stacks-block-height),
                revoked-by: (some tx-sender),
                revocation-reason: (some reason)
              }
            )
          )
          (ok true)
        )
      err-not-found
    )
  )
)

;; Verify a document and log the verification attempt
(define-public (verify-document (document-hash (buff 32)))
  (match (map-get? documents document-hash)
    doc-data
      (begin
        (map-set verification-log
          { document-hash: document-hash, verifier: tx-sender, block: stacks-block-height }
          {
            verified-at: stacks-block-height,
            status-at-verification: (get status doc-data)
          }
        )
        (ok doc-data)
      )
    err-not-found
  )
)

;; Update contract admin
(define-public (update-admin (new-admin principal))
  (begin
    (asserts! (is-contract-admin tx-sender) err-owner-only)
    (var-set contract-admin new-admin)
    (ok true)
  )
)

;; Read-only Functions

;; Get document information
(define-read-only (get-document-info (document-hash (buff 32)))
  (map-get? documents document-hash)
)

;; Check if principal is authorized issuer
(define-read-only (check-authorized-issuer (issuer principal))
  (is-authorized-issuer issuer)
)

;; Get issuer information
(define-read-only (get-issuer-info (issuer principal))
  (map-get? authorized-issuers issuer)
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  {
    total-documents: (var-get total-documents),
    total-issuers: (var-get total-issuers),
    is-initialized: (var-get is-initialized),
    contract-admin: (var-get contract-admin)
  }
)

;; Get holder's document by index
(define-read-only (get-holder-document (holder principal) (index uint))
  (map-get? holder-documents { holder: holder, index: index })
)

;; Get total documents for holder
(define-read-only (get-holder-document-total (holder principal))
  (get-holder-doc-count holder)
)

;; Check document status
(define-read-only (get-document-status (document-hash (buff 32)))
  (match (map-get? documents document-hash)
    doc-data (some (get status doc-data))
    none
  )
)

;; Check if document is active
(define-read-only (is-document-active (document-hash (buff 32)))
  (match (map-get? documents document-hash)
    doc-data (is-eq (get status doc-data) status-active)
    false
  )
)

;; Check if document is lost
(define-read-only (is-document-lost (document-hash (buff 32)))
  (match (map-get? documents document-hash)
    doc-data (is-eq (get status doc-data) status-lost)
    false
  )
)

;; Check if document is revoked
(define-read-only (is-document-revoked (document-hash (buff 32)))
  (match (map-get? documents document-hash)
    doc-data (is-eq (get status doc-data) status-revoked)
    false
  )
)

;; Get current admin
(define-read-only (get-admin)
  (var-get contract-admin)
)

;; Check if contract is initialized
(define-read-only (is-contract-initialized)
  (var-get is-initialized)
)

;; title: document-verification
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

