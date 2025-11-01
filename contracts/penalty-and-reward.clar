;; penalty-and-reward
;; Performance-based incentives and penalties for participants

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-not-found (err u301))
(define-constant err-unauthorized (err u302))
(define-constant err-invalid-amount (err u303))
(define-constant err-insufficient-balance (err u304))
(define-constant err-already-processed (err u305))
(define-constant err-invalid-percentage (err u306))
(define-constant err-system-inactive (err u307))

;; Reward and penalty percentages (basis points, 100 = 1%)
(define-constant base-reward-rate u10000) ;; 100%
(define-constant penalty-rate u5000) ;; 50%
(define-constant bonus-threshold u9500) ;; 95% performance
(define-constant bonus-rate u1500) ;; 15% bonus

;; Data Variables
(define-data-var next-transaction-id uint u1)
(define-data-var system-active bool true)
(define-data-var total-rewards-distributed uint u0)
(define-data-var total-penalties-applied uint u0)
(define-data-var reward-pool-balance uint u0)

;; Data Maps
(define-map participant-balances
  principal
  {
    earned-rewards: uint,
    pending-rewards: uint,
    total-penalties: uint,
    net-balance: uint,
    last-updated: uint
  }
)

(define-map performance-records
  { participant: principal, event-id: uint }
  {
    committed-capacity: uint,
    delivered-capacity: uint,
    performance-ratio: uint,
    reward-amount: uint,
    penalty-amount: uint,
    processed: bool,
    timestamp: uint
  }
)

(define-map transactions
  uint
  {
    participant: principal,
    transaction-type: (string-ascii 20),
    amount: uint,
    event-id: uint,
    timestamp: uint,
    description: (string-ascii 100)
  }
)

(define-map participant-performance-stats
  principal
  {
    total-events: uint,
    successful-events: uint,
    average-performance: uint,
    best-performance: uint,
    worst-performance: uint
  }
)

;; Read-only functions
(define-read-only (get-participant-balance (participant principal))
  (map-get? participant-balances participant)
)

(define-read-only (get-performance-record (participant principal) (event-id uint))
  (map-get? performance-records { participant: participant, event-id: event-id })
)

(define-read-only (get-transaction (transaction-id uint))
  (map-get? transactions transaction-id)
)

(define-read-only (get-performance-stats (participant principal))
  (map-get? participant-performance-stats participant)
)

(define-read-only (get-reward-pool-balance)
  (var-get reward-pool-balance)
)

(define-read-only (get-total-rewards-distributed)
  (var-get total-rewards-distributed)
)

(define-read-only (get-total-penalties-applied)
  (var-get total-penalties-applied)
)

(define-read-only (is-system-active)
  (var-get system-active)
)

(define-read-only (calculate-performance-ratio
  (committed uint)
  (delivered uint)
)
  (if (is-eq committed u0)
    u0
    (/ (* delivered u10000) committed)
  )
)

(define-read-only (calculate-reward
  (committed uint)
  (delivered uint)
  (price-per-kwh uint)
)
  (let
    (
      (performance-ratio (calculate-performance-ratio committed delivered))
      (base-reward (* delivered price-per-kwh))
      (bonus-reward (if (>= performance-ratio bonus-threshold)
        (/ (* base-reward bonus-rate) u10000)
        u0
      ))
    )
    (+ base-reward bonus-reward)
  )
)

(define-read-only (calculate-penalty
  (committed uint)
  (delivered uint)
  (price-per-kwh uint)
)
  (let
    (
      (shortfall (if (> committed delivered) (- committed delivered) u0))
    )
    (/ (* shortfall price-per-kwh penalty-rate) u10000)
  )
)

