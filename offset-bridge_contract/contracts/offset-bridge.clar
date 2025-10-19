;; title: offset-bridge
;; version: 1.0.0
;; summary: A smart contract connecting traditional carbon registries with blockchain-based trading systems
;; description: This contract enables the bridging of carbon credits from traditional registries (like Verra, Gold Standard)
;; to the blockchain, allowing for transparent tracking, trading, and retirement of carbon offsets.

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-credit-not-found (err u102))
(define-constant err-already-retired (err u103))
(define-constant err-already-bridged (err u104))
(define-constant err-invalid-amount (err u105))
(define-constant err-insufficient-balance (err u106))
(define-constant err-registry-not-approved (err u107))
(define-constant err-transfer-failed (err u108))

;; data vars
(define-data-var next-credit-id uint u1)
(define-data-var total-bridged-credits uint u0)
(define-data-var total-retired-credits uint u0)

;; data maps

;; Track approved carbon registries
(define-map approved-registries
  principal
  {
    name: (string-ascii 50),
    active: bool
  }
)

;; Track individual carbon credits
(define-map carbon-credits
  uint ;; credit-id
  {
    registry: principal,
    registry-credit-id: (string-ascii 100),
    vintage-year: uint,
    amount: uint,
    project-name: (string-ascii 100),
    credit-type: (string-ascii 50),
    owner: principal,
    retired: bool,
    bridged-at-block: uint
  }
)

;; Track user balances by credit type
(define-map user-balances
  { owner: principal, credit-type: (string-ascii 50) }
  uint
)

;; Track retired credits for transparency
(define-map retirement-records
  uint ;; retirement-id
  {
    credit-id: uint,
    retired-by: principal,
    retired-at-block: uint,
    amount: uint,
    beneficiary: (optional (string-ascii 100))
  }
)

(define-data-var next-retirement-id uint u1)

;; Authorization for registry operators
(define-map registry-operators
  { registry: principal, operator: principal }
  bool
)

;; public functions

;; Add or update an approved carbon registry (owner only)
(define-public (add-registry (registry principal) (name (string-ascii 50)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set approved-registries registry { name: name, active: true }))
  )
)

;; Deactivate a registry (owner only)
(define-public (deactivate-registry (registry principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (match (map-get? approved-registries registry)
      registry-data (ok (map-set approved-registries registry (merge registry-data { active: false })))
      err-registry-not-approved
    )
  )
)

;; Add a registry operator
(define-public (add-registry-operator (registry principal) (operator principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set registry-operators { registry: registry, operator: operator } true))
  )
)

;; Bridge carbon credits from traditional registry to blockchain
(define-public (bridge-carbon-credit
    (registry-credit-id (string-ascii 100))
    (vintage-year uint)
    (amount uint)
    (project-name (string-ascii 100))
    (credit-type (string-ascii 50))
    (beneficiary principal))
  (let
    (
      (credit-id (var-get next-credit-id))
      (registry tx-sender)
      (current-block stacks-block-height)
    )
    ;; Verify registry is approved
    (asserts! (is-registry-approved registry) err-registry-not-approved)
    (asserts! (> amount u0) err-invalid-amount)

    ;; Create the carbon credit record
    (map-set carbon-credits credit-id {
      registry: registry,
      registry-credit-id: registry-credit-id,
      vintage-year: vintage-year,
      amount: amount,
      project-name: project-name,
      credit-type: credit-type,
      owner: beneficiary,
      retired: false,
      bridged-at-block: current-block
    })

    ;; Update user balance
    (map-set user-balances
      { owner: beneficiary, credit-type: credit-type }
      (+ (get-balance beneficiary credit-type) amount)
    )

    ;; Update counters
    (var-set next-credit-id (+ credit-id u1))
    (var-set total-bridged-credits (+ (var-get total-bridged-credits) amount))

    (ok credit-id)
  )
)

