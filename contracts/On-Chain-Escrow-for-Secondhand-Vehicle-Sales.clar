(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-invalid-escrow (err u102))
(define-constant err-insufficient-funds (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-invalid-state (err u105))
(define-constant err-inspection-failed (err u106))
(define-constant err-dispute-active (err u107))

(define-constant event-escrow-created "escrow_created")
(define-constant event-seller-confirmed "seller_confirmed")
(define-constant event-inspection-completed "inspection_completed")
(define-constant event-dispute-initiated "dispute_initiated")
(define-constant event-dispute-resolved "dispute_resolved")
(define-constant event-payment-released "payment_released")
(define-constant event-buyer-refunded "buyer_refunded")

(define-map escrows
  { escrow-id: uint }
  {
    buyer: principal,
    seller: principal,
    inspector: principal,
    amount: uint,
    vin: (string-ascii 17),
    make: (string-ascii 50),
    model: (string-ascii 50),
    year: uint,
    state: (string-ascii 20),
    inspection-stage: uint,
    created-at: uint,
    dispute-deadline: uint
  }
)

(define-map inspection-reports
  { escrow-id: uint, stage: uint }
  {
    inspector: principal,
    passed: bool,
    report: (string-ascii 500),
    timestamp: uint
  }
)

(define-map disputes
  { escrow-id: uint }
  {
    initiator: principal,
    reason: (string-ascii 200),
    resolved: bool,
    resolution: (string-ascii 200),
    created-at: uint
  }
)

(define-data-var next-escrow-id uint u1)
(define-data-var contract-fee-percentage uint u250)

(define-public (create-escrow 
  (seller principal) 
  (inspector principal) 
  (vin (string-ascii 17))
  (make (string-ascii 50))
  (model (string-ascii 50))
  (year uint)
  (amount uint))
  (let ((escrow-id (var-get next-escrow-id)))
    (asserts! (> amount u0) err-insufficient-funds)
    (asserts! (> year u1900) err-invalid-escrow)
    (asserts! (is-none (map-get? escrows { escrow-id: escrow-id })) err-already-exists)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (map-set escrows
      { escrow-id: escrow-id }
      {
        buyer: tx-sender,
        seller: seller,
        inspector: inspector,
        amount: amount,
        vin: vin,
        make: make,
        model: model,
        year: year,
        state: "created",
        inspection-stage: u0,
        created-at: stacks-block-height,
        dispute-deadline: (+ stacks-block-height u1440)
      }
    )
    (var-set next-escrow-id (+ escrow-id u1))
    (ok escrow-id)
  )
)

(define-public (seller-confirm-details (escrow-id uint))
  (let ((escrow (unwrap! (map-get? escrows { escrow-id: escrow-id }) err-invalid-escrow)))
    (asserts! (is-eq tx-sender (get seller escrow)) err-not-authorized)
    (asserts! (is-eq (get state escrow) "created") err-invalid-state)
    (map-set escrows
      { escrow-id: escrow-id }
      (merge escrow { state: "confirmed" })
    )
    (ok true)
  )
)

(define-public (conduct-inspection 
  (escrow-id uint) 
  (stage uint) 
  (passed bool) 
  (report (string-ascii 500)))
  (let ((escrow (unwrap! (map-get? escrows { escrow-id: escrow-id }) err-invalid-escrow)))
    (asserts! (is-eq tx-sender (get inspector escrow)) err-not-authorized)
    (asserts! (is-eq (get state escrow) "confirmed") err-invalid-state)
    (asserts! (is-eq stage (+ (get inspection-stage escrow) u1)) err-invalid-state)
    (asserts! (<= stage u3) err-invalid-state)
    (map-set inspection-reports
      { escrow-id: escrow-id, stage: stage }
      {
        inspector: tx-sender,
        passed: passed,
        report: report,
        timestamp: stacks-block-height
      }
    )
    (if passed
      (begin
        (map-set escrows
          { escrow-id: escrow-id }
          (merge escrow { 
            inspection-stage: stage,
            state: (if (is-eq stage u3) "inspected" "confirmed")
          })
        )
        (if (is-eq stage u3)
          (release-payment escrow-id)
          (ok true)
        )
      )
      (begin
        (map-set escrows
          { escrow-id: escrow-id }
          (merge escrow { state: "failed" })
        )
        (refund-buyer escrow-id)
      )
    )
  )
)

(define-private (release-payment (escrow-id uint))
  (let ((escrow (unwrap! (map-get? escrows { escrow-id: escrow-id }) err-invalid-escrow)))
    (let ((fee (/ (* (get amount escrow) (var-get contract-fee-percentage)) u10000))
          (seller-amount (- (get amount escrow) fee)))
      (try! (as-contract (stx-transfer? seller-amount tx-sender (get seller escrow))))
      (try! (as-contract (stx-transfer? fee tx-sender contract-owner)))
      (map-set escrows
        { escrow-id: escrow-id }
        (merge escrow { state: "completed" })
      )
      (ok true)
    )
  )
)

(define-private (refund-buyer (escrow-id uint))
  (let ((escrow (unwrap! (map-get? escrows { escrow-id: escrow-id }) err-invalid-escrow)))
    (try! (as-contract (stx-transfer? (get amount escrow) tx-sender (get buyer escrow))))
    (map-set escrows
      { escrow-id: escrow-id }
      (merge escrow { state: "refunded" })
    )
    (ok true)
  )
)

(define-public (initiate-dispute 
  (escrow-id uint) 
  (reason (string-ascii 200)))
  (let ((escrow (unwrap! (map-get? escrows { escrow-id: escrow-id }) err-invalid-escrow)))
    (asserts! (or (is-eq tx-sender (get buyer escrow)) (is-eq tx-sender (get seller escrow))) err-not-authorized)
    (asserts! (is-none (map-get? disputes { escrow-id: escrow-id })) err-already-exists)
    (asserts! (< stacks-block-height (get dispute-deadline escrow)) err-invalid-state)
    (map-set disputes
      { escrow-id: escrow-id }
      {
        initiator: tx-sender,
        reason: reason,
        resolved: false,
        resolution: "",
        created-at: stacks-block-height
      }
    )
    (map-set escrows
      { escrow-id: escrow-id }
      (merge escrow { state: "disputed" })
    )
    (ok true)
  )
)

(define-public (resolve-dispute 
  (escrow-id uint) 
  (resolution (string-ascii 200)) 
  (should-refund bool))
  (let ((dispute (unwrap! (map-get? disputes { escrow-id: escrow-id }) err-invalid-escrow))
        (escrow (unwrap! (map-get? escrows { escrow-id: escrow-id }) err-invalid-escrow)))
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (get resolved dispute)) err-invalid-state)
    (map-set disputes
      { escrow-id: escrow-id }
      (merge dispute { 
        resolved: true, 
        resolution: resolution 
      })
    )
    (if should-refund
      (try! (refund-buyer escrow-id))
      (try! (release-payment escrow-id))
    )
    (ok true)
  )
)

