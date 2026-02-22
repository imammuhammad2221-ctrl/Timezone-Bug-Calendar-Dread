;; title: daylight-saving-edge-case-terror
;; version: 1.0.0
;; summary: Tracks daylight saving time related bugs and terror levels
;; description: A comprehensive system for documenting DST-related bugs with terror ratings,
;;              tracking temporal anomalies, and analyzing patterns in production incidents.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-terror-level (err u202))
(define-constant err-invalid-input (err u203))
(define-constant err-unauthorized (err u204))
(define-constant err-already-resolved (err u205))

;; Terror level scale: 1-10 (1=mild annoyance, 10=production catastrophe)
(define-constant terror-level-min u1)
(define-constant terror-level-max u10)

;; DST anomaly types
(define-constant anomaly-spring-forward u1)
(define-constant anomaly-fall-back u2)
(define-constant anomaly-regional-difference u3)
(define-constant anomaly-historical-change u4)
(define-constant anomaly-clock-sync u5)

;; Maximum field lengths
(define-constant max-issue-description u600)
(define-constant max-timezone-name u100)
(define-constant max-solution-text u400)

;; Data Variables
(define-data-var total-incidents uint u0)
(define-data-var total-affected-users uint u0)
(define-data-var highest-terror-level uint u0)
(define-data-var next-report-id uint u0)
(define-data-var contract-active bool true)

;; Data Maps

;; Store DST incident reports
(define-map dst-incidents
  { report-id: uint }
  {
    reporter: principal,
    terror-level: uint,
    anomaly-type: uint,
    timezone: (string-ascii 100),
    issue-description: (string-ascii 600),
    affected-user-count: uint,
    timestamp-offset-hours: int,
    reported-at: uint,
    resolved: bool,
    resolution-block: (optional uint)
  }
)

;; Track reporter terror experiences
(define-map reporter-profiles
  { reporter: principal }
  {
    total-reports: uint,
    max-terror-experienced: uint,
    total-users-affected: uint,
    first-report-time: uint,
    last-report-time: uint,
    veteran-status: bool
  }
)

;; Track timezone-specific incidents
(define-map timezone-statistics
  { timezone-hash: (buff 32) }
  {
    timezone-name: (string-ascii 100),
    incident-count: uint,
    total-terror-score: uint,
    average-terror: uint,
    most-common-anomaly: uint,
    last-incident-block: uint
  }
)

;; Track anomaly type frequency and impact
(define-map anomaly-analytics
  { anomaly-type: uint }
  {
    total-occurrences: uint,
    cumulative-terror: uint,
    average-terror: uint,
    total-affected-users: uint,
    first-occurrence: uint,
    last-occurrence: uint
  }
)

;; Store solutions and best practices
(define-map incident-solutions
  { report-id: uint }
  {
    solution-text: (string-ascii 400),
    solved-by: principal,
    solution-timestamp: uint,
    community-upvotes: uint
  }
)

;; Track user-reported timestamp discrepancies
(define-map timestamp-discrepancies
  { discrepancy-id: uint }
  {
    report-id: uint,
    expected-timestamp: uint,
    actual-timestamp: uint,
    difference-hours: int,
    user-timezone: (string-ascii 100)
  }
)

;; Private Functions

;; Validate terror level (1-10 scale)
(define-private (is-valid-terror-level (level uint))
  (and (>= level terror-level-min) (<= level terror-level-max))
)

;; Validate anomaly type
(define-private (is-valid-anomaly-type (anomaly-type uint))
  (and (>= anomaly-type anomaly-spring-forward) (<= anomaly-type anomaly-clock-sync))
)

;; Hash timezone name for indexing
(define-private (hash-timezone (timezone (string-ascii 100)))
  (sha256 (unwrap-panic (to-consensus-buff? timezone)))
)

;; Calculate average from total and count
(define-private (calculate-average (total uint) (count uint))
  (if (> count u0)
    (/ total count)
    u0
  )
)

;; Determine veteran status (5+ reports with terror >= 7)
(define-private (is-veteran (total-reports uint) (max-terror uint))
  (and (>= total-reports u5) (>= max-terror u7))
)

