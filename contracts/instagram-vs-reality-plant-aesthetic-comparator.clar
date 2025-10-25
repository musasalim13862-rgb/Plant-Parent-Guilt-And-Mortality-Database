;; title: instagram-vs-reality-plant-aesthetic-comparator
;; version: 1.0.0
;; summary: Contrasts your jungle dreams with the three brown leaves on your windowsill
;; description: A smart contract system for tracking plant expectations vs reality,
;;              documenting social media aesthetics, and measuring the gap between
;;              influencer content and actual plant care outcomes

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-COMPARISON-NOT-FOUND (err u201))
(define-constant ERR-INVALID-SCORE (err u202))
(define-constant ERR-ASSESSMENT-EXISTS (err u203))
(define-constant ERR-INVALID-PARAMETERS (err u204))
(define-constant ERR-PHOTO-NOT-FOUND (err u205))

;; Aesthetic expectation levels
(define-constant EXPECTATION-PINTEREST-PERFECT u100)
(define-constant EXPECTATION-INSTAGRAM-WORTHY u80)
(define-constant EXPECTATION-RESPECTABLE u60)
(define-constant EXPECTATION-ALIVE u40)
(define-constant EXPECTATION-SURVIVING u20)

;; Reality assessment levels
(define-constant REALITY-THRIVING u100)
(define-constant REALITY-ACCEPTABLE u70)
(define-constant REALITY-STRUGGLING u40)
(define-constant REALITY-DYING u20)
(define-constant REALITY-DECEASED u0)

;; Disappointment thresholds
(define-constant DISAPPOINTMENT-MINIMAL u10)
(define-constant DISAPPOINTMENT-MODERATE u30)
(define-constant DISAPPOINTMENT-SUBSTANTIAL u50)
(define-constant DISAPPOINTMENT-CRUSHING u70)
(define-constant DISAPPOINTMENT-EXISTENTIAL u90)

;; Data Variables
(define-data-var total-comparisons uint u0)
(define-data-var total-reality-checks uint u0)
(define-data-var total-disappointment-index uint u0)
(define-data-var global-aesthetic-gap uint u0)

;; Data Maps

;; Plant expectation vs reality records
(define-map aesthetic-comparisons
  uint
  {
    owner: principal,
    plant-name: (string-ascii 50),
    expectation-source: (string-ascii 100),
    expectation-score: uint,
    reality-score: uint,
    disappointment-gap: uint,
    expectation-description: (string-ascii 200),
    reality-description: (string-ascii 200),
    timestamp: uint,
    photo-evidence-count: uint
  }
)

;; Owner delusion tracking
(define-map owner-delusion-stats
  principal
  {
    total-comparisons: uint,
    average-expectation: uint,
    average-reality: uint,
    cumulative-disappointment: uint,
    worst-disappointment-id: uint,
    reality-acceptance-level: uint
  }
)

;; Photo documentation tracking
(define-map photo-evidence
  { comparison-id: uint, photo-index: uint }
  {
    photo-hash: (string-ascii 64),
    photo-type: (string-ascii 20),
    caption: (string-ascii 150),
    timestamp: uint,
    filters-applied: uint
  }
)

;; Reality check assessments
(define-map reality-check-assessments
  uint
  {
    comparison-id: uint,
    assessor: principal,
    brutal-honesty-score: uint,
    assessment-notes: (string-ascii 250),
    recommendations: (string-ascii 200),
    timestamp: uint
  }
)

;; Social media influence tracking
(define-map influencer-impact-stats
  (string-ascii 100)
  {
    total-influenced-purchases: uint,
    average-disappointment: uint,
    success-rate: uint,
    total-casualties: uint
  }
)

;; Public Functions

