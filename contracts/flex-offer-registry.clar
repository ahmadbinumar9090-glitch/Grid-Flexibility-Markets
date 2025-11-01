;; flex-offer-registry
;; Registrations for load curtailment offers with time-bounded SLAs

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-capacity (err u103))
(define-constant err-invalid-time (err u104))
(define-constant err-unauthorized (err u105))
(define-constant err-inactive-offer (err u106))
(define-constant err-invalid-price (err u107))

;; Data Variables
(define-data-var next-offer-id uint u1)
(define-data-var platform-active bool true)

;; Data Maps
(define-map offers
  uint
  {
    participant: principal,
    capacity: uint,
    price-per-kwh: uint,
    start-time: uint,
    end-time: uint,
    sla-response-time: uint,
    min-duration: uint,
    active: bool,
    created-at: uint,
    total-events: uint
  }
)

(define-map participant-offers
  principal
  (list 100 uint)
)

(define-map offer-performance
  uint
  {
    successful-events: uint,
    failed-events: uint,
    total-capacity-delivered: uint,
    last-event-time: uint
  }
)

;; Read-only functions
(define-read-only (get-offer (offer-id uint))
  (map-get? offers offer-id)
)

(define-read-only (get-participant-offers (participant principal))
  (default-to (list) (map-get? participant-offers participant))
)

(define-read-only (get-offer-performance (offer-id uint))
  (map-get? offer-performance offer-id)
)

(define-read-only (get-next-offer-id)
  (var-get next-offer-id)
)

(define-read-only (is-platform-active)
  (var-get platform-active)
)

(define-read-only (is-offer-valid (offer-id uint) (current-time uint))
  (match (map-get? offers offer-id)
    offer-data
      (and
        (get active offer-data)
        (>= current-time (get start-time offer-data))
        (<= current-time (get end-time offer-data))
      )
    false
  )
)

;; Public functions
(define-public (register-offer
  (capacity uint)
  (price-per-kwh uint)
  (start-time uint)
  (end-time uint)
  (sla-response-time uint)
  (min-duration uint)
)
  (let
    (
      (offer-id (var-get next-offer-id))
      (participant tx-sender)
      (current-block-time stacks-block-height)
    )
    ;; Validations
    (asserts! (var-get platform-active) err-unauthorized)
    (asserts! (> capacity u0) err-invalid-capacity)
    (asserts! (> price-per-kwh u0) err-invalid-price)
    (asserts! (> end-time start-time) err-invalid-time)
    (asserts! (>= start-time current-block-time) err-invalid-time)
    (asserts! (> sla-response-time u0) err-invalid-time)
    (asserts! (> min-duration u0) err-invalid-time)

    ;; Create offer
    (map-set offers offer-id
      {
        participant: participant,
        capacity: capacity,
        price-per-kwh: price-per-kwh,
        start-time: start-time,
        end-time: end-time,
        sla-response-time: sla-response-time,
        min-duration: min-duration,
        active: true,
        created-at: current-block-time,
        total-events: u0
      }
    )

    ;; Initialize performance tracking
    (map-set offer-performance offer-id
      {
        successful-events: u0,
        failed-events: u0,
        total-capacity-delivered: u0,
        last-event-time: u0
      }
    )

    ;; Update participant offers list
    (map-set participant-offers participant
      (unwrap-panic (as-max-len? (append (get-participant-offers participant) offer-id) u100))
    )

    ;; Increment offer ID
    (var-set next-offer-id (+ offer-id u1))

    (ok offer-id)
  )
)

(define-public (update-offer-capacity (offer-id uint) (new-capacity uint))
  (let
    (
      (offer-data (unwrap! (map-get? offers offer-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get participant offer-data)) err-unauthorized)
    (asserts! (get active offer-data) err-inactive-offer)
    (asserts! (> new-capacity u0) err-invalid-capacity)

    (map-set offers offer-id
      (merge offer-data { capacity: new-capacity })
    )

    (ok true)
  )
)

(define-public (update-offer-price (offer-id uint) (new-price uint))
  (let
    (
      (offer-data (unwrap! (map-get? offers offer-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get participant offer-data)) err-unauthorized)
    (asserts! (get active offer-data) err-inactive-offer)
    (asserts! (> new-price u0) err-invalid-price)

    (map-set offers offer-id
      (merge offer-data { price-per-kwh: new-price })
    )

    (ok true)
  )
)

(define-public (deactivate-offer (offer-id uint))
  (let
    (
      (offer-data (unwrap! (map-get? offers offer-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get participant offer-data)) err-unauthorized)
    (asserts! (get active offer-data) err-inactive-offer)

    (map-set offers offer-id
      (merge offer-data { active: false })
    )

    (ok true)
  )
)

(define-public (reactivate-offer (offer-id uint))
  (let
    (
      (offer-data (unwrap! (map-get? offers offer-id) err-not-found))
      (current-time stacks-block-height)
    )
    (asserts! (is-eq tx-sender (get participant offer-data)) err-unauthorized)
    (asserts! (not (get active offer-data)) err-already-exists)
    (asserts! (< current-time (get end-time offer-data)) err-invalid-time)

    (map-set offers offer-id
      (merge offer-data { active: true })
    )

    (ok true)
  )
)

(define-public (increment-offer-events (offer-id uint))
  (let
    (
      (offer-data (unwrap! (map-get? offers offer-id) err-not-found))
    )
    (asserts! (var-get platform-active) err-unauthorized)

    (map-set offers offer-id
      (merge offer-data { total-events: (+ (get total-events offer-data) u1) })
    )

    (ok true)
  )
)

(define-public (update-performance
  (offer-id uint)
  (success bool)
  (capacity-delivered uint)
  (event-time uint)
)
  (let
    (
      (perf-data (unwrap! (map-get? offer-performance offer-id) err-not-found))
    )
    (asserts! (var-get platform-active) err-unauthorized)

    (map-set offer-performance offer-id
      {
        successful-events: (if success (+ (get successful-events perf-data) u1) (get successful-events perf-data)),
        failed-events: (if success (get failed-events perf-data) (+ (get failed-events perf-data) u1)),
        total-capacity-delivered: (+ (get total-capacity-delivered perf-data) capacity-delivered),
        last-event-time: event-time
      }
    )

    (ok true)
  )
)

;; Admin functions
(define-public (toggle-platform)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set platform-active (not (var-get platform-active)))
    (ok (var-get platform-active))
  )
)

;; title: flex-offer-registry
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

