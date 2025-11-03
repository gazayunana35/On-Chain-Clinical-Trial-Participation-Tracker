(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-status (err u104))
(define-constant err-trial-not-active (err u105))
(define-constant err-already-enrolled (err u106))
(define-constant err-insufficient-funds (err u107))
(define-constant err-milestone-not-found (err u108))
(define-constant err-milestone-already-completed (err u109))
(define-constant err-milestone-not-completed (err u110))

(define-constant err-notification-not-found (err u111))
(define-constant err-notification-already-read (err u112))

(define-constant err-adverse-event-not-found (err u113))
(define-constant err-invalid-severity (err u114))
(define-constant err-already-acknowledged (err u115))

(define-constant err-consent-not-found (err u116))
(define-constant err-consent-already-provided (err u117))
(define-constant err-consent-not-given (err u118))
(define-constant err-invalid-consent-type (err u119))

(define-data-var consent-template-counter uint u0)

(define-data-var adverse-event-counter uint u0)

(define-data-var notification-counter uint u0)

(define-data-var milestone-counter uint u0)
(define-data-var trial-counter uint u0)
(define-data-var participant-counter uint u0)

(define-map trials
  { trial-id: uint }
  {
    name: (string-ascii 100),
    description: (string-ascii 500),
    researcher: principal,
    reward-per-participant: uint,
    max-participants: uint,
    current-participants: uint,
    status: (string-ascii 20),
    start-block: uint,
    end-block: uint,
    total-budget: uint,
    remaining-budget: uint
  }
)

(define-map participants
  { participant-id: uint }
  {
    participant: principal,
    trial-id: uint,
    enrollment-block: uint,
    completion-status: (string-ascii 20),
    reward-claimed: bool,
    data-submitted: bool
  }
)

(define-map trial-participants
  { trial-id: uint, participant: principal }
  { participant-id: uint, enrolled: bool }
)

(define-map participant-data
  { participant-id: uint }
  {
    data-hash: (buff 32),
    submission-block: uint,
    verified: bool
  }
)

(define-map trial-results
  { trial-id: uint }
  {
    results-hash: (buff 32),
    publication-block: uint,
    verified: bool,
    published-by: principal
  }
)

(define-public (create-trial 
  (name (string-ascii 100))
  (description (string-ascii 500))
  (reward-per-participant uint)
  (max-participants uint)
  (duration-blocks uint))
  (let
    (
      (trial-id (+ (var-get trial-counter) u1))
      (total-budget (* reward-per-participant max-participants))
    )
    (asserts! (>= (stx-get-balance tx-sender) total-budget) err-insufficient-funds)
    (try! (stx-transfer? total-budget tx-sender (as-contract tx-sender)))
    (map-set trials
      { trial-id: trial-id }
      {
        name: name,
        description: description,
        researcher: tx-sender,
        reward-per-participant: reward-per-participant,
        max-participants: max-participants,
        current-participants: u0,
        status: "active",
        start-block: stacks-block-height,
        end-block: (+ stacks-block-height duration-blocks),
        total-budget: total-budget,
        remaining-budget: total-budget
      }
    )
    (var-set trial-counter trial-id)
    (ok trial-id)
  )
)

(define-public (enroll-participant (trial-id uint))
  (let
    (
      (trial (unwrap! (map-get? trials { trial-id: trial-id }) err-not-found))
      (participant-id (+ (var-get participant-counter) u1))
    )
    (asserts! (is-eq (get status trial) "active") err-trial-not-active)
    (asserts! (< (get current-participants trial) (get max-participants trial)) err-invalid-status)
    (asserts! (< stacks-block-height (get end-block trial)) err-trial-not-active)
    (asserts! (is-none (map-get? trial-participants { trial-id: trial-id, participant: tx-sender })) err-already-enrolled)
    
    (map-set participants
      { participant-id: participant-id }
      {
        participant: tx-sender,
        trial-id: trial-id,
        enrollment-block: stacks-block-height,
        completion-status: "enrolled",
        reward-claimed: false,
        data-submitted: false
      }
    )
    
    (map-set trial-participants
      { trial-id: trial-id, participant: tx-sender }
      { participant-id: participant-id, enrolled: true }
    )
    
    (map-set trials
      { trial-id: trial-id }
      (merge trial { current-participants: (+ (get current-participants trial) u1) })
    )
    
    (var-set participant-counter participant-id)
    (ok participant-id)
  )
)