;; Create a new aesthetic comparison
(define-public (create-aesthetic-comparison
    (plant-name (string-ascii 50))
    (expectation-source (string-ascii 100))
    (expectation-score uint)
    (reality-score uint)
    (expectation-description (string-ascii 200))
    (reality-description (string-ascii 200))
  )
  (let
    (
      (comparison-id (+ (var-get total-comparisons) u1))
      (disappointment-gap (calculate-disappointment-gap expectation-score reality-score))
      (current-stats (default-to
        { total-comparisons: u0, average-expectation: u0, average-reality: u0, cumulative-disappointment: u0, worst-disappointment-id: u0, reality-acceptance-level: u50 }
        (map-get? owner-delusion-stats tx-sender)
      ))
    )
    ;; Validate inputs
    (asserts! (> (len plant-name) u0) ERR-INVALID-PARAMETERS)
    (asserts! (and (<= expectation-score u100) (<= reality-score u100)) ERR-INVALID-SCORE)
    
    ;; Record the comparison
    (map-set aesthetic-comparisons comparison-id
      {
        owner: tx-sender,
        plant-name: plant-name,
        expectation-source: expectation-source,
        expectation-score: expectation-score,
        reality-score: reality-score,
        disappointment-gap: disappointment-gap,
        expectation-description: expectation-description,
        reality-description: reality-description,
        timestamp: stacks-block-height,
        photo-evidence-count: u0
      }
    )
    
    ;; Update owner delusion statistics
    (map-set owner-delusion-stats tx-sender
      {
        total-comparisons: (+ (get total-comparisons current-stats) u1),
        average-expectation: (/ (+ (* (get average-expectation current-stats) (get total-comparisons current-stats)) expectation-score) (+ (get total-comparisons current-stats) u1)),
        average-reality: (/ (+ (* (get average-reality current-stats) (get total-comparisons current-stats)) reality-score) (+ (get total-comparisons current-stats) u1)),
        cumulative-disappointment: (+ (get cumulative-disappointment current-stats) disappointment-gap),
        worst-disappointment-id: (if (> disappointment-gap (get cumulative-disappointment current-stats)) comparison-id (get worst-disappointment-id current-stats)),
        reality-acceptance-level: (calculate-reality-acceptance (get total-comparisons current-stats) disappointment-gap)
      }
    )
    
    ;; Update influencer impact
    (update-influencer-impact expectation-source disappointment-gap)
    
    ;; Increment global counters
    (var-set total-comparisons comparison-id)
    (var-set total-disappointment-index (+ (var-get total-disappointment-index) disappointment-gap))
    (var-set global-aesthetic-gap (/ (var-get total-disappointment-index) comparison-id))
    
    (ok comparison-id)
  )
)

;; Add photo evidence to comparison
(define-public (add-photo-evidence
    (comparison-id uint)
    (photo-hash (string-ascii 64))
    (photo-type (string-ascii 20))
    (caption (string-ascii 150))
    (filters-applied uint)
  )
  (let
    (
      (comparison (map-get? aesthetic-comparisons comparison-id))
      (photo-index (if (is-some comparison) (+ (get photo-evidence-count (unwrap-panic comparison)) u1) u1))
    )
    ;; Verify comparison exists and caller owns it
    (asserts! (is-some comparison) ERR-COMPARISON-NOT-FOUND)
    (asserts! (is-eq tx-sender (get owner (unwrap-panic comparison))) ERR-NOT-AUTHORIZED)
    
    ;; Add photo evidence
    (map-set photo-evidence
      { comparison-id: comparison-id, photo-index: photo-index }
      {
        photo-hash: photo-hash,
        photo-type: photo-type,
        caption: caption,
        timestamp: stacks-block-height,
        filters-applied: filters-applied
      }
    )
    
    ;; Update photo count
    (map-set aesthetic-comparisons comparison-id
      (merge (unwrap-panic comparison)
        { photo-evidence-count: photo-index }
      )
    )
    
    (ok photo-index)
  )
)

;; Submit a reality check assessment
(define-public (submit-reality-check
    (comparison-id uint)
    (brutal-honesty-score uint)
    (assessment-notes (string-ascii 250))
    (recommendations (string-ascii 200))
  )
  (let
    (
      (comparison (map-get? aesthetic-comparisons comparison-id))
      (assessment-id (+ (var-get total-reality-checks) u1))
    )
    ;; Verify comparison exists
    (asserts! (is-some comparison) ERR-COMPARISON-NOT-FOUND)
    
    ;; Validate brutal honesty score
    (asserts! (<= brutal-honesty-score u100) ERR-INVALID-SCORE)
    
    ;; Record reality check
    (map-set reality-check-assessments assessment-id
      {
        comparison-id: comparison-id,
        assessor: tx-sender,
        brutal-honesty-score: brutal-honesty-score,
        assessment-notes: assessment-notes,
        recommendations: recommendations,
        timestamp: stacks-block-height
      }
    )
    
    ;; Increment reality check counter
    (var-set total-reality-checks assessment-id)
    
    (ok assessment-id)
  )
)

