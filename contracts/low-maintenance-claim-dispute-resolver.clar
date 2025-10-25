;; title: low-maintenance-claim-dispute-resolver
;; version: 1.0.0
;; summary: Investigates how you managed to kill a cactus through aggressive neglect
;; description: A smart contract system for documenting plant mortality incidents,
;;              tracking neglect patterns, and resolving disputes about "unkillable" plant claims

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-PLANT-NOT-FOUND (err u101))
(define-constant ERR-INVALID-GUILT-SCORE (err u102))
(define-constant ERR-DISPUTE-ALREADY-EXISTS (err u103))
(define-constant ERR-DISPUTE-NOT-FOUND (err u104))
(define-constant ERR-ALREADY-RESOLVED (err u105))
(define-constant ERR-INVALID-PARAMETERS (err u106))

;; Plant care difficulty levels
(define-constant DIFFICULTY-CACTUS u1)
(define-constant DIFFICULTY-SUCCULENT u2)
(define-constant DIFFICULTY-SNAKE-PLANT u3)
(define-constant DIFFICULTY-POTHOS u4)
(define-constant DIFFICULTY-FERN u5)

;; Guilt severity thresholds
(define-constant GUILT-MINIMAL u0)
(define-constant GUILT-MODERATE u25)
(define-constant GUILT-SUBSTANTIAL u50)
(define-constant GUILT-SEVERE u75)
(define-constant GUILT-CATASTROPHIC u100)

;; Data Variables
(define-data-var total-plant-casualties uint u0)
(define-data-var total-disputes-filed uint u0)
(define-data-var total-guilt-quantified uint u0)

;; Data Maps
;; Plant mortality records
(define-map plant-casualties
  uint
  {
    owner: principal,
    plant-name: (string-ascii 50),
    plant-type: (string-ascii 50),
    difficulty-level: uint,
    days-survived: uint,
    cause-of-death: (string-ascii 100),
    guilt-score: uint,
    timestamp: uint,
    memorial-message: (string-ascii 200)
  }
)

;; Neglect pattern tracking
(define-map owner-neglect-stats
  principal
  {
    total-plants-killed: uint,
    average-guilt-score: uint,
    worst-offense-id: uint,
    total-days-collective-survival: uint,
    redemption-score: uint
  }
)

;; Dispute records for false "unkillable" claims
(define-map maintenance-claim-disputes
  uint
  {
    plant-casualty-id: uint,
    disputer: principal,
    claimed-maintenance-level: (string-ascii 50),
    actual-maintenance-required: (string-ascii 100),
    evidence-hash: (string-ascii 64),
    status: (string-ascii 20),
    resolution: (optional (string-ascii 200)),
    filed-at: uint,
    resolved-at: (optional uint)
  }
)

;; Plant survival statistics by type
(define-map plant-type-statistics
  (string-ascii 50)
  {
    total-deaths: uint,
    average-survival-days: uint,
    shortest-survival: uint,
    longest-survival: uint
  }
)

;; Public Functions

;; Record a plant mortality incident
(define-public (record-plant-casualty
    (plant-name (string-ascii 50))
    (plant-type (string-ascii 50))
    (difficulty-level uint)
    (days-survived uint)
    (cause-of-death (string-ascii 100))
    (memorial-message (string-ascii 200))
  )
  (let
    (
      (casualty-id (+ (var-get total-plant-casualties) u1))
      (guilt-score (calculate-guilt-score difficulty-level days-survived))
      (current-stats (default-to
        { total-plants-killed: u0, average-guilt-score: u0, worst-offense-id: u0, total-days-collective-survival: u0, redemption-score: u0 }
        (map-get? owner-neglect-stats tx-sender)
      ))
    )
    ;; Validate inputs
    (asserts! (and (> (len plant-name) u0) (> (len plant-type) u0)) ERR-INVALID-PARAMETERS)
    (asserts! (and (>= difficulty-level u1) (<= difficulty-level u5)) ERR-INVALID-PARAMETERS)
    
    ;; Record the casualty
    (map-set plant-casualties casualty-id
      {
        owner: tx-sender,
        plant-name: plant-name,
        plant-type: plant-type,
        difficulty-level: difficulty-level,
        days-survived: days-survived,
        cause-of-death: cause-of-death,
        guilt-score: guilt-score,
        timestamp: stacks-block-height,
        memorial-message: memorial-message
      }
    )
    
    ;; Update owner statistics
    (map-set owner-neglect-stats tx-sender
      {
        total-plants-killed: (+ (get total-plants-killed current-stats) u1),
        average-guilt-score: (/ (+ (* (get average-guilt-score current-stats) (get total-plants-killed current-stats)) guilt-score) (+ (get total-plants-killed current-stats) u1)),
        worst-offense-id: (if (> guilt-score (get average-guilt-score current-stats)) casualty-id (get worst-offense-id current-stats)),
        total-days-collective-survival: (+ (get total-days-collective-survival current-stats) days-survived),
        redemption-score: (get redemption-score current-stats)
      }
    )
    
    ;; Update plant type statistics
    (update-plant-type-stats plant-type days-survived)
    
    ;; Increment global counters
    (var-set total-plant-casualties casualty-id)
    (var-set total-guilt-quantified (+ (var-get total-guilt-quantified) guilt-score))
    
    (ok casualty-id)
  )
)

