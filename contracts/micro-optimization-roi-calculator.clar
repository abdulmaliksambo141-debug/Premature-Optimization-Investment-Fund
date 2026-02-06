;; title: micro-optimization-roi-calculator
;; version: 1.0.0
;; summary: Tracks ROI of micro-optimizations and proves time spent vs performance gained
;; description: Records optimization efforts, calculates ROI, and provides analytics on developer time
;;              spent optimizing code versus the actual measurable performance improvements achieved.

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-input (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-unauthorized (err u104))

;; data vars
(define-data-var optimization-counter uint u0)
(define-data-var total-hours-invested uint u0)
(define-data-var total-milliseconds-saved uint u0)

;; data maps
(define-map optimizations
  uint
  {
    developer: principal,
    description: (string-ascii 256),
    hours-invested: uint,
    baseline-performance-ms: uint,
    improved-performance-ms: uint,
    usage-frequency-per-day: uint,
    user-count-affected: uint,
    timestamp: uint,
    active: bool
  }
)

(define-map developer-stats
  principal
  {
    total-optimizations: uint,
    total-hours-spent: uint,
    total-ms-saved: uint,
    average-roi: uint
  }
)

(define-map optimization-tags
  uint
  {
    tag: (string-ascii 64),
    priority: (string-ascii 20)
  }
)

;; private functions
(define-private (calculate-performance-improvement (baseline uint) (improved uint))
  (if (>= baseline improved)
    (- baseline improved)
    u0
  )
)

(define-private (calculate-daily-savings (ms-saved uint) (frequency uint))
  (* ms-saved frequency)
)

(define-private (calculate-roi-score (hours uint) (ms-saved uint) (frequency uint))
  (let
    (
      (daily-savings (* ms-saved frequency))
      (hours-in-ms (* hours u3600000))
    )
    (if (> daily-savings u0)
      (/ hours-in-ms daily-savings)
      u999999
    )
  )
)

(define-private (update-developer-stats (developer principal) (hours uint) (ms-saved uint) (roi uint))
  (let
    (
      (current-stats (default-to 
        {total-optimizations: u0, total-hours-spent: u0, total-ms-saved: u0, average-roi: u0}
        (map-get? developer-stats developer)
      ))
    )
    (map-set developer-stats developer
      {
        total-optimizations: (+ (get total-optimizations current-stats) u1),
        total-hours-spent: (+ (get total-hours-spent current-stats) hours),
        total-ms-saved: (+ (get total-ms-saved current-stats) ms-saved),
        average-roi: (/ (+ (* (get average-roi current-stats) (get total-optimizations current-stats)) roi)
                       (+ (get total-optimizations current-stats) u1))
      }
    )
  )
)

;; public functions
(define-public (record-optimization 
  (description (string-ascii 256))
  (hours-invested uint)
  (baseline-performance-ms uint)
  (improved-performance-ms uint)
  (usage-frequency-per-day uint)
  (user-count-affected uint)
  (tag (string-ascii 64))
  (priority (string-ascii 20))
)
  (let
    (
      (optimization-id (+ (var-get optimization-counter) u1))
      (ms-saved (calculate-performance-improvement baseline-performance-ms improved-performance-ms))
      (roi (calculate-roi-score hours-invested ms-saved usage-frequency-per-day))
    )
    (asserts! (> hours-invested u0) err-invalid-input)
    (asserts! (> baseline-performance-ms u0) err-invalid-input)
    (asserts! (>= baseline-performance-ms improved-performance-ms) err-invalid-input)
    
    (map-set optimizations optimization-id
      {
        developer: tx-sender,
        description: description,
        hours-invested: hours-invested,
        baseline-performance-ms: baseline-performance-ms,
        improved-performance-ms: improved-performance-ms,
        usage-frequency-per-day: usage-frequency-per-day,
        user-count-affected: user-count-affected,
        timestamp: stacks-block-height,
        active: true
      }
    )
    
    (map-set optimization-tags optimization-id
      {
        tag: tag,
        priority: priority
      }
    )
    
    (update-developer-stats tx-sender hours-invested ms-saved roi)
    (var-set optimization-counter optimization-id)
    (var-set total-hours-invested (+ (var-get total-hours-invested) hours-invested))
    (var-set total-milliseconds-saved (+ (var-get total-milliseconds-saved) ms-saved))
    
    (ok optimization-id)
  )
)

(define-public (update-optimization-status (optimization-id uint) (active bool))
  (let
    (
      (optimization (unwrap! (map-get? optimizations optimization-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get developer optimization)) err-unauthorized)
    
    (map-set optimizations optimization-id
      (merge optimization {active: active})
    )
    (ok true)
  )
)

(define-public (remove-optimization (optimization-id uint))
  (let
    (
      (optimization (unwrap! (map-get? optimizations optimization-id) err-not-found))
    )
    (asserts! (or (is-eq tx-sender contract-owner) 
                  (is-eq tx-sender (get developer optimization))) 
              err-unauthorized)
    
    (map-delete optimizations optimization-id)
    (map-delete optimization-tags optimization-id)
    (ok true)
  )
)

;; read only functions
(define-read-only (get-optimization (optimization-id uint))
  (ok (map-get? optimizations optimization-id))
)

(define-read-only (get-optimization-tags (optimization-id uint))
  (ok (map-get? optimization-tags optimization-id))
)

(define-read-only (get-developer-stats (developer principal))
  (ok (map-get? developer-stats developer))
)

(define-read-only (get-total-optimizations)
  (ok (var-get optimization-counter))
)

(define-read-only (get-total-hours-invested)
  (ok (var-get total-hours-invested))
)

(define-read-only (get-total-milliseconds-saved)
  (ok (var-get total-milliseconds-saved))
)

(define-read-only (calculate-optimization-roi (optimization-id uint))
  (let
    (
      (optimization (unwrap! (map-get? optimizations optimization-id) err-not-found))
      (ms-saved (calculate-performance-improvement 
                  (get baseline-performance-ms optimization)
                  (get improved-performance-ms optimization)))
      (hours (get hours-invested optimization))
      (frequency (get usage-frequency-per-day optimization))
    )
    (ok (calculate-roi-score hours ms-saved frequency))
  )
)

(define-read-only (get-daily-time-savings (optimization-id uint))
  (let
    (
      (optimization (unwrap! (map-get? optimizations optimization-id) err-not-found))
      (ms-saved (calculate-performance-improvement 
                  (get baseline-performance-ms optimization)
                  (get improved-performance-ms optimization)))
    )
    (ok (calculate-daily-savings ms-saved (get usage-frequency-per-day optimization)))
  )
)

(define-read-only (get-performance-improvement (optimization-id uint))
  (let
    (
      (optimization (unwrap! (map-get? optimizations optimization-id) err-not-found))
    )
    (ok (calculate-performance-improvement 
          (get baseline-performance-ms optimization)
          (get improved-performance-ms optimization)))
  )
)

(define-read-only (is-optimization-worthwhile (optimization-id uint))
  (let
    (
      (roi-result (unwrap! (calculate-optimization-roi optimization-id) err-not-found))
    )
    (ok (< roi-result u1000))
  )
)

(define-read-only (get-global-average-roi)
  (let
    (
      (total-opts (var-get optimization-counter))
      (total-hours (var-get total-hours-invested))
      (total-ms (var-get total-milliseconds-saved))
    )
    (if (and (> total-opts u0) (> total-ms u0))
      (ok (/ (* total-hours u3600000) total-ms))
      (ok u0)
    )
  )
)

