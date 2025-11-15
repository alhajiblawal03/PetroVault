;; PetroVault - Decentralized Storage and Verification of Geological Survey Data and Drilling Reports
;; This contract enables secure, immutable storage and cryptographic verification of petroleum industry data

;; Error codes
(define-constant ERR_OWNER_ONLY (err u100))
(define-constant ERR_NOT_AUTHORIZED (err u101))
(define-constant ERR_DOCUMENT_NOT_FOUND (err u102))
(define-constant ERR_INVALID_HASH (err u103))
(define-constant ERR_ALREADY_VERIFIED (err u104))
(define-constant ERR_INVALID_STATUS (err u105))
(define-constant ERR_UNAUTHORIZED_VERIFIER (err u106))

;; Contract owner and constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant MAX_DOCUMENTS u10000)
(define-constant DOCUMENT_PENDING u0)
(define-constant DOCUMENT_VERIFIED u1)
(define-constant DOCUMENT_REJECTED u2)

;; Data structures
;; Document record stores geological and drilling data with verification metadata
(define-map documents
  uint
  {
    id: uint,
    submitter: principal,
    document-type: (string-ascii 50),
    location: (string-ascii 100),
    hash: (buff 32),
    timestamp: uint,
    status: uint,
    verifier: (optional principal),
    verification-timestamp: (optional uint),
    metadata: (string-ascii 500)
  }
)

;; Track total documents submitted
(define-data-var document-count uint u0)

;; Track authorized verifiers
(define-map authorized-verifiers principal bool)

;; Initialize contract owner as first verifier
(map-set authorized-verifiers CONTRACT_OWNER true)

;; Read-only function to get document count
(define-read-only (get-document-count)
  (ok (var-get document-count))
)

;; Read-only function to retrieve a document by ID
(define-read-only (get-document (doc-id uint))
  (match (map-get? documents doc-id)
    document (ok document)
    (err ERR_DOCUMENT_NOT_FOUND)
  )
)

;; Read-only function to verify document authenticity
(define-read-only (verify-document-authenticity (doc-id uint) (provided-hash (buff 32)))
  (match (map-get? documents doc-id)
    document
      (ok (is-eq (get hash document) provided-hash))
    (err ERR_DOCUMENT_NOT_FOUND)
  )
)

;; Read-only function to check if a verifier is authorized
(define-read-only (is-authorized-verifier (verifier principal))
  (match (map-get? authorized-verifiers verifier)
    authorized authorized
    false
  )
)

;; Public function to submit geological or drilling survey data
(define-public (submit-document
  (document-type (string-ascii 50))
  (location (string-ascii 100))
  (data-hash (buff 32))
  (metadata (string-ascii 500)))
  (let
    (
      (doc-id (var-get document-count))
      (current-time block-height)
    )
    (asserts! (is-eq (var-get document-count) (var-get document-count)) (err u1))
    (map-set documents doc-id
      {
        id: doc-id,
        submitter: tx-sender,
        document-type: document-type,
        location: location,
        hash: data-hash,
        timestamp: current-time,
        status: DOCUMENT_PENDING,
        verifier: none,
        verification-timestamp: none,
        metadata: metadata
      }
    )
    (var-set document-count (+ doc-id u1))
    (ok doc-id)
  )
)

;; Public function to authorize a verifier (owner only)
(define-public (add-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_OWNER_ONLY)
    (map-set authorized-verifiers verifier true)
    (ok true)
  )
)

;; Public function to revoke verifier authorization (owner only)
(define-public (remove-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_OWNER_ONLY)
    (map-set authorized-verifiers verifier false)
    (ok true)
  )
)

;; Public function to verify document authenticity and validity
(define-public (verify-document (doc-id uint) (verified-hash (buff 32)))
  (let
    (
      (document (unwrap! (map-get? documents doc-id) ERR_DOCUMENT_NOT_FOUND))
      (is-verifier (unwrap! (map-get? authorized-verifiers tx-sender) ERR_UNAUTHORIZED_VERIFIER))
      (current-time block-height)
    )
    (asserts! is-verifier ERR_UNAUTHORIZED_VERIFIER)
    (asserts! (is-eq (get status document) DOCUMENT_PENDING) ERR_ALREADY_VERIFIED)
    (asserts! (is-eq (get hash document) verified-hash) ERR_INVALID_HASH)
    (map-set documents doc-id
      (merge document
        {
          status: DOCUMENT_VERIFIED,
          verifier: (some tx-sender),
          verification-timestamp: (some current-time)
        }
      )
    )
    (ok true)
  )
)

;; Public function to reject a document with a reason
(define-public (reject-document (doc-id uint))
  (let
    (
      (document (unwrap! (map-get? documents doc-id) ERR_DOCUMENT_NOT_FOUND))
      (is-verifier (unwrap! (map-get? authorized-verifiers tx-sender) ERR_UNAUTHORIZED_VERIFIER))
      (current-time block-height)
    )
    (asserts! is-verifier ERR_UNAUTHORIZED_VERIFIER)
    (asserts! (is-eq (get status document) DOCUMENT_PENDING) ERR_INVALID_STATUS)
    (map-set documents doc-id
      (merge document
        {
          status: DOCUMENT_REJECTED,
          verifier: (some tx-sender),
          verification-timestamp: (some current-time)
        }
      )
    )
    (ok true)
  )
)

;; Read-only function to check document status
(define-read-only (get-document-status (doc-id uint))
  (match (map-get? documents doc-id)
    document
      (ok (get status document))
    (err ERR_DOCUMENT_NOT_FOUND)
  )
)

;; Read-only function to retrieve documents by submitter
(define-read-only (get-submitter (doc-id uint))
  (match (map-get? documents doc-id)
    document
      (ok (get submitter document))
    (err ERR_DOCUMENT_NOT_FOUND)
  )
)

;; Read-only function to get document hash
(define-read-only (get-document-hash (doc-id uint))
  (match (map-get? documents doc-id)
    document
      (ok (get hash document))
    (err ERR_DOCUMENT_NOT_FOUND)
  )
)

;; Read-only function to verify document was verified by authorized verifier
(define-read-only (get-verifier-info (doc-id uint))
  (match (map-get? documents doc-id)
    document
      (ok {
        verifier: (get verifier document),
        verification-timestamp: (get verification-timestamp document)
      })
    (err ERR_DOCUMENT_NOT_FOUND)
  )
)