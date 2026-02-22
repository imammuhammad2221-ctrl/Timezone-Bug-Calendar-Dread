;; title: date-constructor-naive-mistake-count
;; version: 1.0.0
;; summary: Tracks naive Date constructor usage mistakes in development
;; description: A smart contract system for logging and analyzing common JavaScript Date constructor
;;              mistakes, helping developers learn from historical patterns and avoid timezone pitfalls.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-severity (err u102))
(define-constant err-invalid-input (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-unauthorized (err u105))

;; Severity levels: 1=Minor, 2=Moderate, 3=Critical, 4=Catastrophic
(define-constant severity-minor u1)
(define-constant severity-moderate u2)
(define-constant severity-critical u3)
(define-constant severity-catastrophic u4)

;; Maximum allowed values for validation
(define-constant max-description-length u500)
(define-constant max-pattern-length u200)

;; Data Variables
(define-data-var total-mistakes uint u0)
(define-data-var total-developers uint u0)
(define-data-var contract-paused bool false)
(define-data-var next-incident-id uint u0)

;; Data Maps

;; Store individual mistake incidents
(define-map incidents
  { incident-id: uint }
  {
    reporter: principal,
    mistake-pattern: (string-ascii 200),
    description: (string-ascii 500),
    severity: uint,
    timestamp: uint,
    block-height: uint,
    affected-users: uint,
    resolved: bool
  }
)

;; Track developer mistake counts
(define-map developer-stats
  { developer: principal }
  {
    total-reported: uint,
    critical-count: uint,
    last-report-time: uint,
    reputation-score: uint
  }
)

;; Track mistake patterns frequency
(define-map pattern-frequency
  { pattern-hash: (buff 32) }
  {
    pattern-name: (string-ascii 200),
    occurrence-count: uint,
    first-seen: uint,
    last-seen: uint,
    total-affected-users: uint
  }
)

;; Track authorized reporters (can be expanded for moderation)
(define-map authorized-reporters
  { reporter: principal }
  { authorized: bool, authorization-time: uint }
)

;; Private Functions

;; Validate severity level
(define-private (is-valid-severity (severity uint))
  (and (>= severity severity-minor) (<= severity severity-catastrophic))
)

;; Calculate reputation score based on reporting activity
(define-private (calculate-reputation (total-reports uint) (critical-reports uint))
  (+ (* total-reports u10) (* critical-reports u50))
)

;; Generate hash for pattern tracking
(define-private (hash-pattern (pattern (string-ascii 200)))
  (sha256 (unwrap-panic (to-consensus-buff? pattern)))
)

;; Check if string length is valid
(define-private (is-valid-string-length (str (string-ascii 500)) (max-len uint))
  (<= (len str) max-len)
)

;; Update developer statistics
(define-private (update-developer-stats (developer principal) (severity uint))
  (let
    (
      (current-stats (default-to
        { total-reported: u0, critical-count: u0, last-report-time: u0, reputation-score: u0 }
        (map-get? developer-stats { developer: developer })
      ))
      (new-total (+ (get total-reported current-stats) u1))
      (new-critical (if (>= severity severity-critical)
        (+ (get critical-count current-stats) u1)
        (get critical-count current-stats)
      ))
      (new-reputation (calculate-reputation new-total new-critical))
    )
    (map-set developer-stats
      { developer: developer }
      {
        total-reported: new-total,
        critical-count: new-critical,
        last-report-time: stacks-block-height,
        reputation-score: new-reputation
      }
    )
    true
  )
)

;; Update pattern frequency tracking
(define-private (update-pattern-frequency (pattern (string-ascii 200)) (affected-users uint))
  (let
    (
      (pattern-hash (hash-pattern pattern))
      (current-pattern (map-get? pattern-frequency { pattern-hash: pattern-hash }))
    )
    (match current-pattern
      existing-pattern
      (map-set pattern-frequency
        { pattern-hash: pattern-hash }
        {
          pattern-name: pattern,
          occurrence-count: (+ (get occurrence-count existing-pattern) u1),
          first-seen: (get first-seen existing-pattern),
          last-seen: stacks-block-height,
          total-affected-users: (+ (get total-affected-users existing-pattern) affected-users)
        }
      )
      (map-set pattern-frequency
        { pattern-hash: pattern-hash }
        {
          pattern-name: pattern,
          occurrence-count: u1,
          first-seen: stacks-block-height,
          last-seen: stacks-block-height,
          total-affected-users: affected-users
        }
      )
    )
    true
  )
)

;; Public Functions

;; Report a new Date constructor mistake
(define-public (report-mistake
    (pattern (string-ascii 200))
    (description (string-ascii 500))
    (severity uint)
    (affected-users uint)
  )
  (let
    (
      (incident-id (var-get next-incident-id))
      (reporter tx-sender)
    )
    ;; Validations
    (asserts! (not (var-get contract-paused)) (err u106))
    (asserts! (is-valid-severity severity) err-invalid-severity)
    (asserts! (> (len pattern) u0) err-invalid-input)
    (asserts! (> (len description) u0) err-invalid-input)
    (asserts! (is-valid-string-length pattern max-pattern-length) err-invalid-input)
    (asserts! (is-valid-string-length description max-description-length) err-invalid-input)

    ;; Store incident
    (map-set incidents
      { incident-id: incident-id }
      {
        reporter: reporter,
        mistake-pattern: pattern,
        description: description,
        severity: severity,
        timestamp: stacks-block-height,
        block-height: stacks-block-height,
        affected-users: affected-users,
        resolved: false
      }
    )

    ;; Update statistics
    (var-set total-mistakes (+ (var-get total-mistakes) u1))
    (var-set next-incident-id (+ incident-id u1))

    ;; Update developer stats
    (update-developer-stats reporter severity)

    ;; Update pattern frequency
    (update-pattern-frequency pattern affected-users)

    ;; Emit event
    (print {
      event: "mistake-reported",
      incident-id: incident-id,
      reporter: reporter,
      severity: severity,
      pattern: pattern
    })

    (ok incident-id)
  )
)

;; Mark an incident as resolved
(define-public (resolve-incident (incident-id uint))
  (let
    (
      (incident (unwrap! (map-get? incidents { incident-id: incident-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get reporter incident)) err-unauthorized)
    (asserts! (not (get resolved incident)) err-invalid-input)

    (map-set incidents
      { incident-id: incident-id }
      (merge incident { resolved: true })
    )

    (print { event: "incident-resolved", incident-id: incident-id })
    (ok true)
  )
)

;; Authorize a reporter (contract owner only)
(define-public (authorize-reporter (reporter principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-reporters
      { reporter: reporter }
      { authorized: true, authorization-time: stacks-block-height }
    )
    (ok true)
  )
)

;; Pause contract (emergency function)
(define-public (pause-contract)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused true)
    (print { event: "contract-paused" })
    (ok true)
  )
)

;; Unpause contract
(define-public (unpause-contract)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused false)
    (print { event: "contract-unpaused" })
    (ok true)
  )
)

;; Read-Only Functions

;; Get incident details
(define-read-only (get-incident (incident-id uint))
  (ok (map-get? incidents { incident-id: incident-id }))
)

;; Get developer statistics
(define-read-only (get-developer-stats (developer principal))
  (ok (map-get? developer-stats { developer: developer }))
)

;; Get pattern frequency
(define-read-only (get-pattern-stats (pattern (string-ascii 200)))
  (let
    ((pattern-hash (hash-pattern pattern)))
    (ok (map-get? pattern-frequency { pattern-hash: pattern-hash }))
  )
)

;; Get total mistakes count
(define-read-only (get-total-mistakes)
  (ok (var-get total-mistakes))
)

;; Get contract status
(define-read-only (is-contract-paused)
  (ok (var-get contract-paused))
)

;; Get next incident ID
(define-read-only (get-next-incident-id)
  (ok (var-get next-incident-id))
)

;; Check if reporter is authorized
(define-read-only (is-reporter-authorized (reporter principal))
  (ok (default-to false (get authorized (map-get? authorized-reporters { reporter: reporter }))))
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (ok contract-owner)
)

