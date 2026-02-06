;; title: scalability-fantasy-index
;; version: 1.0.0
;; summary: Measures over-engineering for hypothetical future scale vs actual user base
;; description: Tracks infrastructure investments and architectural decisions made for projected scale,
;;              comparing them against actual growth metrics to calculate the fantasy multiplier.

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-input (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-division-by-zero (err u204))

(define-constant fantasy-threshold u100) ;; multiplier threshold for fantasy alert

;; data vars
(define-data-var investment-counter uint u0)
(define-data-var total-investments uint u0)
(define-data-var total-fantasy-multiplier uint u0)
(define-data-var global-current-users uint u12) ;; starting with 12 users

;; data maps
(define-map scalability-investments
  uint
  {
    owner: principal,
    feature-name: (string-ascii 128),
    description: (string-ascii 256),
    current-user-count: uint,
    projected-capacity: uint,
    implementation-cost-hours: uint,
    monthly-maintenance-hours: uint,
    actual-users-served: uint,
    timestamp: uint,
    active: bool
  }
)

(define-map investment-metrics
  uint
  {
    fantasy-multiplier: uint,
    efficiency-score: uint,
    months-active: uint,
    total-cost-hours: uint
  }
)

(define-map growth-tracking
  uint
  {
    month: uint,
    user-count: uint,
    projection: uint,
    variance: uint
  }
)

(define-map team-stats
  principal
  {
    total-investments: uint,
    total-hours-spent: uint,
    average-fantasy-multiplier: uint,
    over-engineering-score: uint
  }
)

;; private functions
(define-private (calculate-fantasy-multiplier (projected uint) (actual uint))
  (if (> actual u0)
    (/ projected actual)
    u999999
  )
)

(define-private (calculate-efficiency-score (capacity uint) (actual uint) (cost uint))
  (if (and (> actual u0) (> cost u0))
    (let
      (
        (utilization (/ (* actual u100) capacity))
        (cost-per-user (/ cost actual))
      )
      (if (> cost-per-user u0)
        (/ utilization cost-per-user)
        u0
      )
    )
    u0
  )
)

(define-private (is-fantasy-alert (multiplier uint))
  (>= multiplier fantasy-threshold)
)

(define-private (calculate-total-cost (implementation uint) (maintenance uint) (months uint))
  (+ implementation (* maintenance months))
)

(define-private (update-team-stats (team principal) (hours uint) (multiplier uint))
  (let
    (
      (current-stats (default-to
        {total-investments: u0, total-hours-spent: u0, average-fantasy-multiplier: u0, over-engineering-score: u0}
        (map-get? team-stats team)
      ))
    )
    (map-set team-stats team
      {
        total-investments: (+ (get total-investments current-stats) u1),
        total-hours-spent: (+ (get total-hours-spent current-stats) hours),
        average-fantasy-multiplier: (/ (+ (* (get average-fantasy-multiplier current-stats) 
                                             (get total-investments current-stats)) 
                                          multiplier)
                                       (+ (get total-investments current-stats) u1)),
        over-engineering-score: (if (is-fantasy-alert multiplier)
                                  (+ (get over-engineering-score current-stats) u1)
                                  (get over-engineering-score current-stats))
      }
    )
  )
)

;; public functions
(define-public (record-scalability-investment
  (feature-name (string-ascii 128))
  (description (string-ascii 256))
  (current-user-count uint)
  (projected-capacity uint)
  (implementation-cost-hours uint)
  (monthly-maintenance-hours uint)
)
  (let
    (
      (investment-id (+ (var-get investment-counter) u1))
      (fantasy-mult (calculate-fantasy-multiplier projected-capacity current-user-count))
      (efficiency (calculate-efficiency-score projected-capacity current-user-count implementation-cost-hours))
    )
    (asserts! (> projected-capacity u0) err-invalid-input)
    (asserts! (> current-user-count u0) err-invalid-input)
    (asserts! (>= projected-capacity current-user-count) err-invalid-input)
    (asserts! (> implementation-cost-hours u0) err-invalid-input)
    
    (map-set scalability-investments investment-id
      {
        owner: tx-sender,
        feature-name: feature-name,
        description: description,
        current-user-count: current-user-count,
        projected-capacity: projected-capacity,
        implementation-cost-hours: implementation-cost-hours,
        monthly-maintenance-hours: monthly-maintenance-hours,
        actual-users-served: current-user-count,
        timestamp: stacks-block-height,
        active: true
      }
    )
    
    (map-set investment-metrics investment-id
      {
        fantasy-multiplier: fantasy-mult,
        efficiency-score: efficiency,
        months-active: u0,
        total-cost-hours: implementation-cost-hours
      }
    )
    
    (update-team-stats tx-sender implementation-cost-hours fantasy-mult)
    (var-set investment-counter investment-id)
    (var-set total-investments (+ (var-get total-investments) u1))
    (var-set total-fantasy-multiplier (+ (var-get total-fantasy-multiplier) fantasy-mult))
    
    (ok investment-id)
  )
)