;; Public functions
(define-public (process-event-performance
  (participant principal)
  (event-id uint)
  (committed-capacity uint)
  (delivered-capacity uint)
  (price-per-kwh uint)
)
  (let
    (
      (current-time stacks-block-height)
      (performance-ratio (calculate-performance-ratio committed-capacity delivered-capacity))
      (reward (calculate-reward committed-capacity delivered-capacity price-per-kwh))
      (penalty (calculate-penalty committed-capacity delivered-capacity price-per-kwh))
      (transaction-id (var-get next-transaction-id))
    )
    ;; Validations
    (asserts! (var-get system-active) err-system-inactive)
    (asserts! (> committed-capacity u0) err-invalid-amount)
    (asserts! (is-none (map-get? performance-records { participant: participant, event-id: event-id })) err-already-processed)

    ;; Record performance
    (map-set performance-records { participant: participant, event-id: event-id }
      {
        committed-capacity: committed-capacity,
        delivered-capacity: delivered-capacity,
        performance-ratio: performance-ratio,
        reward-amount: reward,
        penalty-amount: penalty,
        processed: true,
        timestamp: current-time
      }
    )

    ;; Update participant balance
    (match (map-get? participant-balances participant)
      existing
        (map-set participant-balances participant
          {
            earned-rewards: (+ (get earned-rewards existing) reward),
            pending-rewards: (+ (get pending-rewards existing) reward),
            total-penalties: (+ (get total-penalties existing) penalty),
            net-balance: (+ (- (+ (get earned-rewards existing) reward) (+ (get total-penalties existing) penalty)) u0),
            last-updated: current-time
          }
        )
      (map-set participant-balances participant
        {
          earned-rewards: reward,
          pending-rewards: reward,
          total-penalties: penalty,
          net-balance: (if (> reward penalty) (- reward penalty) u0),
          last-updated: current-time
        }
      )
    )

    ;; Update performance stats
    (match (map-get? participant-performance-stats participant)
      existing
        (let
          (
            (new-total (+ (get total-events existing) u1))
            (new-successful (if (>= performance-ratio u9000) (+ (get successful-events existing) u1) (get successful-events existing)))
            (total-perf (+ (* (get average-performance existing) (get total-events existing)) performance-ratio))
            (new-avg (/ total-perf new-total))
          )
          (map-set participant-performance-stats participant
            {
              total-events: new-total,
              successful-events: new-successful,
              average-performance: new-avg,
              best-performance: (if (> performance-ratio (get best-performance existing)) performance-ratio (get best-performance existing)),
              worst-performance: (if (< performance-ratio (get worst-performance existing)) performance-ratio (get worst-performance existing))
            }
          )
        )
      (map-set participant-performance-stats participant
        {
          total-events: u1,
          successful-events: (if (>= performance-ratio u9000) u1 u0),
          average-performance: performance-ratio,
          best-performance: performance-ratio,
          worst-performance: performance-ratio
        }
      )
    )

    ;; Record transaction
    (map-set transactions transaction-id
      {
        participant: participant,
        transaction-type: "performance-reward",
        amount: reward,
        event-id: event-id,
        timestamp: current-time,
        description: "Reward for curtailment event"
      }
    )

    ;; Update global stats
    (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) reward))
    (var-set total-penalties-applied (+ (var-get total-penalties-applied) penalty))
    (var-set next-transaction-id (+ transaction-id u1))

    (ok { reward: reward, penalty: penalty, performance: performance-ratio })
  )
)

(define-public (withdraw-rewards (amount uint))
  (let
    (
      (participant tx-sender)
      (balance-data (unwrap! (map-get? participant-balances participant) err-not-found))
      (current-time stacks-block-height)
    )
    (asserts! (var-get system-active) err-system-inactive)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= (get pending-rewards balance-data) amount) err-insufficient-balance)

    ;; Update balance
    (map-set participant-balances participant
      (merge balance-data {
        pending-rewards: (- (get pending-rewards balance-data) amount),
        last-updated: current-time
      })
    )

    ;; Update reward pool
    (var-set reward-pool-balance (- (var-get reward-pool-balance) amount))

    (ok amount)
  )
)

(define-public (fund-reward-pool (amount uint))
  (begin
    (asserts! (> amount u0) err-invalid-amount)
    (var-set reward-pool-balance (+ (var-get reward-pool-balance) amount))
    (ok (var-get reward-pool-balance))
  )
)

;; Admin functions
(define-public (toggle-system)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set system-active (not (var-get system-active)))
    (ok (var-get system-active))
  )
)

;; title: penalty-and-reward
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