(define-public (submit-data (participant-id uint) (data-hash (buff 32)))
  (let
    (
      (participant-info (unwrap! (map-get? participants { participant-id: participant-id }) err-not-found))
    )
    (asserts! (is-eq (get participant participant-info) tx-sender) err-unauthorized)
    (asserts! (is-eq (get completion-status participant-info) "enrolled") err-invalid-status)
    
    (map-set participant-data
      { participant-id: participant-id }
      {
        data-hash: data-hash,
        submission-block: stacks-block-height,
        verified: false
      }
    )
    
    (map-set participants
      { participant-id: participant-id }
      (merge participant-info { 
        data-submitted: true,
        completion-status: "data-submitted"
      })
    )
    
    (ok true)
  )
)

(define-public (verify-participant-data (participant-id uint))
  (let
    (
      (participant-info (unwrap! (map-get? participants { participant-id: participant-id }) err-not-found))
      (trial (unwrap! (map-get? trials { trial-id: (get trial-id participant-info) }) err-not-found))
      (data-info (unwrap! (map-get? participant-data { participant-id: participant-id }) err-not-found))
    )
    (asserts! (is-eq (get researcher trial) tx-sender) err-unauthorized)
    (asserts! (is-eq (get data-submitted participant-info) true) err-invalid-status)
    
    (map-set participant-data
      { participant-id: participant-id }
      (merge data-info { verified: true })
    )
    
    (map-set participants
      { participant-id: participant-id }
      (merge participant-info { completion-status: "completed" })
    )
    
    (ok true)
  )
)

(define-public (claim-reward (participant-id uint))
  (let
    (
      (participant-info (unwrap! (map-get? participants { participant-id: participant-id }) err-not-found))
      (trial (unwrap! (map-get? trials { trial-id: (get trial-id participant-info) }) err-not-found))
      (data-info (unwrap! (map-get? participant-data { participant-id: participant-id }) err-not-found))
    )
    (asserts! (is-eq (get participant participant-info) tx-sender) err-unauthorized)
    (asserts! (is-eq (get completion-status participant-info) "completed") err-invalid-status)
    (asserts! (is-eq (get verified data-info) true) err-invalid-status)
    (asserts! (is-eq (get reward-claimed participant-info) false) err-already-exists)
    
    (try! (as-contract (stx-transfer? (get reward-per-participant trial) tx-sender (get participant participant-info))))
    
    (map-set participants
      { participant-id: participant-id }
      (merge participant-info { reward-claimed: true })
    )
    
    (map-set trials
      { trial-id: (get trial-id participant-info) }
      (merge trial { 
        remaining-budget: (- (get remaining-budget trial) (get reward-per-participant trial))
      })
    )
    
    (ok true)
  )
)

(define-public (publish-results (trial-id uint) (results-hash (buff 32)))
  (let
    (
      (trial (unwrap! (map-get? trials { trial-id: trial-id }) err-not-found))
    )
    (asserts! (is-eq (get researcher trial) tx-sender) err-unauthorized)
    (asserts! (>= stacks-block-height (get end-block trial)) err-trial-not-active)
    
    (map-set trial-results
      { trial-id: trial-id }
      {
        results-hash: results-hash,
        publication-block: stacks-block-height,
        verified: true,
        published-by: tx-sender
      }
    )
    
    (map-set trials
      { trial-id: trial-id }
      (merge trial { status: "completed" })
    )
    
    (ok true)
  )
)

