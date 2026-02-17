;; GridX Energy Rewards Smart Contract
;; Incentivizes consumers to shift electricity usage to off-peak hours
;; Manages consumer registration, usage tracking, and reward distribution

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-registered (err u101))
(define-constant err-already-registered (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-insufficient-balance (err u104))
(define-constant err-invalid-time (err u105))
(define-constant err-utility-only (err u106))
(define-constant err-contract-paused (err u107))
(define-constant err-invalid-meter (err u108))
(define-constant err-duplicate-usage (err u109))
(define-constant err-reward-cap-exceeded (err u110))

;; Time constants (in hours, 0-23)
(define-constant default-peak-start u16)  ;; 4 PM
(define-constant default-peak-end u21)    ;; 9 PM
(define-constant hours-per-day u24)
(define-constant base-reward-multiplier u100) ;; Base multiplier for calculations

;; Data Variables
(define-data-var peak-hour-start uint default-peak-start)
(define-data-var peak-hour-end uint default-peak-end)
(define-data-var off-peak-reward-rate uint u10) ;; MicroSTX per kWh
(define-data-var minimum-usage-threshold uint u1) ;; Minimum kWh to earn rewards
(define-data-var max-reward-per-period uint u1000000) ;; Maximum rewards per billing cycle
(define-data-var contract-paused bool false)
(define-data-var total-rewards-distributed uint u0)
(define-data-var total-energy-recorded uint u0)
(define-data-var billing-cycle-duration uint u2592000) ;; 30 days in seconds

;; Data Maps

;; Consumer Profile
(define-map consumers
  principal
  {
    meter-id: (string-ascii 64),
    registered-at: uint,
    total-usage: uint,
    total-rewards: uint,
    reward-balance: uint,
    is-active: bool,
    current-cycle-rewards: uint,
    cycle-start-block: uint
  }
)

;; Utility Providers
(define-map utilities
  principal
  {
    name: (string-ascii 128),
    registered-at: uint,
    is-authorized: bool
  }
)

;; Energy Usage Records
(define-map usage-records
  { consumer: principal, record-id: uint }
  {
    energy-amount: uint,  ;; in kWh
    timestamp: uint,      ;; block height
    hour-of-day: uint,    ;; 0-23
    reward-earned: uint,
    is-off-peak: bool
  }
)

;; Consumer record counter
(define-map consumer-record-count
  principal
  uint
)

;; Meter ID to consumer mapping (prevent duplicate meters)
(define-map meter-registry
  (string-ascii 64)
  principal
)

;; Administrative Functions

(define-public (register-utility (utility principal) (name (string-ascii 128)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set utilities
      utility
      {
        name: name,
        registered-at: stacks-block-height,
        is-authorized: true
      }
    ))
  )
)

(define-public (toggle-contract-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set contract-paused (not (var-get contract-paused))))
  )
)

(define-public (update-peak-hours (start uint) (end uint))
  (begin
    (asserts! (or (is-eq tx-sender contract-owner) (is-utility-authorized tx-sender)) err-utility-only)
    (asserts! (< start hours-per-day) err-invalid-time)
    (asserts! (< end hours-per-day) err-invalid-time)
    (var-set peak-hour-start start)
    (var-set peak-hour-end end)
    (ok true)
  )
)

(define-public (update-reward-rate (new-rate uint))
  (begin
    (asserts! (or (is-eq tx-sender contract-owner) (is-utility-authorized tx-sender)) err-utility-only)
    (asserts! (> new-rate u0) err-invalid-amount)
    (ok (var-set off-peak-reward-rate new-rate))
  )
)

(define-public (update-minimum-threshold (new-threshold uint))
  (begin
    (asserts! (or (is-eq tx-sender contract-owner) (is-utility-authorized tx-sender)) err-utility-only)
    (ok (var-set minimum-usage-threshold new-threshold))
  )
)

(define-public (update-max-reward-cap (new-cap uint))
  (begin
    (asserts! (or (is-eq tx-sender contract-owner) (is-utility-authorized tx-sender)) err-utility-only)
    (asserts! (> new-cap u0) err-invalid-amount)
    (ok (var-set max-reward-per-period new-cap))
  )
)

;; Consumer Functions

(define-public (register-consumer (meter-id (string-ascii 64)))
  (let
    (
      (existing-consumer (map-get? consumers tx-sender))
      (existing-meter (map-get? meter-registry meter-id))
    )
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (is-none existing-consumer) err-already-registered)
    (asserts! (is-none existing-meter) err-invalid-meter)
    
    (map-set consumers
      tx-sender
      {
        meter-id: meter-id,
        registered-at: stacks-block-height,
        total-usage: u0,
        total-rewards: u0,
        reward-balance: u0,
        is-active: true,
        current-cycle-rewards: u0,
        cycle-start-block: stacks-block-height
      }
    )
    
    (map-set meter-registry meter-id tx-sender)
    (map-set consumer-record-count tx-sender u0)
    (ok true)
  )
)