;; Update reporter profile
(define-private (update-reporter-profile 
    (reporter principal) 
    (terror-level uint) 
    (affected-users uint)
  )
  (let
    (
      (current-profile (default-to
        {
          total-reports: u0,
          max-terror-experienced: u0,
          total-users-affected: u0,
          first-report-time: stacks-block-height,
          last-report-time: stacks-block-height,
          veteran-status: false
        }
        (map-get? reporter-profiles { reporter: reporter })
      ))
      (new-total-reports (+ (get total-reports current-profile) u1))
      (new-max-terror (if (> terror-level (get max-terror-experienced current-profile))
        terror-level
        (get max-terror-experienced current-profile)
      ))
      (new-total-affected (+ (get total-users-affected current-profile) affected-users))
      (new-veteran-status (is-veteran new-total-reports new-max-terror))
    )
    (map-set reporter-profiles
      { reporter: reporter }
      {
        total-reports: new-total-reports,
        max-terror-experienced: new-max-terror,
        total-users-affected: new-total-affected,
        first-report-time: (get first-report-time current-profile),
        last-report-time: stacks-block-height,
        veteran-status: new-veteran-status
      }
    )
    true
  )
)

;; Update timezone statistics
(define-private (update-timezone-stats
    (timezone (string-ascii 100))
    (anomaly-type uint)
    (terror-level uint)
  )
  (let
    (
      (tz-hash (hash-timezone timezone))
      (current-stats (map-get? timezone-statistics { timezone-hash: tz-hash }))
    )
    (match current-stats
      existing-stats
      (let
        (
          (new-count (+ (get incident-count existing-stats) u1))
          (new-total-terror (+ (get total-terror-score existing-stats) terror-level))
          (new-avg (calculate-average new-total-terror new-count))
        )
        (map-set timezone-statistics
          { timezone-hash: tz-hash }
          {
            timezone-name: timezone,
            incident-count: new-count,
            total-terror-score: new-total-terror,
            average-terror: new-avg,
            most-common-anomaly: anomaly-type,
            last-incident-block: stacks-block-height
          }
        )
      )
      (map-set timezone-statistics
        { timezone-hash: tz-hash }
        {
          timezone-name: timezone,
          incident-count: u1,
          total-terror-score: terror-level,
          average-terror: terror-level,
          most-common-anomaly: anomaly-type,
          last-incident-block: stacks-block-height
        }
      )
    )
    true
  )
)

;; Update anomaly analytics
(define-private (update-anomaly-analytics
    (anomaly-type uint)
    (terror-level uint)
    (affected-users uint)
  )
  (let
    (
      (current-analytics (map-get? anomaly-analytics { anomaly-type: anomaly-type }))
    )
    (match current-analytics
      existing-analytics
      (let
        (
          (new-occurrences (+ (get total-occurrences existing-analytics) u1))
          (new-cumulative-terror (+ (get cumulative-terror existing-analytics) terror-level))
          (new-avg (calculate-average new-cumulative-terror new-occurrences))
          (new-affected (+ (get total-affected-users existing-analytics) affected-users))
        )
        (map-set anomaly-analytics
          { anomaly-type: anomaly-type }
          {
            total-occurrences: new-occurrences,
            cumulative-terror: new-cumulative-terror,
            average-terror: new-avg,
            total-affected-users: new-affected,
            first-occurrence: (get first-occurrence existing-analytics),
            last-occurrence: stacks-block-height
          }
        )
      )
      (map-set anomaly-analytics
        { anomaly-type: anomaly-type }
        {
          total-occurrences: u1,
          cumulative-terror: terror-level,
          average-terror: terror-level,
          total-affected-users: affected-users,
          first-occurrence: stacks-block-height,
          last-occurrence: stacks-block-height
        }
      )
    )
    true
  )
)

;; Public Functions