(define-public (update-actual-users (investment-id uint) (new-user-count uint))
  (let
    (
      (investment (unwrap! (map-get? scalability-investments investment-id) err-not-found))
      (metrics (unwrap! (map-get? investment-metrics investment-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner investment)) err-unauthorized)
    (asserts! (> new-user-count u0) err-invalid-input)
    
    (let
      (
        (new-fantasy-mult (calculate-fantasy-multiplier 
                            (get projected-capacity investment) 
                            new-user-count))
        (new-efficiency (calculate-efficiency-score 
                          (get projected-capacity investment)
                          new-user-count
                          (get total-cost-hours metrics)))
      )
      (map-set scalability-investments investment-id
        (merge investment {actual-users-served: new-user-count})
      )
      
      (map-set investment-metrics investment-id
        (merge metrics {
          fantasy-multiplier: new-fantasy-mult,
          efficiency-score: new-efficiency
        })
      )
      (ok true)
    )
  )
)

(define-public (update-monthly-metrics (investment-id uint))
  (let
    (
      (investment (unwrap! (map-get? scalability-investments investment-id) err-not-found))
      (metrics (unwrap! (map-get? investment-metrics investment-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner investment)) err-unauthorized)
    
    (let
      (
        (new-months (+ (get months-active metrics) u1))
        (new-total-cost (calculate-total-cost 
                          (get implementation-cost-hours investment)
                          (get monthly-maintenance-hours investment)
                          new-months))
      )
      (map-set investment-metrics investment-id
        (merge metrics {
          months-active: new-months,
          total-cost-hours: new-total-cost
        })
      )
      (ok true)
    )
  )
)

(define-public (record-growth-data (month uint) (user-count uint) (projection uint))
  (let
    (
      (variance (if (> projection u0)
                  (/ (* (if (> user-count projection)
                          (- user-count projection)
                          (- projection user-count)) u100) projection)
                  u0))
    )
    (asserts! (or (is-eq tx-sender contract-owner) true) err-owner-only)
    
    (map-set growth-tracking month
      {
        month: month,
        user-count: user-count,
        projection: projection,
        variance: variance
      }
    )
    (var-set global-current-users user-count)
    (ok true)
  )
)

(define-public (deactivate-investment (investment-id uint))
  (let
    (
      (investment (unwrap! (map-get? scalability-investments investment-id) err-not-found))
    )
    (asserts! (or (is-eq tx-sender contract-owner)
                  (is-eq tx-sender (get owner investment)))
              err-unauthorized)
    
    (map-set scalability-investments investment-id
      (merge investment {active: false})
    )
    (ok true)
  )
)

;; read only functions
(define-read-only (get-investment (investment-id uint))
  (ok (map-get? scalability-investments investment-id))
)

(define-read-only (get-investment-metrics (investment-id uint))
  (ok (map-get? investment-metrics investment-id))
)

(define-read-only (get-team-stats (team principal))
  (ok (map-get? team-stats team))
)

(define-read-only (get-growth-data (month uint))
  (ok (map-get? growth-tracking month))
)

(define-read-only (get-total-investments)
  (ok (var-get investment-counter))
)

(define-read-only (get-global-current-users)
  (ok (var-get global-current-users))
)

(define-read-only (get-average-fantasy-multiplier)
  (let
    (
      (total-inv (var-get total-investments))
      (total-mult (var-get total-fantasy-multiplier))
    )
    (if (> total-inv u0)
      (ok (/ total-mult total-inv))
      (ok u0)
    )
  )
)

(define-read-only (is-over-engineered (investment-id uint))
  (let
    (
      (metrics (unwrap! (map-get? investment-metrics investment-id) err-not-found))
    )
    (ok (is-fantasy-alert (get fantasy-multiplier metrics)))
  )
)

(define-read-only (get-capacity-utilization (investment-id uint))
  (let
    (
      (investment (unwrap! (map-get? scalability-investments investment-id) err-not-found))
      (capacity (get projected-capacity investment))
      (actual (get actual-users-served investment))
    )
    (if (> capacity u0)
      (ok (/ (* actual u100) capacity))
      (err u204)
    )
  )
)

(define-read-only (get-cost-per-user (investment-id uint))
  (let
    (
      (metrics (unwrap! (map-get? investment-metrics investment-id) err-not-found))
      (investment (unwrap! (map-get? scalability-investments investment-id) err-not-found))
      (total-cost (get total-cost-hours metrics))
      (actual-users (get actual-users-served investment))
    )
    (if (> actual-users u0)
      (ok (/ total-cost actual-users))
      (err u204)
    )
  )
)

(define-read-only (calculate-waste-factor (investment-id uint))
  (let
    (
      (investment (unwrap! (map-get? scalability-investments investment-id) err-not-found))
      (metrics (unwrap! (map-get? investment-metrics investment-id) err-not-found))
      (capacity (get projected-capacity investment))
      (actual (get actual-users-served investment))
    )
    (if (> capacity u0)
      (ok (- capacity actual))
      (ok u0)
    )
  )
)