(define-public (close-trial (trial-id uint))
  (let
    (
      (trial (unwrap! (map-get? trials { trial-id: trial-id }) err-not-found))
    )
    (asserts! (is-eq (get researcher trial) tx-sender) err-unauthorized)
    (asserts! (> (get remaining-budget trial) u0) err-insufficient-funds)
    
    (try! (as-contract (stx-transfer? (get remaining-budget trial) tx-sender (get researcher trial))))
    
    (map-set trials
      { trial-id: trial-id }
      (merge trial { 
        status: "closed",
        remaining-budget: u0
      })
    )
    
    (ok true)
  )
)

(define-read-only (get-trial (trial-id uint))
  (map-get? trials { trial-id: trial-id })
)

(define-read-only (get-participant (participant-id uint))
  (map-get? participants { participant-id: participant-id })
)

(define-read-only (get-participant-data (participant-id uint))
  (map-get? participant-data { participant-id: participant-id })
)

(define-read-only (get-trial-results (trial-id uint))
  (map-get? trial-results { trial-id: trial-id })
)

(define-read-only (get-trial-counter)
  (var-get trial-counter)
)

(define-read-only (get-participant-counter)
  (var-get participant-counter)
)

(define-read-only (is-participant-enrolled (trial-id uint) (participant principal))
  (map-get? trial-participants { trial-id: trial-id, participant: participant })
)


(define-map trial-milestones
  { trial-id: uint, milestone-id: uint }
  {
    name: (string-ascii 50),
    description: (string-ascii 200),
    reward-percentage: uint,
    required-block: uint,
    created-block: uint
  }
)

(define-map participant-milestones
  { participant-id: uint, milestone-id: uint }
  {
    completed: bool,
    completion-block: uint,
    verified: bool,
    reward-claimed: bool
  }
)

(define-public (create-milestone 
  (trial-id uint)
  (name (string-ascii 50))
  (description (string-ascii 200))
  (reward-percentage uint)
  (required-block uint))
  (let
    (
      (trial (unwrap! (map-get? trials { trial-id: trial-id }) err-not-found))
      (milestone-id (+ (var-get milestone-counter) u1))
    )
    (asserts! (is-eq (get researcher trial) tx-sender) err-unauthorized)
    (asserts! (<= reward-percentage u100) err-invalid-status)
    (asserts! (> required-block stacks-block-height) err-invalid-status)
    
    (map-set trial-milestones
      { trial-id: trial-id, milestone-id: milestone-id }
      {
        name: name,
        description: description,
        reward-percentage: reward-percentage,
        required-block: required-block,
        created-block: stacks-block-height
      }
    )
    
    (var-set milestone-counter milestone-id)
    (ok milestone-id)
  )
)

(define-public (complete-milestone (participant-id uint) (milestone-id uint))
  (let
    (
      (participant-info (unwrap! (map-get? participants { participant-id: participant-id }) err-not-found))
      (milestone (unwrap! (map-get? trial-milestones { trial-id: (get trial-id participant-info), milestone-id: milestone-id }) err-milestone-not-found))
      (existing-progress (map-get? participant-milestones { participant-id: participant-id, milestone-id: milestone-id }))
    )
    (asserts! (is-eq (get participant participant-info) tx-sender) err-unauthorized)
    (asserts! (is-none existing-progress) err-milestone-already-completed)
    (asserts! (>= stacks-block-height (get required-block milestone)) err-invalid-status)
    
    (map-set participant-milestones
      { participant-id: participant-id, milestone-id: milestone-id }
      {
        completed: true,
        completion-block: stacks-block-height,
        verified: false,
        reward-claimed: false
      }
    )
    
    (ok true)
  )
)

