;; title: ChemSafe
;; version: 1.0.0
;; summary: Supply chain protocol for chemical product safety and compliance
;; description: Tokenizes chemical product data, proving on-chain safety and proper handling compliance

;; traits
;;

;; token definitions
;; Each chemical product batch is represented as a unique NFT
(define-non-fungible-token chemical-batch uint)

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-batch-not-found (err u102))
(define-constant err-batch-already-exists (err u103))
(define-constant err-invalid-handler (err u104))
(define-constant err-invalid-status (err u105))
(define-constant err-compliance-failed (err u106))
(define-constant err-batch-recalled (err u107))

;; Hazard levels
(define-constant hazard-low u1)
(define-constant hazard-medium u2)
(define-constant hazard-high u3)
(define-constant hazard-critical u4)

;; Compliance status
(define-constant status-pending u0)
(define-constant status-approved u1)
(define-constant status-rejected u2)
(define-constant status-recalled u3)

;; data vars
(define-data-var batch-nonce uint u0)
(define-data-var total-compliant-batches uint u0)
(define-data-var total-handlers uint u0)

;; data maps

;; Chemical batch information
(define-map chemical-batches
    uint
    {
        product-name: (string-ascii 64),
        cas-number: (string-ascii 20),
        hazard-level: uint,
        manufacturer: principal,
        production-date: uint,
        expiry-date: uint,
        quantity: uint,
        unit: (string-ascii 10),
        compliance-status: uint,
        current-handler: principal,
        is-recalled: bool,
        safety-data-hash: (buff 32)
    }
)

;; Certified handlers registry
(define-map certified-handlers
    principal
    {
        name: (string-ascii 64),
        certification-level: uint,
        certified-until: uint,
        is-active: bool,
        batches-handled: uint
    }
)

;; Handling history for each batch
(define-map handling-history
    { batch-id: uint, entry-index: uint }
    {
        handler: principal,
        action: (string-ascii 32),
        timestamp: uint,
        location: (string-ascii 64),
        temperature: int,
        notes: (string-ascii 128)
    }
)

;; Track number of history entries per batch
(define-map batch-history-count uint uint)

;; Compliance certifications
(define-map compliance-certifications
    uint
    {
        certifier: principal,
        certification-date: uint,
        expiry-date: uint,
        certificate-hash: (buff 32),
        standards-met: (string-ascii 64)
    }
)

;; public functions

;; Register a new certified handler
(define-public (register-handler
    (handler principal)
    (name (string-ascii 64))
    (certification-level uint)
    (valid-until uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (and (>= certification-level u1) (<= certification-level u4)) err-invalid-status)
        (map-set certified-handlers handler {
            name: name,
            certification-level: certification-level,
            certified-until: valid-until,
            is-active: true,
            batches-handled: u0
        })
        (var-set total-handlers (+ (var-get total-handlers) u1))
        (ok true)
    )
)

;; Deactivate a handler
(define-public (deactivate-handler (handler principal))
    (let ((handler-data (unwrap! (map-get? certified-handlers handler) err-invalid-handler)))
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set certified-handlers handler (merge handler-data { is-active: false }))
        (ok true)
    )
)

;; Create a new chemical batch
(define-public (create-batch
    (product-name (string-ascii 64))
    (cas-number (string-ascii 20))
    (hazard-level uint)
    (production-date uint)
    (expiry-date uint)
    (quantity uint)
    (unit (string-ascii 10))
    (safety-data-hash (buff 32)))
    (let (
        (batch-id (+ (var-get batch-nonce) u1))
        (caller tx-sender)
    )
        ;; Verify caller is a certified handler
        (asserts! (is-valid-handler caller) err-not-authorized)
        ;; Verify hazard level is valid
        (asserts! (and (>= hazard-level u1) (<= hazard-level u4)) err-invalid-status)

        ;; Mint the NFT for this batch
        (try! (nft-mint? chemical-batch batch-id caller))

        ;; Store batch information
        (map-set chemical-batches batch-id {
            product-name: product-name,
            cas-number: cas-number,
            hazard-level: hazard-level,
            manufacturer: caller,
            production-date: production-date,
            expiry-date: expiry-date,
            quantity: quantity,
            unit: unit,
            compliance-status: status-pending,
            current-handler: caller,
            is-recalled: false,
            safety-data-hash: safety-data-hash
        })

        ;; Initialize history count
        (map-set batch-history-count batch-id u0)

        ;; Update nonce
        (var-set batch-nonce batch-id)

        ;; Record creation in history
        (try! (record-handling batch-id "created" "" 0 "Initial batch creation"))

        (ok batch-id)
    )
)