;; Report a DST-related incident
(define-public (report-dst-incident
    (terror-level uint)
    (anomaly-type uint)
    (timezone (string-ascii 100))
    (issue-description (string-ascii 600))
    (affected-user-count uint)
    (timestamp-offset-hours int)
  )
  (let
    (
      (report-id (var-get next-report-id))
      (reporter tx-sender)
    )
    ;; Validations
    (asserts! (var-get contract-active) (err u206))
    (asserts! (is-valid-terror-level terror-level) err-invalid-terror-level)
    (asserts! (is-valid-anomaly-type anomaly-type) err-invalid-input)
    (asserts! (> (len timezone) u0) err-invalid-input)
    (asserts! (> (len issue-description) u0) err-invalid-input)
    (asserts! (<= (len issue-description) max-issue-description) err-invalid-input)

    ;; Store incident report
    (map-set dst-incidents
      { report-id: report-id }
      {
        reporter: reporter,
        terror-level: terror-level,
        anomaly-type: anomaly-type,
        timezone: timezone,
        issue-description: issue-description,
        affected-user-count: affected-user-count,
        timestamp-offset-hours: timestamp-offset-hours,
        reported-at: stacks-block-height,
        resolved: false,
        resolution-block: none
      }
    )

    ;; Update global statistics
    (var-set total-incidents (+ (var-get total-incidents) u1))
    (var-set total-affected-users (+ (var-get total-affected-users) affected-user-count))
    (var-set next-report-id (+ report-id u1))
    
    ;; Update highest terror level if necessary
    (if (> terror-level (var-get highest-terror-level))
      (var-set highest-terror-level terror-level)
      true
    )

    ;; Update analytics
    (update-reporter-profile reporter terror-level affected-user-count)
    (update-timezone-stats timezone anomaly-type terror-level)
    (update-anomaly-analytics anomaly-type terror-level affected-user-count)

    ;; Emit event
    (print {
      event: "dst-incident-reported",
      report-id: report-id,
      reporter: reporter,
      terror-level: terror-level,
      anomaly-type: anomaly-type,
      timezone: timezone
    })

    (ok report-id)
  )
)

;; Submit a solution for an incident
(define-public (submit-solution
    (report-id uint)
    (solution-text (string-ascii 400))
  )
  (let
    (
      (incident (unwrap! (map-get? dst-incidents { report-id: report-id }) err-not-found))
      (solver tx-sender)
    )
    (asserts! (> (len solution-text) u0) err-invalid-input)
    (asserts! (<= (len solution-text) max-solution-text) err-invalid-input)

    (map-set incident-solutions
      { report-id: report-id }
      {
        solution-text: solution-text,
        solved-by: solver,
        solution-timestamp: stacks-block-height,
        community-upvotes: u0
      }
    )

    (print { event: "solution-submitted", report-id: report-id, solver: solver })
    (ok true)
  )
)

;; Mark incident as resolved
(define-public (resolve-dst-incident (report-id uint))
  (let
    (
      (incident (unwrap! (map-get? dst-incidents { report-id: report-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get reporter incident)) err-unauthorized)
    (asserts! (not (get resolved incident)) err-already-resolved)

    (map-set dst-incidents
      { report-id: report-id }
      (merge incident { resolved: true, resolution-block: (some stacks-block-height) })
    )

    (print { event: "incident-resolved", report-id: report-id })
    (ok true)
  )
)

;; Upvote a solution
(define-public (upvote-solution (report-id uint))
  (let
    (
      (solution (unwrap! (map-get? incident-solutions { report-id: report-id }) err-not-found))
    )
    (map-set incident-solutions
      { report-id: report-id }
      (merge solution { community-upvotes: (+ (get community-upvotes solution) u1) })
    )
    (ok true)
  )
)

;; Deactivate contract (emergency)
(define-public (deactivate-contract)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-active false)
    (print { event: "contract-deactivated" })
    (ok true)
  )
)

;; Reactivate contract
(define-public (reactivate-contract)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-active true)
    (print { event: "contract-reactivated" })
    (ok true)
  )
)

;; Read-Only Functions

;; Get incident details
(define-read-only (get-incident (report-id uint))
  (ok (map-get? dst-incidents { report-id: report-id }))
)

;; Get reporter profile
(define-read-only (get-reporter-profile (reporter principal))
  (ok (map-get? reporter-profiles { reporter: reporter }))
)

;; Get timezone statistics
(define-read-only (get-timezone-stats (timezone (string-ascii 100)))
  (let
    ((tz-hash (hash-timezone timezone)))
    (ok (map-get? timezone-statistics { timezone-hash: tz-hash }))
  )
)

;; Get anomaly analytics
(define-read-only (get-anomaly-analytics (anomaly-type uint))
  (ok (map-get? anomaly-analytics { anomaly-type: anomaly-type }))
)

;; Get solution for incident
(define-read-only (get-solution (report-id uint))
  (ok (map-get? incident-solutions { report-id: report-id }))
)

;; Get global statistics
(define-read-only (get-global-stats)
  (ok {
    total-incidents: (var-get total-incidents),
    total-affected-users: (var-get total-affected-users),
    highest-terror-level: (var-get highest-terror-level),
    next-report-id: (var-get next-report-id)
  })
)

;; Check if contract is active
(define-read-only (is-contract-active)
  (ok (var-get contract-active))
)

;; Get contract owner
(define-read-only (get-owner)
  (ok contract-owner)
)