;; Transfer carbon credits to another user
(define-public (transfer-credits (credit-id uint) (amount uint) (recipient principal))
  (let
    (
      (credit (unwrap! (map-get? carbon-credits credit-id) err-credit-not-found))
      (sender-balance (get-balance tx-sender (get credit-type credit)))
    )
    ;; Verify ownership and amount
    (asserts! (is-eq (get owner credit) tx-sender) err-not-authorized)
    (asserts! (not (get retired credit)) err-already-retired)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= (get amount credit) amount) err-insufficient-balance)

    ;; Update credit ownership if transferring full amount
    (if (is-eq amount (get amount credit))
      (map-set carbon-credits credit-id (merge credit { owner: recipient }))
      true ;; Partial transfers would require splitting credits
    )

    ;; Update balances
    (map-set user-balances
      { owner: tx-sender, credit-type: (get credit-type credit) }
      (- sender-balance amount)
    )
    (map-set user-balances
      { owner: recipient, credit-type: (get credit-type credit) }
      (+ (get-balance recipient (get credit-type credit)) amount)
    )

    (ok true)
  )
)

;; Retire carbon credits (permanent removal from circulation)
(define-public (retire-credits
    (credit-id uint)
    (amount uint)
    (beneficiary (optional (string-ascii 100))))
  (let
    (
      (credit (unwrap! (map-get? carbon-credits credit-id) err-credit-not-found))
      (retirement-id (var-get next-retirement-id))
      (sender-balance (get-balance tx-sender (get credit-type credit)))
    )
    ;; Verify ownership and status
    (asserts! (is-eq (get owner credit) tx-sender) err-not-authorized)
    (asserts! (not (get retired credit)) err-already-retired)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= (get amount credit) amount) err-insufficient-balance)

    ;; Mark credit as retired if retiring full amount
    (if (is-eq amount (get amount credit))
      (map-set carbon-credits credit-id (merge credit { retired: true }))
      true ;; Partial retirements would require splitting
    )

    ;; Record retirement
    (map-set retirement-records retirement-id {
      credit-id: credit-id,
      retired-by: tx-sender,
      retired-at-block: stacks-block-height,
      amount: amount,
      beneficiary: beneficiary
    })

    ;; Update balances and counters
    (map-set user-balances
      { owner: tx-sender, credit-type: (get credit-type credit) }
      (- sender-balance amount)
    )
    (var-set next-retirement-id (+ retirement-id u1))
    (var-set total-retired-credits (+ (var-get total-retired-credits) amount))

    (ok retirement-id)
  )
)

;; read only functions

;; Check if a registry is approved and active
(define-read-only (is-registry-approved (registry principal))
  (match (map-get? approved-registries registry)
    registry-data (get active registry-data)
    false
  )
)

;; Get registry details
(define-read-only (get-registry-info (registry principal))
  (map-get? approved-registries registry)
)

;; Get carbon credit details
(define-read-only (get-credit-info (credit-id uint))
  (map-get? carbon-credits credit-id)
)

;; Get user balance for a specific credit type
(define-read-only (get-balance (owner principal) (credit-type (string-ascii 50)))
  (default-to u0 (map-get? user-balances { owner: owner, credit-type: credit-type }))
)

;; Get retirement record
(define-read-only (get-retirement-info (retirement-id uint))
  (map-get? retirement-records retirement-id)
)

;; Get total bridged credits
(define-read-only (get-total-bridged)
  (ok (var-get total-bridged-credits))
)

;; Get total retired credits
(define-read-only (get-total-retired)
  (ok (var-get total-retired-credits))
)

;; Get next credit ID
(define-read-only (get-next-credit-id)
  (ok (var-get next-credit-id))
)

;; Check if an operator is authorized for a registry
(define-read-only (is-registry-operator (registry principal) (operator principal))
  (default-to false (map-get? registry-operators { registry: registry, operator: operator }))
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  (ok {
    total-bridged: (var-get total-bridged-credits),
    total-retired: (var-get total-retired-credits),
    next-credit-id: (var-get next-credit-id),
    next-retirement-id: (var-get next-retirement-id)
  })
)