;; Transfer batch custody to another handler
(define-public (transfer-custody
    (batch-id uint)
    (new-handler principal)
    (location (string-ascii 64))
    (temperature int)
    (notes (string-ascii 128)))
    (let (
        (batch-data (unwrap! (map-get? chemical-batches batch-id) err-batch-not-found))
        (caller tx-sender)
    )
        ;; Verify caller is current handler
        (asserts! (is-eq caller (get current-handler batch-data)) err-not-authorized)
        ;; Verify new handler is certified
        (asserts! (is-valid-handler new-handler) err-invalid-handler)
        ;; Verify batch is not recalled
        (asserts! (not (get is-recalled batch-data)) err-batch-recalled)
        ;; Verify new handler has sufficient certification for hazard level
        (asserts! (handler-can-handle-hazard new-handler (get hazard-level batch-data)) err-not-authorized)

        ;; Transfer NFT
        (try! (nft-transfer? chemical-batch batch-id caller new-handler))

        ;; Update batch data
        (map-set chemical-batches batch-id (merge batch-data { current-handler: new-handler }))

        ;; Update handler stats
        (update-handler-stats new-handler)

        ;; Record transfer in history
        (try! (record-handling batch-id "transferred" location temperature notes))

        (ok true)
    )
)

;; Record a handling event (storage, transport, processing)
(define-public (record-handling
    (batch-id uint)
    (action (string-ascii 32))
    (location (string-ascii 64))
    (temperature int)
    (notes (string-ascii 128)))
    (let (
        (batch-data (unwrap! (map-get? chemical-batches batch-id) err-batch-not-found))
        (history-count (default-to u0 (map-get? batch-history-count batch-id)))
        (caller tx-sender)
    )
        ;; Verify caller is current handler or contract (for internal calls)
        (asserts! (or
            (is-eq caller (get current-handler batch-data))
            (is-eq caller (as-contract tx-sender))
        ) err-not-authorized)

        ;; Record history entry
        (map-set handling-history
            { batch-id: batch-id, entry-index: history-count }
            {
                handler: (get current-handler batch-data),
                action: action,
                timestamp: stacks-block-height,
                location: location,
                temperature: temperature,
                notes: notes
            }
        )

        ;; Update history count
        (map-set batch-history-count batch-id (+ history-count u1))

        (ok true)
    )
)

;; Certify compliance for a batch
(define-public (certify-compliance
    (batch-id uint)
    (certificate-hash (buff 32))
    (standards-met (string-ascii 64))
    (valid-for-blocks uint))
    (let (
        (batch-data (unwrap! (map-get? chemical-batches batch-id) err-batch-not-found))
        (caller tx-sender)
    )
        ;; Only contract owner or authorized certifiers can certify
        (asserts! (is-eq caller contract-owner) err-owner-only)
        ;; Batch must not be recalled
        (asserts! (not (get is-recalled batch-data)) err-batch-recalled)

        ;; Store certification
        (map-set compliance-certifications batch-id {
            certifier: caller,
            certification-date: stacks-block-height,
            expiry-date: (+ stacks-block-height valid-for-blocks),
            certificate-hash: certificate-hash,
            standards-met: standards-met
        })

        ;; Update batch compliance status
        (map-set chemical-batches batch-id (merge batch-data { compliance-status: status-approved }))

        ;; Update global counter
        (var-set total-compliant-batches (+ (var-get total-compliant-batches) u1))

        ;; Record in history
        (try! (record-handling batch-id "certified" "" 0 standards-met))

        (ok true)
    )
)

;; Reject compliance for a batch
(define-public (reject-compliance (batch-id uint) (reason (string-ascii 128)))
    (let ((batch-data (unwrap! (map-get? chemical-batches batch-id) err-batch-not-found)))
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set chemical-batches batch-id (merge batch-data { compliance-status: status-rejected }))
        (try! (record-handling batch-id "rejected" "" 0 reason))
        (ok true)
    )
)