(define-read-only (get-escrow (escrow-id uint))
  (map-get? escrows { escrow-id: escrow-id })
)

(define-read-only (get-inspection-report (escrow-id uint) (stage uint))
  (map-get? inspection-reports { escrow-id: escrow-id, stage: stage })
)

(define-read-only (get-dispute (escrow-id uint))
  (map-get? disputes { escrow-id: escrow-id })
)

(define-read-only (get-next-escrow-id)
  (var-get next-escrow-id)
)

(define-map escrow-activities
  { escrow-id: uint, activity-index: uint }
  {
    event-type: (string-ascii 30),
    actor: principal,
    metadata: (string-ascii 200),
    block-height: uint,
    timestamp: uint
  }
)

(define-map escrow-activity-counts
  { escrow-id: uint }
  { count: uint }
)

(define-private (log-activity
  (escrow-id uint)
  (event-type (string-ascii 30))
  (actor principal)
  (metadata (string-ascii 200)))
  (let (
    (current-count (default-to { count: u0 } 
      (map-get? escrow-activity-counts { escrow-id: escrow-id })))
    (activity-index (get count current-count))
  )
    (map-set escrow-activities
      { escrow-id: escrow-id, activity-index: activity-index }
      {
        event-type: event-type,
        actor: actor,
        metadata: metadata,
        block-height: stacks-block-height,
        timestamp: stacks-block-height
      }
    )
    (map-set escrow-activity-counts
      { escrow-id: escrow-id }
      { count: (+ activity-index u1) }
    )
    (ok true)
  )
)

(define-read-only (get-activity (escrow-id uint) (activity-index uint))
  (map-get? escrow-activities { escrow-id: escrow-id, activity-index: activity-index })
)

(define-read-only (get-activity-count (escrow-id uint))
  (default-to { count: u0 } (map-get? escrow-activity-counts { escrow-id: escrow-id }))
)

(define-read-only (get-latest-activity (escrow-id uint))
  (let ((count-data (get-activity-count escrow-id)))
    (if (> (get count count-data) u0)
      (get-activity escrow-id (- (get count count-data) u1))
      none
    )
  )
)