;; Update reality score after intervention
(define-public (update-reality-score
    (comparison-id uint)
    (new-reality-score uint)
  )
  (let
    (
      (comparison (map-get? aesthetic-comparisons comparison-id))
    )
    ;; Verify comparison exists and caller owns it
    (asserts! (is-some comparison) ERR-COMPARISON-NOT-FOUND)
    (asserts! (is-eq tx-sender (get owner (unwrap-panic comparison))) ERR-NOT-AUTHORIZED)
    (asserts! (<= new-reality-score u100) ERR-INVALID-SCORE)
    
    ;; Update reality score and recalculate gap
    (map-set aesthetic-comparisons comparison-id
      (merge (unwrap-panic comparison)
        {
          reality-score: new-reality-score,
          disappointment-gap: (calculate-disappointment-gap (get expectation-score (unwrap-panic comparison)) new-reality-score)
        }
      )
    )
    
    (ok true)
  )
)

;; Read-only Functions

;; Get aesthetic comparison details
(define-read-only (get-aesthetic-comparison (comparison-id uint))
  (map-get? aesthetic-comparisons comparison-id)
)

;; Get owner delusion statistics
(define-read-only (get-owner-delusion-stats (owner principal))
  (map-get? owner-delusion-stats owner)
)

;; Get photo evidence
(define-read-only (get-photo-evidence (comparison-id uint) (photo-index uint))
  (map-get? photo-evidence { comparison-id: comparison-id, photo-index: photo-index })
)

;; Get reality check assessment
(define-read-only (get-reality-check (assessment-id uint))
  (map-get? reality-check-assessments assessment-id)
)

;; Get influencer impact statistics
(define-read-only (get-influencer-impact (source (string-ascii 100)))
  (map-get? influencer-impact-stats source)
)

;; Get total comparisons
(define-read-only (get-total-comparisons)
  (var-get total-comparisons)
)

;; Get total reality checks
(define-read-only (get-total-reality-checks)
  (var-get total-reality-checks)
)

;; Get global aesthetic gap
(define-read-only (get-global-aesthetic-gap)
  (var-get global-aesthetic-gap)
)

;; Get total disappointment index
(define-read-only (get-total-disappointment-index)
  (var-get total-disappointment-index)
)

;; Calculate disappointment severity
(define-read-only (get-disappointment-severity (disappointment-gap uint))
  (if (< disappointment-gap DISAPPOINTMENT-MODERATE)
    "minimal"
    (if (< disappointment-gap DISAPPOINTMENT-SUBSTANTIAL)
      "moderate"
      (if (< disappointment-gap DISAPPOINTMENT-CRUSHING)
        "substantial"
        (if (< disappointment-gap DISAPPOINTMENT-EXISTENTIAL)
          "crushing"
          "existential"
        )
      )
    )
  )
)

;; Private Functions

;; Calculate disappointment gap between expectation and reality
(define-private (calculate-disappointment-gap (expectation uint) (reality uint))
  (if (> expectation reality)
    (- expectation reality)
    u0
  )
)

;; Calculate reality acceptance level based on experience
(define-private (calculate-reality-acceptance (comparison-count uint) (latest-disappointment uint))
  (let
    (
      (experience-bonus (/ comparison-count u10))
      (disappointment-penalty (/ latest-disappointment u5))
    )
    (if (> (+ u50 experience-bonus) disappointment-penalty)
      (- (+ u50 experience-bonus) disappointment-penalty)
      u10
    )
  )
)

;; Update influencer impact statistics
(define-private (update-influencer-impact (source (string-ascii 100)) (disappointment uint))
  (let
    (
      (current-stats (default-to
        { total-influenced-purchases: u0, average-disappointment: u0, success-rate: u50, total-casualties: u0 }
        (map-get? influencer-impact-stats source)
      ))
      (new-total (+ (get total-influenced-purchases current-stats) u1))
      (casualty-increment (if (> disappointment DISAPPOINTMENT-SUBSTANTIAL) u1 u0))
    )
    (map-set influencer-impact-stats source
      {
        total-influenced-purchases: new-total,
        average-disappointment: (/ (+ (* (get average-disappointment current-stats) (get total-influenced-purchases current-stats)) disappointment) new-total),
        success-rate: (if (< disappointment DISAPPOINTMENT-MODERATE) 
                        (+ (get success-rate current-stats) u1)
                        (if (> (get success-rate current-stats) u5) (- (get success-rate current-stats) u5) u0)),
        total-casualties: (+ (get total-casualties current-stats) casualty-increment)
      }
    )
    true
  )
)