;; Recall a batch
(define-public (recall-batch (batch-id uint) (reason (string-ascii 128)))
    (let ((batch-data (unwrap! (map-get? chemical-batches batch-id) err-batch-not-found)))
        (asserts! (or (is-eq tx-sender contract-owner) (is-eq tx-sender (get manufacturer batch-data))) err-not-authorized)
        (map-set chemical-batches batch-id (merge batch-data {
            is-recalled: true,
            compliance-status: status-recalled
        }))
        (try! (record-handling batch-id "recalled" "" 0 reason))
        (ok true)
    )
)

;; Update batch quantity (for partial consumption/distribution)
(define-public (update-quantity (batch-id uint) (new-quantity uint) (reason (string-ascii 128)))
    (let ((batch-data (unwrap! (map-get? chemical-batches batch-id) err-batch-not-found)))
        (asserts! (is-eq tx-sender (get current-handler batch-data)) err-not-authorized)
        (asserts! (not (get is-recalled batch-data)) err-batch-recalled)
        (map-set chemical-batches batch-id (merge batch-data { quantity: new-quantity }))
        (try! (record-handling batch-id "quantity-updated" "" 0 reason))
        (ok true)
    )
)

;; read only functions

;; Get batch information
(define-read-only (get-batch-info (batch-id uint))
    (map-get? chemical-batches batch-id)
)

;; Get handler information
(define-read-only (get-handler-info (handler principal))
    (map-get? certified-handlers handler)
)

;; Get compliance certification for a batch
(define-read-only (get-compliance-certification (batch-id uint))
    (map-get? compliance-certifications batch-id)
)

;; Get handling history entry
(define-read-only (get-history-entry (batch-id uint) (entry-index uint))
    (map-get? handling-history { batch-id: batch-id, entry-index: entry-index })
)

;; Get number of history entries for a batch
(define-read-only (get-history-count (batch-id uint))
    (default-to u0 (map-get? batch-history-count batch-id))
)

;; Check if batch is compliant (approved and not expired)
(define-read-only (is-batch-compliant (batch-id uint))
    (let (
        (batch-data (map-get? chemical-batches batch-id))
        (cert-data (map-get? compliance-certifications batch-id))
    )
        (match batch-data
            batch (match cert-data
                cert (and
                    (is-eq (get compliance-status batch) status-approved)
                    (not (get is-recalled batch))
                    (< stacks-block-height (get expiry-date cert))
                )
                false
            )
            false
        )
    )
)

;; Check if a handler is valid (certified and active)
(define-read-only (is-valid-handler (handler principal))
    (match (map-get? certified-handlers handler)
        handler-data (and
            (get is-active handler-data)
            (< stacks-block-height (get certified-until handler-data))
        )
        false
    )
)

;; Check if handler can handle a specific hazard level
(define-read-only (handler-can-handle-hazard (handler principal) (hazard-level uint))
    (match (map-get? certified-handlers handler)
        handler-data (>= (get certification-level handler-data) hazard-level)
        false
    )
)

;; Get batch owner (NFT owner)
(define-read-only (get-batch-owner (batch-id uint))
    (nft-get-owner? chemical-batch batch-id)
)

;; Get total number of batches created
(define-read-only (get-total-batches)
    (var-get batch-nonce)
)

;; Get total compliant batches
(define-read-only (get-total-compliant-batches)
    (var-get total-compliant-batches)
)

;; Get total registered handlers
(define-read-only (get-total-handlers)
    (var-get total-handlers)
)

;; Check if batch is expired
(define-read-only (is-batch-expired (batch-id uint))
    (match (map-get? chemical-batches batch-id)
        batch-data (> stacks-block-height (get expiry-date batch-data))
        true
    )
)

;; Get batch safety summary
(define-read-only (get-batch-safety-summary (batch-id uint))
    (match (map-get? chemical-batches batch-id)
        batch-data (ok {
            hazard-level: (get hazard-level batch-data),
            is-compliant: (is-batch-compliant batch-id),
            is-recalled: (get is-recalled batch-data),
            is-expired: (is-batch-expired batch-id),
            current-handler: (get current-handler batch-data)
        })
        err-batch-not-found
    )
)

;; private functions

;; Update handler statistics
(define-private (update-handler-stats (handler principal))
    (match (map-get? certified-handlers handler)
        handler-data (map-set certified-handlers handler
            (merge handler-data { batches-handled: (+ (get batches-handled handler-data) u1) })
        )
        false
    )
)