(define-public (verify-milestone (participant-id uint) (milestone-id uint))
  (let
    (
      (participant-info (unwrap! (map-get? participants { participant-id: participant-id }) err-not-found))
      (trial (unwrap! (map-get? trials { trial-id: (get trial-id participant-info) }) err-not-found))
      (milestone-progress (unwrap! (map-get? participant-milestones { participant-id: participant-id, milestone-id: milestone-id }) err-milestone-not-found))
    )
    (asserts! (is-eq (get researcher trial) tx-sender) err-unauthorized)
    (asserts! (is-eq (get completed milestone-progress) true) err-milestone-not-completed)
    
    (map-set participant-milestones
      { participant-id: participant-id, milestone-id: milestone-id }
      (merge milestone-progress { verified: true })
    )
    
    (ok true)
  )
)

(define-read-only (get-milestone (trial-id uint) (milestone-id uint))
  (map-get? trial-milestones { trial-id: trial-id, milestone-id: milestone-id })
)

(define-read-only (get-participant-milestone (participant-id uint) (milestone-id uint))
  (map-get? participant-milestones { participant-id: participant-id, milestone-id: milestone-id })
)

(define-map participant-reputation
  { participant: principal }
  {
    total-trials: uint,
    completed-trials: uint,
    verified-submissions: uint,
    reputation-score: uint,
    last-updated: uint
  }
)

(define-map reputation-rewards
  { participant: principal, trial-id: uint }
  {
    base-reward: uint,
    reputation-bonus: uint,
    total-reward: uint
  }
)

(define-public (update-participant-reputation (participant-id uint))
  (let
    (
      (participant-info (unwrap! (map-get? participants { participant-id: participant-id }) err-not-found))
      (participant-principal (get participant participant-info))
      (current-rep (default-to 
        { total-trials: u0, completed-trials: u0, verified-submissions: u0, reputation-score: u0, last-updated: u0 }
        (map-get? participant-reputation { participant: participant-principal })))
      (data-info (map-get? participant-data { participant-id: participant-id }))
      (is-verified (match data-info some-data (get verified some-data) false))
      (is-completed (is-eq (get completion-status participant-info) "completed"))
      (new-completed (if is-completed (+ (get completed-trials current-rep) u1) (get completed-trials current-rep)))
      (new-verified (if is-verified (+ (get verified-submissions current-rep) u1) (get verified-submissions current-rep)))
      (new-total (+ (get total-trials current-rep) u1))
      (completion-rate (if (> new-total u0) (/ (* new-completed u100) new-total) u0))
      (verification-rate (if (> new-total u0) (/ (* new-verified u100) new-total) u0))
      (new-score (/ (+ completion-rate verification-rate) u2))
    )
    (map-set participant-reputation
      { participant: participant-principal }
      {
        total-trials: new-total,
        completed-trials: new-completed,
        verified-submissions: new-verified,
        reputation-score: new-score,
        last-updated: stacks-block-height
      }
    )
    (ok new-score)
  )
)

(define-public (claim-reward-with-reputation-bonus (participant-id uint))
  (let
    (
      (participant-info (unwrap! (map-get? participants { participant-id: participant-id }) err-not-found))
      (trial (unwrap! (map-get? trials { trial-id: (get trial-id participant-info) }) err-not-found))
      (participant-principal (get participant participant-info))
      (reputation (default-to 
        { total-trials: u0, completed-trials: u0, verified-submissions: u0, reputation-score: u0, last-updated: u0 }
        (map-get? participant-reputation { participant: participant-principal })))
      (base-reward (get reward-per-participant trial))
      (reputation-score (get reputation-score reputation))
      (bonus-multiplier (if (>= reputation-score u80) u25 (if (>= reputation-score u60) u15 (if (>= reputation-score u40) u10 u0))))
      (reputation-bonus (/ (* base-reward bonus-multiplier) u100))
      (total-reward (+ base-reward reputation-bonus))
    )
    (asserts! (is-eq (get participant participant-info) tx-sender) err-unauthorized)
    (asserts! (is-eq (get completion-status participant-info) "completed") err-invalid-status)
    (asserts! (is-eq (get reward-claimed participant-info) false) err-already-exists)
    
    (try! (as-contract (stx-transfer? total-reward tx-sender participant-principal)))
    
    (map-set reputation-rewards
      { participant: participant-principal, trial-id: (get trial-id participant-info) }
      {
        base-reward: base-reward,
        reputation-bonus: reputation-bonus,
        total-reward: total-reward
      }
    )
    
    (map-set participants
      { participant-id: participant-id }
      (merge participant-info { reward-claimed: true })
    )
    
    (ok total-reward)
  )
)