(define-public (record-energy-usage (energy-kwh uint) (hour uint))
  (let
    (
      (consumer-data (unwrap! (map-get? consumers tx-sender) err-not-registered))
      (record-count (default-to u0 (map-get? consumer-record-count tx-sender)))
      (is-off-peak-time (check-if-off-peak hour))
      (calculated-reward (if is-off-peak-time
                           (calculate-reward energy-kwh hour)
                           u0))
      (updated-cycle-rewards (+ (get current-cycle-rewards consumer-data) calculated-reward))
    )
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (get is-active consumer-data) err-not-registered)
    (asserts! (> energy-kwh u0) err-invalid-amount)
    (asserts! (< hour hours-per-day) err-invalid-time)
    (asserts! (>= energy-kwh (var-get minimum-usage-threshold)) err-invalid-amount)
    
    ;; Check if need to reset billing cycle
    (let
      (
        (needs-cycle-reset (>= (- stacks-block-height (get cycle-start-block consumer-data))
                               (var-get billing-cycle-duration)))
        (final-cycle-rewards (if needs-cycle-reset u0 updated-cycle-rewards))
        (final-cycle-start (if needs-cycle-reset stacks-block-height (get cycle-start-block consumer-data)))
      )
      
      (asserts! (<= final-cycle-rewards (var-get max-reward-per-period)) err-reward-cap-exceeded)
      
      ;; Record usage
      (map-set usage-records
        { consumer: tx-sender, record-id: record-count }
        {
          energy-amount: energy-kwh,
          timestamp: stacks-block-height,
          hour-of-day: hour,
          reward-earned: calculated-reward,
          is-off-peak: is-off-peak-time
        }
      )
      
      ;; Update consumer data
      (map-set consumers
        tx-sender
        (merge consumer-data {
          total-usage: (+ (get total-usage consumer-data) energy-kwh),
          total-rewards: (+ (get total-rewards consumer-data) calculated-reward),
          reward-balance: (+ (get reward-balance consumer-data) calculated-reward),
          current-cycle-rewards: final-cycle-rewards,
          cycle-start-block: final-cycle-start
        })
      )
      
      ;; Update global stats
      (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) calculated-reward))
      (var-set total-energy-recorded (+ (var-get total-energy-recorded) energy-kwh))
      
      ;; Increment record count
      (map-set consumer-record-count tx-sender (+ record-count u1))
      
      (ok calculated-reward)
    )
  )
)

(define-public (withdraw-rewards (amount uint))
  (let
    (
      (consumer-data (unwrap! (map-get? consumers tx-sender) err-not-registered))
    )
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= (get reward-balance consumer-data) amount) err-insufficient-balance)
    
    ;; Update consumer balance
    (map-set consumers
      tx-sender
      (merge consumer-data {
        reward-balance: (- (get reward-balance consumer-data) amount)
      })
    )
    
    ;; Transfer rewards (in a real implementation, this would transfer STX or tokens)
    (ok amount)
  )
)

(define-public (deactivate-account)
  (let
    (
      (consumer-data (unwrap! (map-get? consumers tx-sender) err-not-registered))
    )
    (ok (map-set consumers
      tx-sender
      (merge consumer-data { is-active: false })
    ))
  )
)

;; Read-Only Functions

(define-read-only (get-consumer-info (consumer principal))
  (ok (map-get? consumers consumer))
)

(define-read-only (get-usage-record (consumer principal) (record-id uint))
  (ok (map-get? usage-records { consumer: consumer, record-id: record-id }))
)

(define-read-only (get-consumer-record-count (consumer principal))
  (ok (default-to u0 (map-get? consumer-record-count consumer)))
)

(define-read-only (get-peak-hours)
  (ok { start: (var-get peak-hour-start), end: (var-get peak-hour-end) })
)

(define-read-only (get-reward-rate)
  (ok (var-get off-peak-reward-rate))
)

(define-read-only (get-contract-stats)
  (ok {
    total-rewards-distributed: (var-get total-rewards-distributed),
    total-energy-recorded: (var-get total-energy-recorded),
    is-paused: (var-get contract-paused),
    minimum-threshold: (var-get minimum-usage-threshold),
    max-reward-cap: (var-get max-reward-per-period)
  })
)

(define-read-only (is-utility-authorized (utility principal))
  (match (map-get? utilities utility)
    utility-data (get is-authorized utility-data)
    false
  )
)

(define-read-only (check-if-off-peak (hour uint))
  (let
    (
      (peak-start (var-get peak-hour-start))
      (peak-end (var-get peak-hour-end))
    )
    (if (< peak-start peak-end)
      ;; Normal case: peak period doesn't wrap midnight
      (or (< hour peak-start) (>= hour peak-end))
      ;; Wrap case: peak period wraps midnight (e.g., 22-6)
      (and (< hour peak-start) (>= hour peak-end))
    )
  )
)

(define-read-only (get-meter-owner (meter-id (string-ascii 64)))
  (ok (map-get? meter-registry meter-id))
)

;; Private Functions

(define-private (calculate-reward (energy-kwh uint) (hour uint))
  (let
    (
      (base-rate (var-get off-peak-reward-rate))
      (peak-start (var-get peak-hour-start))
      (peak-end (var-get peak-hour-end))
      ;; Calculate time factor based on how deep into off-peak
      (time-factor (calculate-time-factor hour peak-start peak-end))
      ;; Base calculation: energy * rate
      (base-reward (* energy-kwh base-rate))
      ;; Apply time factor multiplier
      (final-reward (/ (* base-reward time-factor) base-reward-multiplier))
    )
    final-reward
  )
)

(define-private (calculate-time-factor (hour uint) (peak-start uint) (peak-end uint))
  ;; Returns multiplier based on how far from peak hours
  ;; Peak transition hours get lower multiplier, deep off-peak gets higher
  (let
    (
      (hours-from-peak-end (if (>= hour peak-end)
                             (- hour peak-end)
                             (+ (- hours-per-day peak-end) hour)))
      (hours-to-peak-start (if (< hour peak-start)
                             (- peak-start hour)
                             (+ peak-start (- hours-per-day hour))))
      (min-distance (if (< hours-from-peak-end hours-to-peak-start)
                      hours-from-peak-end
                      hours-to-peak-start))
    )
    ;; Return multiplier: closer to peak = 100, farther = up to 150
    (if (<= min-distance u1)
      base-reward-multiplier
      (if (<= min-distance u3)
        (+ base-reward-multiplier u25)
        (+ base-reward-multiplier u50)
      )
    )
  )
)

