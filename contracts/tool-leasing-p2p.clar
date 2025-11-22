;; P2P Manufacturing Tool Leasing
;; This contract creates a decentralized marketplace for leasing manufacturing equipment.
;; Tool owners list their assets, lessees can book them, and payments are held in escrow
;; until the lease period is successfully completed.

;; --- Constants and Errors ---
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_TOOL_NOT_FOUND (err u101))
(define-constant ERR_LEASE_NOT_FOUND (err u102))
(define-constant ERR_INSUFFICIENT_FUNDS (err u103))
(define-constant ERR_LEASE_PERIOD_INVALID (err u104))
(define-constant ERR_TOOL_UNAVAILABLE (err u105))
(define-constant ERR_LEASE_NOT_ACTIVE (err u106))
(define-constant ERR_LEASE_NOT_COMPLETED (err u107))
(define-constant ERR_FUNDS_ALREADY_CLAIMED (err u108))

;; --- Data Maps and Variables ---
(define-data-var last-tool-id uint u0)
(define-data-var last-lease-id uint u0)

;; Stores details about each leasable tool
(define-map tools uint {
  owner: principal,
  name: (string-ascii 64),
  description: (string-utf8 256),
  daily-rate: uint, ;; in uSTX
  is-listed: bool
})

;; Stores details of each lease agreement and its status
(define-map leases uint {
  tool-id: uint,
  lessee: principal,
  start-block: uint,
  end-block: uint,
  total-cost: uint,
  status: (string-ascii 16) ;; "booked", "active", "completed", "disputed"
})

;; --- Core Functions ---

;; Register a new tool for leasing
(define-public (register-tool (name (string-ascii 64)) (description (string-utf8 256)) (daily-rate uint))
  (let ((tool-id (+ u1 (var-get last-tool-id))))
    (map-set tools tool-id {
      owner: tx-sender,
      name: name,
      description: description,
      daily-rate: daily-rate,
      is-listed: true
    })
    (var-set last-tool-id tool-id)
    (ok tool-id)
  )
)

;; Update the listing status of a tool
(define-public (set-tool-listing-status (tool-id uint) (is-listed bool))
  (let ((tool (unwrap! (map-get? tools tool-id) ERR_TOOL_NOT_FOUND)))
    (asserts! (is-eq tx-sender (get owner tool)) ERR_UNAUTHORIZED)
    (map-set tools tool-id (merge tool { is-listed: is-listed }))
    (ok true)
  )
)

;; Create a lease agreement and pay into escrow
(define-public (create-lease-agreement (tool-id uint) (lease-duration-in-blocks uint))
  (let ((tool (unwrap! (map-get? tools tool-id) ERR_TOOL_NOT_FOUND)))
    (asserts! (get is-listed tool) ERR_TOOL_UNAVAILABLE)
    (asserts! (> lease-duration-in-blocks u0) ERR_LEASE_PERIOD_INVALID)

    (let
      (
        (lease-id (+ u1 (var-get last-lease-id)))
        (start-block (+ block-height u1))
        (end-block (+ block-height lease-duration-in-blocks))
        (num-days (/ lease-duration-in-blocks u144)) ;; Approx. number of days
        (total-cost (* (+ num-days u1) (get daily-rate tool)))
      )
      (asserts! (>= (stx-get-balance tx-sender) total-cost) ERR_INSUFFICIENT_FUNDS)
      (try! (stx-transfer? total-cost tx-sender (as-contract tx-sender)))

      (map-set leases lease-id {
        tool-id: tool-id,
        lessee: tx-sender,
        start-block: start-block,
        end-block: end-block,
        total-cost: total-cost,
        status: "booked"
      })
      (var-set last-lease-id lease-id)
      (print { message: "Lease created and funded", lease-id: lease-id, total-cost: total-cost })
      (ok lease-id)
    )
  )
)

;; Mark a lease as completed (callable by lessee after lease period ends)
(define-public (confirm-lease-completion (lease-id uint))
  (let ((lease (unwrap! (map-get? leases lease-id) ERR_LEASE_NOT_FOUND)))
    (asserts! (is-eq tx-sender (get lessee lease)) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status lease) "booked") ERR_LEASE_NOT_ACTIVE) ;; Can add more complex status logic
    (asserts! (>= block-height (get end-block lease)) ERR_LEASE_NOT_COMPLETED)

    (map-set leases lease-id (merge lease { status: "completed" }))
    (ok true)
  )
)

;; Owner claims the escrowed funds after successful completion
(define-public (claim-payment (lease-id uint))
  (let
    (
      (lease (unwrap! (map-get? leases lease-id) ERR_LEASE_NOT_FOUND))
      (tool (unwrap! (map-get? tools (get tool-id lease)) ERR_TOOL_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender (get owner tool)) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status lease) "completed") ERR_LEASE_NOT_COMPLETED)

    (let ((payment-amount (get total-cost lease)))
      (try! (as-contract (stx-transfer? payment-amount tx-sender (get owner tool))))
      ;; Prevent double-claiming
      (map-set leases lease-id (merge lease { status: "claimed" }))
      (ok payment-amount)
    )
  )
)


;; --- Read-Only Functions ---
(define-read-only (get-tool-details (tool-id uint))
  (map-get? tools tool-id)
)

(define-read-only (get-lease-details (lease-id uint))
  (map-get? leases lease-id)
)

(define-read-only (get-lease-status (lease-id uint))
  (match (map-get? leases lease-id)
    lease (ok (get status lease))
    (err ERR_LEASE_NOT_FOUND)
  )
)