(define-read-only (get-participant-reputation (participant principal))
  (map-get? participant-reputation { participant: participant })
)

(define-read-only (get-reputation-reward (participant principal) (trial-id uint))
  (map-get? reputation-rewards { participant: participant, trial-id: trial-id })
)


(define-map trial-notifications
  { notification-id: uint }
  {
    trial-id: uint,
    sender: principal,
    message: (string-ascii 300),
    notification-type: (string-ascii 20),
    target-audience: (string-ascii 20),
    created-block: uint,
    expires-block: uint,
    priority: uint
  }
)

(define-map participant-notification-status
  { participant: principal, notification-id: uint }
  {
    read: bool,
    read-block: uint
  }
)

(define-public (create-notification
  (trial-id uint)
  (message (string-ascii 300))
  (notification-type (string-ascii 20))
  (target-audience (string-ascii 20))
  (duration-blocks uint)
  (priority uint))
  (let
    (
      (trial (unwrap! (map-get? trials { trial-id: trial-id }) err-not-found))
      (notification-id (+ (var-get notification-counter) u1))
    )
    (asserts! (is-eq (get researcher trial) tx-sender) err-unauthorized)
    (asserts! (<= priority u5) err-invalid-status)
    
    (map-set trial-notifications
      { notification-id: notification-id }
      {
        trial-id: trial-id,
        sender: tx-sender,
        message: message,
        notification-type: notification-type,
        target-audience: target-audience,
        created-block: stacks-block-height,
        expires-block: (+ stacks-block-height duration-blocks),
        priority: priority
      }
    )
    
    (var-set notification-counter notification-id)
    (ok notification-id)
  )
)

(define-public (mark-notification-read (notification-id uint))
  (let
    (
      (notification (unwrap! (map-get? trial-notifications { notification-id: notification-id }) err-notification-not-found))
      (existing-status (map-get? participant-notification-status { participant: tx-sender, notification-id: notification-id }))
    )
    (asserts! (< stacks-block-height (get expires-block notification)) err-notification-not-found)
    (asserts! (is-none existing-status) err-notification-already-read)
    
    (map-set participant-notification-status
      { participant: tx-sender, notification-id: notification-id }
      {
        read: true,
        read-block: stacks-block-height
      }
    )
    
    (ok true)
  )
)

(define-read-only (get-notification (notification-id uint))
  (map-get? trial-notifications { notification-id: notification-id })
)

(define-read-only (get-notification-status (participant principal) (notification-id uint))
  (map-get? participant-notification-status { participant: participant, notification-id: notification-id })
)

(define-read-only (get-notification-counter)
  (var-get notification-counter)
)


(define-map adverse-events
  { event-id: uint }
  {
    participant-id: uint,
    trial-id: uint,
    reporter: principal,
    severity: uint,
    description: (string-ascii 500),
    reported-block: uint,
    days-since-enrollment: uint,
    acknowledged: bool,
    acknowledged-by: (optional principal),
    acknowledged-block: uint,
    escalated: bool,
    resolution-notes: (string-ascii 300)
  }
)