;; File a dispute against false maintenance claims
(define-public (file-maintenance-dispute
    (plant-casualty-id uint)
    (claimed-maintenance-level (string-ascii 50))
    (actual-maintenance-required (string-ascii 100))
    (evidence-hash (string-ascii 64))
  )
  (let
    (
      (dispute-id (+ (var-get total-disputes-filed) u1))
      (casualty (map-get? plant-casualties plant-casualty-id))
    )
    ;; Verify plant casualty exists
    (asserts! (is-some casualty) ERR-PLANT-NOT-FOUND)
    
    ;; Verify caller owns the plant casualty
    (asserts! (is-eq tx-sender (get owner (unwrap-panic casualty))) ERR-NOT-AUTHORIZED)
    
    ;; Create dispute record
    (map-set maintenance-claim-disputes dispute-id
      {
        plant-casualty-id: plant-casualty-id,
        disputer: tx-sender,
        claimed-maintenance-level: claimed-maintenance-level,
        actual-maintenance-required: actual-maintenance-required,
        evidence-hash: evidence-hash,
        status: "pending",
        resolution: none,
        filed-at: stacks-block-height,
        resolved-at: none
      }
    )
    
    ;; Increment dispute counter
    (var-set total-disputes-filed dispute-id)
    
    (ok dispute-id)
  )
)

;; Resolve a maintenance dispute
(define-public (resolve-dispute
    (dispute-id uint)
    (resolution (string-ascii 200))
  )
  (let
    (
      (dispute (map-get? maintenance-claim-disputes dispute-id))
    )
    ;; Verify dispute exists
    (asserts! (is-some dispute) ERR-DISPUTE-NOT-FOUND)
    
    ;; Verify not already resolved
    (asserts! (is-eq (get status (unwrap-panic dispute)) "pending") ERR-ALREADY-RESOLVED)
    
    ;; Verify caller is dispute owner or contract owner
    (asserts! 
      (or 
        (is-eq tx-sender (get disputer (unwrap-panic dispute)))
        (is-eq tx-sender CONTRACT-OWNER)
      )
      ERR-NOT-AUTHORIZED
    )
    
    ;; Update dispute status
    (map-set maintenance-claim-disputes dispute-id
      (merge (unwrap-panic dispute)
        {
          status: "resolved",
          resolution: (some resolution),
          resolved-at: (some stacks-block-height)
        }
      )
    )
    
    (ok true)
  )
)

;; Award redemption points for plant care improvement
(define-public (award-redemption-points (points uint))
  (let
    (
      (current-stats (default-to
        { total-plants-killed: u0, average-guilt-score: u0, worst-offense-id: u0, total-days-collective-survival: u0, redemption-score: u0 }
        (map-get? owner-neglect-stats tx-sender)
      ))
    )
    (asserts! (> (get total-plants-killed current-stats) u0) ERR-NOT-AUTHORIZED)
    
    (map-set owner-neglect-stats tx-sender
      (merge current-stats
        { redemption-score: (+ (get redemption-score current-stats) points) }
      )
    )
    
    (ok true)
  )
)

;; Read-only Functions

;; Get plant casualty details
(define-read-only (get-plant-casualty (casualty-id uint))
  (map-get? plant-casualties casualty-id)
)

;; Get owner neglect statistics
(define-read-only (get-owner-stats (owner principal))
  (map-get? owner-neglect-stats owner)
)

;; Get dispute details
(define-read-only (get-dispute (dispute-id uint))
  (map-get? maintenance-claim-disputes dispute-id)
)

;; Get plant type statistics
(define-read-only (get-plant-type-stats (plant-type (string-ascii 50)))
  (map-get? plant-type-statistics plant-type)
)

;; Get total casualties
(define-read-only (get-total-casualties)
  (var-get total-plant-casualties)
)

;; Get total disputes
(define-read-only (get-total-disputes)
  (var-get total-disputes-filed)
)

;; Get total guilt quantified
(define-read-only (get-total-guilt)
  (var-get total-guilt-quantified)
)

;; Calculate guilt severity level
(define-read-only (get-guilt-severity (guilt-score uint))
  (if (< guilt-score GUILT-MODERATE)
    "minimal"
    (if (< guilt-score GUILT-SUBSTANTIAL)
      "moderate"
      (if (< guilt-score GUILT-SEVERE)
        "substantial"
        (if (< guilt-score GUILT-CATASTROPHIC)
          "severe"
          "catastrophic"
        )
      )
    )
  )
)

;; Private Functions

;; Calculate guilt score based on difficulty and survival time
(define-private (calculate-guilt-score (difficulty uint) (days-survived uint))
  (let
    (
      (base-guilt (* difficulty u20))
      (survival-penalty (if (< days-survived u7) u30
                        (if (< days-survived u30) u20
                        (if (< days-survived u90) u10 u0))))
    )
    (if (> (+ base-guilt survival-penalty) u100)
      u100
      (+ base-guilt survival-penalty)
    )
  )
)

;; Update plant type statistics
(define-private (update-plant-type-stats (plant-type (string-ascii 50)) (days-survived uint))
  (let
    (
      (current-stats (default-to
        { total-deaths: u0, average-survival-days: u0, shortest-survival: u999999, longest-survival: u0 }
        (map-get? plant-type-statistics plant-type)
      ))
    )
    (map-set plant-type-statistics plant-type
      {
        total-deaths: (+ (get total-deaths current-stats) u1),
        average-survival-days: (/ (+ (* (get average-survival-days current-stats) (get total-deaths current-stats)) days-survived) (+ (get total-deaths current-stats) u1)),
        shortest-survival: (if (< days-survived (get shortest-survival current-stats)) days-survived (get shortest-survival current-stats)),
        longest-survival: (if (> days-survived (get longest-survival current-stats)) days-survived (get longest-survival current-stats))
      }
    )
    true
  )
)