(define-map trial-safety-stats
  { trial-id: uint }
  {
    total-events: uint,
    mild-events: uint,
    moderate-events: uint,
    severe-events: uint,
    critical-events: uint,
    acknowledged-events: uint,
    escalated-events: uint
  }
)

(define-public (report-adverse-event
  (participant-id uint)
  (severity uint)
  (description (string-ascii 500)))
  (let
    (
      (participant-info (unwrap! (map-get? participants { participant-id: participant-id }) err-not-found))
      (event-id (+ (var-get adverse-event-counter) u1))
      (trial-id (get trial-id participant-info))
      (days-elapsed (- stacks-block-height (get enrollment-block participant-info)))
      (current-stats (default-to
        { total-events: u0, mild-events: u0, moderate-events: u0, severe-events: u0, critical-events: u0, acknowledged-events: u0, escalated-events: u0 }
        (map-get? trial-safety-stats { trial-id: trial-id })))
    )
    (asserts! (is-eq (get participant participant-info) tx-sender) err-unauthorized)
    (asserts! (and (>= severity u1) (<= severity u4)) err-invalid-severity)
    
    (map-set adverse-events
      { event-id: event-id }
      {
        participant-id: participant-id,
        trial-id: trial-id,
        reporter: tx-sender,
        severity: severity,
        description: description,
        reported-block: stacks-block-height,
        days-since-enrollment: days-elapsed,
        acknowledged: false,
        acknowledged-by: none,
        acknowledged-block: u0,
        escalated: false,
        resolution-notes: ""
      }
    )
    
    (map-set trial-safety-stats
      { trial-id: trial-id }
      {
        total-events: (+ (get total-events current-stats) u1),
        mild-events: (if (is-eq severity u1) (+ (get mild-events current-stats) u1) (get mild-events current-stats)),
        moderate-events: (if (is-eq severity u2) (+ (get moderate-events current-stats) u1) (get moderate-events current-stats)),
        severe-events: (if (is-eq severity u3) (+ (get severe-events current-stats) u1) (get severe-events current-stats)),
        critical-events: (if (is-eq severity u4) (+ (get critical-events current-stats) u1) (get critical-events current-stats)),
        acknowledged-events: (get acknowledged-events current-stats),
        escalated-events: (get escalated-events current-stats)
      }
    )
    
    (var-set adverse-event-counter event-id)
    (ok event-id)
  )
)

(define-public (acknowledge-adverse-event (event-id uint) (resolution-notes (string-ascii 300)))
  (let
    (
      (event (unwrap! (map-get? adverse-events { event-id: event-id }) err-adverse-event-not-found))
      (trial (unwrap! (map-get? trials { trial-id: (get trial-id event) }) err-not-found))
      (current-stats (unwrap! (map-get? trial-safety-stats { trial-id: (get trial-id event) }) err-not-found))
    )
    (asserts! (is-eq (get researcher trial) tx-sender) err-unauthorized)
    (asserts! (is-eq (get acknowledged event) false) err-already-acknowledged)
    
    (map-set adverse-events
      { event-id: event-id }
      (merge event {
        acknowledged: true,
        acknowledged-by: (some tx-sender),
        acknowledged-block: stacks-block-height,
        resolution-notes: resolution-notes
      })
    )
    
    (map-set trial-safety-stats
      { trial-id: (get trial-id event) }
      (merge current-stats {
        acknowledged-events: (+ (get acknowledged-events current-stats) u1)
      })
    )
    
    (ok true)
  )
)

(define-public (escalate-adverse-event (event-id uint))
  (let
    (
      (event (unwrap! (map-get? adverse-events { event-id: event-id }) err-adverse-event-not-found))
      (trial (unwrap! (map-get? trials { trial-id: (get trial-id event) }) err-not-found))
      (current-stats (unwrap! (map-get? trial-safety-stats { trial-id: (get trial-id event) }) err-not-found))
    )
    (asserts! (is-eq (get researcher trial) tx-sender) err-unauthorized)
    (asserts! (>= (get severity event) u3) err-invalid-severity)
    
    (map-set adverse-events
      { event-id: event-id }
      (merge event { escalated: true })
    )
    
    (map-set trial-safety-stats
      { trial-id: (get trial-id event) }
      (merge current-stats {
        escalated-events: (+ (get escalated-events current-stats) u1)
      })
    )
    
    (ok true)
  )
)

(define-read-only (get-adverse-event (event-id uint))
  (map-get? adverse-events { event-id: event-id })
)

(define-read-only (get-trial-safety-stats (trial-id uint))
  (map-get? trial-safety-stats { trial-id: trial-id })
)

(define-read-only (get-adverse-event-counter)
  (var-get adverse-event-counter)
)


(define-map consent-templates
  { trial-id: uint, template-id: uint }
  {
    consent-type: (string-ascii 50),
    description: (string-ascii 300),
    required: bool,
    created-block: uint
  }
)

(define-map participant-consents
  { participant-id: uint, template-id: uint }
  {
    consent-given: bool,
    consent-block: uint,
    revoked: bool,
    revoked-block: uint
  }
)

(define-public (create-consent-template
  (trial-id uint)
  (consent-type (string-ascii 50))
  (description (string-ascii 300))
  (required bool))
  (let
    (
      (trial (unwrap! (map-get? trials { trial-id: trial-id }) err-not-found))
      (template-id (+ (var-get consent-template-counter) u1))
    )
    (asserts! (is-eq (get researcher trial) tx-sender) err-unauthorized)
    (map-set consent-templates
      { trial-id: trial-id, template-id: template-id }
      {
        consent-type: consent-type,
        description: description,
        required: required,
        created-block: stacks-block-height
      }
    )
    (var-set consent-template-counter template-id)
    (ok template-id)
  )
)

(define-public (provide-consent (participant-id uint) (template-id uint))
  (let
    (
      (participant-info (unwrap! (map-get? participants { participant-id: participant-id }) err-not-found))
      (existing-consent (map-get? participant-consents { participant-id: participant-id, template-id: template-id }))
    )
    (asserts! (is-eq (get participant participant-info) tx-sender) err-unauthorized)
    (asserts! (is-none existing-consent) err-consent-already-provided)
    (map-set participant-consents
      { participant-id: participant-id, template-id: template-id }
      {
        consent-given: true,
        consent-block: stacks-block-height,
        revoked: false,
        revoked-block: u0
      }
    )
    (ok true)
  )
)

(define-public (revoke-consent (participant-id uint) (template-id uint))
  (let
    (
      (participant-info (unwrap! (map-get? participants { participant-id: participant-id }) err-not-found))
      (consent (unwrap! (map-get? participant-consents { participant-id: participant-id, template-id: template-id }) err-consent-not-found))
    )
    (asserts! (is-eq (get participant participant-info) tx-sender) err-unauthorized)
    (asserts! (is-eq (get consent-given consent) true) err-consent-not-given)
    (asserts! (is-eq (get revoked consent) false) err-already-acknowledged)
    (map-set participant-consents
      { participant-id: participant-id, template-id: template-id }
      (merge consent {
        revoked: true,
        revoked-block: stacks-block-height
      })
    )
    (ok true)
  )
)

(define-read-only (get-consent-template (trial-id uint) (template-id uint))
  (map-get? consent-templates { trial-id: trial-id, template-id: template-id })
)

(define-read-only (get-participant-consent (participant-id uint) (template-id uint))
  (map-get? participant-consents { participant-id: participant-id, template-id: template-id })
)

(define-read-only (verify-consent (participant-id uint) (template-id uint))
  (match (map-get? participant-consents { participant-id: participant-id, template-id: template-id })
    consent-data (and (get consent-given consent-data) (not (get revoked consent-data)))
    false
  )
)