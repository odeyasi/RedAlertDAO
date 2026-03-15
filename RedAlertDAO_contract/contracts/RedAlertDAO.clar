;; RedAlertDAO
;; Rapid-consensus protocols for emergency management, disaster coordination,
;; and crisis-resource allocation on the Stacks blockchain.

;; ============================================================
;; CONSTANTS
;; ============================================================

(define-constant CONTRACT-OWNER tx-sender)

;; Error codes
(define-constant ERR-NOT-AUTHORIZED         (err u100))
(define-constant ERR-ALREADY-MEMBER         (err u101))
(define-constant ERR-NOT-MEMBER             (err u102))
(define-constant ERR-ALERT-NOT-FOUND        (err u103))
(define-constant ERR-ALERT-CLOSED           (err u104))
(define-constant ERR-ALREADY-VOTED          (err u105))
(define-constant ERR-INVALID-ALERT-LEVEL    (err u106))
(define-constant ERR-RESOURCE-NOT-FOUND     (err u107))
(define-constant ERR-INSUFFICIENT-RESOURCES (err u108))
(define-constant ERR-PROPOSAL-NOT-FOUND     (err u109))
(define-constant ERR-PROPOSAL-CLOSED        (err u110))
(define-constant ERR-QUORUM-NOT-MET         (err u111))
(define-constant ERR-ALREADY-EXECUTED       (err u112))
(define-constant ERR-INVALID-PARAMETER      (err u113))
(define-constant ERR-RESPONDER-NOT-FOUND    (err u114))
(define-constant ERR-ZONE-NOT-FOUND         (err u115))
(define-constant ERR-ALREADY-RESPONDER      (err u116))

;; Alert severity levels: 1=low, 2=medium, 3=high, 4=critical
(define-constant ALERT-LEVEL-LOW      u1)
(define-constant ALERT-LEVEL-MEDIUM   u2)
(define-constant ALERT-LEVEL-HIGH     u3)
(define-constant ALERT-LEVEL-CRITICAL u4)

;; Alert status
(define-constant ALERT-STATUS-ACTIVE    u1)
(define-constant ALERT-STATUS-RESOLVED  u2)
(define-constant ALERT-STATUS-CANCELLED u3)

;; Proposal status
(define-constant PROPOSAL-STATUS-ACTIVE   u1)
(define-constant PROPOSAL-STATUS-PASSED   u2)
(define-constant PROPOSAL-STATUS-REJECTED u3)
(define-constant PROPOSAL-STATUS-EXECUTED u4)

;; Voting durations in blocks (approx 10-min Stacks blocks)
;; Critical: ~1h (6), High: ~4h (24), Medium: ~12h (72), Low: ~24h (144)
(define-constant VOTE-BLOCKS-CRITICAL u6)
(define-constant VOTE-BLOCKS-HIGH     u24)
(define-constant VOTE-BLOCKS-MEDIUM   u72)
(define-constant VOTE-BLOCKS-LOW      u144)

;; Resource types
(define-constant RESOURCE-FOOD      u1)
(define-constant RESOURCE-WATER     u2)
(define-constant RESOURCE-MEDICAL   u3)
(define-constant RESOURCE-SHELTER   u4)
(define-constant RESOURCE-PERSONNEL u5)
(define-constant RESOURCE-EQUIPMENT u6)
(define-constant RESOURCE-FUNDS     u7)

;; Quorum thresholds in basis points out of 10000
;; Critical emergencies use lower quorum for speed
(define-constant QUORUM-CRITICAL u2000)  ;; 20%
(define-constant QUORUM-HIGH     u3000)  ;; 30%
(define-constant QUORUM-MEDIUM   u5100)  ;; 51%
(define-constant QUORUM-LOW      u6600)  ;; 66%

;; ============================================================
;; DATA VARIABLES
;; ============================================================

(define-data-var dao-name          (string-ascii 64) "RedAlertDAO")
(define-data-var member-count      uint u0)
(define-data-var alert-nonce       uint u0)
(define-data-var proposal-nonce    uint u0)
(define-data-var resource-nonce    uint u0)
(define-data-var zone-nonce        uint u0)
(define-data-var responder-nonce   uint u0)
(define-data-var dao-treasury      uint u0)  ;; in micro-STX
(define-data-var emergency-mode    bool false)

;; ============================================================
;; DATA MAPS
;; ============================================================

;; DAO Members
(define-map members
  { address: principal }
  {
    joined-at:     uint,
    role:          (string-ascii 32),  ;; "admin" | "coordinator" | "responder" | "member"
    reputation:    uint,
    active:        bool,
    alerts-raised: uint,
    votes-cast:    uint
  }
)

;; Member index for sequential lookups
(define-map member-index
  { idx: uint }
  { address: principal }
)

;; Emergency Alerts
(define-map alerts
  { alert-id: uint }
  {
    title:               (string-ascii 128),
    description:         (string-ascii 512),
    level:               uint,
    status:              uint,
    zone-id:             uint,
    raised-by:           principal,
    raised-at:           uint,        ;; block height when raised
    resolved-at:         uint,        ;; block height when resolved (0 if not)
    votes-yes:           uint,
    votes-no:            uint,
    vote-deadline:       uint,        ;; block height voting closes
    resources-requested: uint,
    resources-allocated: uint,
    responder-count:     uint
  }
)

;; Track member votes on each alert (acknowledgement / rapid-consensus)
(define-map alert-votes
  { alert-id: uint, voter: principal }
  { vote: bool, voted-at: uint }
)

;; Responders assigned to a specific alert
(define-map alert-responders
  { alert-id: uint, responder: principal }
  { assigned-at: uint, status: (string-ascii 32) }
)

;; Governance Proposals
(define-map proposals
  { proposal-id: uint }
  {
    title:          (string-ascii 128),
    description:    (string-ascii 512),
    proposal-type:  (string-ascii 32),  ;; "resource-alloc"|"policy"|"membership"|"zone-update"|"emergency-action"
    proposed-by:    principal,
    proposed-at:    uint,
    deadline:       uint,
    status:         uint,
    votes-yes:      uint,
    votes-no:       uint,
    quorum-bps:     uint,
    linked-alert:   uint,               ;; 0 = not linked to any alert
    execution-data: (string-ascii 256)
  }
)

;; Track member votes on each proposal
(define-map proposal-votes
  { proposal-id: uint, voter: principal }
  { vote: bool, voted-at: uint, weight: uint }
)

;; Resource Inventory
(define-map resources
  { resource-id: uint }
  {
    resource-type:  uint,
    name:           (string-ascii 64),
    description:    (string-ascii 256),
    quantity:       uint,
    unit:           (string-ascii 32),
    location-zone:  uint,
    available:      uint,
    allocated:      uint,
    added-by:       principal,
    added-at:       uint
  }
)

;; Resource allocations linked to specific alerts
(define-map resource-allocations
  { resource-id: uint, alert-id: uint }
  {
    amount:       uint,
    allocated-by: principal,
    allocated-at: uint,
    returned:     bool
  }
)

;; Disaster / operational zones
(define-map zones
  { zone-id: uint }
  {
    name:          (string-ascii 64),
    description:   (string-ascii 256),
    region:        (string-ascii 64),
    risk-level:    uint,
    active-alerts: uint,
    coordinator:   principal,
    created-at:    uint
  }
)

;; First-responder registry
(define-map responders
  { responder-id: uint }
  {
    address:       principal,
    name:          (string-ascii 64),
    specialty:     (string-ascii 64),  ;; "medical"|"fire"|"rescue"|"logistics"|"comms"
    zone-id:       uint,
    active:        bool,
    deployments:   uint,
    registered-at: uint
  }
)

;; Reverse lookup: principal -> responder-id
(define-map responder-by-address
  { address: principal }
  { responder-id: uint }
)

;; ============================================================
;; PRIVATE HELPERS
;; ============================================================

(define-private (is-member (addr principal))
  (match (map-get? members { address: addr })
    entry (get active entry)
    false
  )
)

(define-private (is-admin (addr principal))
  (match (map-get? members { address: addr })
    entry (and (get active entry) (is-eq (get role entry) "admin"))
    false
  )
)

(define-private (is-coordinator (addr principal))
  (match (map-get? members { address: addr })
    entry (and (get active entry)
               (or (is-eq (get role entry) "admin")
                   (is-eq (get role entry) "coordinator")))
    false
  )
)

(define-private (get-vote-blocks (level uint))
  (if (is-eq level ALERT-LEVEL-CRITICAL)
    VOTE-BLOCKS-CRITICAL
    (if (is-eq level ALERT-LEVEL-HIGH)
      VOTE-BLOCKS-HIGH
      (if (is-eq level ALERT-LEVEL-MEDIUM)
        VOTE-BLOCKS-MEDIUM
        VOTE-BLOCKS-LOW
      )
    )
  )
)

(define-private (get-quorum-bps (level uint))
  (if (is-eq level ALERT-LEVEL-CRITICAL)
    QUORUM-CRITICAL
    (if (is-eq level ALERT-LEVEL-HIGH)
      QUORUM-HIGH
      (if (is-eq level ALERT-LEVEL-MEDIUM)
        QUORUM-MEDIUM
        QUORUM-LOW
      )
    )
  )
)

(define-private (quorum-reached (votes-yes uint) (quorum-bps uint))
  (let ((total (var-get member-count)))
    (if (is-eq total u0)
      false
      (>= (* votes-yes u10000) (* total quorum-bps))
    )
  )
)

(define-private (increment-member-reputation (addr principal) (points uint))
  (match (map-get? members { address: addr })
    entry
      (map-set members { address: addr }
        (merge entry { reputation: (+ (get reputation entry) points) }))
    false
  )
)

;; ============================================================
;; INITIALIZATION
;; ============================================================

;; Bootstrap: contract deployer joins as admin.
;; Must be called once immediately after deployment.
(define-public (initialize-dao)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-member tx-sender)) ERR-ALREADY-MEMBER)
    (let ((idx (var-get member-count)))
      (map-set members { address: tx-sender }
        {
          joined-at:     stacks-block-height,
          role:          "admin",
          reputation:    u1000,
          active:        true,
          alerts-raised: u0,
          votes-cast:    u0
        }
      )
      (map-set member-index { idx: idx } { address: tx-sender })
      (var-set member-count (+ idx u1))
      (ok true)
    )
  )
)

;; ============================================================
;; MEMBERSHIP MANAGEMENT
;; ============================================================

;; Admin invites a new member and assigns a role
(define-public (add-member (new-member principal) (role (string-ascii 32)))
  (begin
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-member new-member)) ERR-ALREADY-MEMBER)
    (asserts!
      (or (is-eq role "admin")
          (is-eq role "coordinator")
          (is-eq role "responder")
          (is-eq role "member"))
      ERR-INVALID-PARAMETER)
    (let ((idx (var-get member-count)))
      (map-set members { address: new-member }
        {
          joined-at:     stacks-block-height,
          role:          role,
          reputation:    u100,
          active:        true,
          alerts-raised: u0,
          votes-cast:    u0
        }
      )
      (map-set member-index { idx: idx } { address: new-member })
      (var-set member-count (+ idx u1))
      (ok true)
    )
  )
)

;; Member voluntarily leaves the DAO
(define-public (leave-dao)
  (begin
    (asserts! (is-member tx-sender) ERR-NOT-MEMBER)
    (asserts! (not (is-eq tx-sender CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
    (match (map-get? members { address: tx-sender })
      entry
        (begin
          (map-set members { address: tx-sender }
            (merge entry { active: false }))
          (var-set member-count (- (var-get member-count) u1))
          (ok true)
        )
      ERR-NOT-MEMBER
    )
  )
)

;; Admin removes a member
(define-public (remove-member (addr principal))
  (begin
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-member addr) ERR-NOT-MEMBER)
    (asserts! (not (is-eq addr CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
    (match (map-get? members { address: addr })
      entry
        (begin
          (map-set members { address: addr }
            (merge entry { active: false }))
          (var-set member-count (- (var-get member-count) u1))
          (ok true)
        )
      ERR-NOT-MEMBER
    )
  )
)

;; Admin updates a member's role
(define-public (update-member-role (addr principal) (new-role (string-ascii 32)))
  (begin
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-member addr) ERR-NOT-MEMBER)
    (asserts!
      (or (is-eq new-role "admin")
          (is-eq new-role "coordinator")
          (is-eq new-role "responder")
          (is-eq new-role "member"))
      ERR-INVALID-PARAMETER)
    (match (map-get? members { address: addr })
      entry
        (begin
          (map-set members { address: addr }
            (merge entry { role: new-role }))
          (ok true)
        )
      ERR-NOT-MEMBER
    )
  )
)

;; ============================================================
;; ZONE MANAGEMENT
;; ============================================================

(define-public (create-zone
  (name        (string-ascii 64))
  (description (string-ascii 256))
  (region      (string-ascii 64))
  (risk-level  uint))
  (begin
    (asserts! (is-coordinator tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (and (>= risk-level u1) (<= risk-level u4)) ERR-INVALID-PARAMETER)
    (let ((zone-id (+ (var-get zone-nonce) u1)))
      (map-set zones { zone-id: zone-id }
        {
          name:          name,
          description:   description,
          region:        region,
          risk-level:    risk-level,
          active-alerts: u0,
          coordinator:   tx-sender,
          created-at:    stacks-block-height
        }
      )
      (var-set zone-nonce zone-id)
      (ok zone-id)
    )
  )
)

(define-public (update-zone-coordinator (zone-id uint) (new-coordinator principal))
  (begin
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-member new-coordinator) ERR-NOT-MEMBER)
    (match (map-get? zones { zone-id: zone-id })
      zone
        (begin
          (map-set zones { zone-id: zone-id }
            (merge zone { coordinator: new-coordinator }))
          (ok true)
        )
      ERR-ZONE-NOT-FOUND
    )
  )
)

(define-public (update-zone-risk-level (zone-id uint) (risk-level uint))
  (begin
    (asserts! (is-coordinator tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (and (>= risk-level u1) (<= risk-level u4)) ERR-INVALID-PARAMETER)
    (match (map-get? zones { zone-id: zone-id })
      zone
        (begin
          (map-set zones { zone-id: zone-id }
            (merge zone { risk-level: risk-level }))
          (ok true)
        )
      ERR-ZONE-NOT-FOUND
    )
  )
)

;; ============================================================
;; RESPONDER REGISTRY
;; ============================================================

;; Any active member can register as a first responder
(define-public (register-responder
  (name      (string-ascii 64))
  (specialty (string-ascii 64))
  (zone-id   uint))
  (begin
    (asserts! (is-member tx-sender) ERR-NOT-MEMBER)
    (asserts!
      (is-none (map-get? responder-by-address { address: tx-sender }))
      ERR-ALREADY-RESPONDER)
    (asserts! (is-some (map-get? zones { zone-id: zone-id })) ERR-ZONE-NOT-FOUND)
    (let ((rid (+ (var-get responder-nonce) u1)))
      (map-set responders { responder-id: rid }
        {
          address:       tx-sender,
          name:          name,
          specialty:     specialty,
          zone-id:       zone-id,
          active:        true,
          deployments:   u0,
          registered-at: stacks-block-height
        }
      )
      (map-set responder-by-address { address: tx-sender } { responder-id: rid })
      (var-set responder-nonce rid)
      (ok rid)
    )
  )
)

;; A responder deactivates themselves
(define-public (deactivate-responder)
  (begin
    (match (map-get? responder-by-address { address: tx-sender })
      lookup
        (match (map-get? responders { responder-id: (get responder-id lookup) })
          entry
            (begin
              (map-set responders { responder-id: (get responder-id lookup) }
                (merge entry { active: false }))
              (ok true)
            )
          ERR-RESPONDER-NOT-FOUND
        )
      ERR-RESPONDER-NOT-FOUND
    )
  )
)

;; ============================================================
;; EMERGENCY ALERT LIFECYCLE
;; ============================================================

;; Any active member raises an emergency alert.
;; Voting window is inversely proportional to severity - critical alerts
;; achieve rapid consensus within ~1 hour of Stacks blocks.
(define-public (raise-alert
  (title               (string-ascii 128))
  (description         (string-ascii 512))
  (level               uint)
  (zone-id             uint)
  (resources-requested uint))
  (begin
    (asserts! (is-member tx-sender) ERR-NOT-MEMBER)
    (asserts! (and (>= level ALERT-LEVEL-LOW) (<= level ALERT-LEVEL-CRITICAL))
              ERR-INVALID-ALERT-LEVEL)
    (asserts! (is-some (map-get? zones { zone-id: zone-id })) ERR-ZONE-NOT-FOUND)
    (let (
      (aid      (+ (var-get alert-nonce) u1))
      (deadline (+ stacks-block-height (get-vote-blocks level)))
    )
      (map-set alerts { alert-id: aid }
        {
          title:               title,
          description:         description,
          level:               level,
          status:              ALERT-STATUS-ACTIVE,
          zone-id:             zone-id,
          raised-by:           tx-sender,
          raised-at:           stacks-block-height,
          resolved-at:         u0,
          votes-yes:           u0,
          votes-no:            u0,
          vote-deadline:       deadline,
          resources-requested: resources-requested,
          resources-allocated: u0,
          responder-count:     u0
        }
      )
      ;; Increment zone active-alert counter
      (match (map-get? zones { zone-id: zone-id })
        zone
          (map-set zones { zone-id: zone-id }
            (merge zone { active-alerts: (+ (get active-alerts zone) u1) }))
        false
      )
      ;; Update raiser's alert count
      (match (map-get? members { address: tx-sender })
        entry
          (map-set members { address: tx-sender }
            (merge entry { alerts-raised: (+ (get alerts-raised entry) u1) }))
        false
      )
      (var-set alert-nonce aid)
      ;; Auto-enable emergency mode for critical alerts
      (if (is-eq level ALERT-LEVEL-CRITICAL)
        (var-set emergency-mode true)
        false
      )
      (ok aid)
    )
  )
)

;; Any active member votes to acknowledge or dispute an active alert.
;; Rapid consensus: once quorum threshold for the alert level is met,
;; coordinators can proceed immediately without waiting for the deadline.
(define-public (vote-on-alert (alert-id uint) (endorse bool))
  (begin
    (asserts! (is-member tx-sender) ERR-NOT-MEMBER)
    (match (map-get? alerts { alert-id: alert-id })
      alert
        (begin
          (asserts! (is-eq (get status alert) ALERT-STATUS-ACTIVE) ERR-ALERT-CLOSED)
          (asserts! (<= stacks-block-height (get vote-deadline alert)) ERR-ALERT-CLOSED)
          (asserts!
            (is-none (map-get? alert-votes { alert-id: alert-id, voter: tx-sender }))
            ERR-ALREADY-VOTED)
          (map-set alert-votes { alert-id: alert-id, voter: tx-sender }
            { vote: endorse, voted-at: stacks-block-height })
          (if endorse
            (map-set alerts { alert-id: alert-id }
              (merge alert { votes-yes: (+ (get votes-yes alert) u1) }))
            (map-set alerts { alert-id: alert-id }
              (merge alert { votes-no: (+ (get votes-no alert) u1) }))
          )
          ;; Reward civic participation
          (increment-member-reputation tx-sender u5)
          (match (map-get? members { address: tx-sender })
            entry
              (map-set members { address: tx-sender }
                (merge entry { votes-cast: (+ (get votes-cast entry) u1) }))
            false
          )
          (ok true)
        )
      ERR-ALERT-NOT-FOUND
    )
  )
)

;; Coordinator or admin resolves an alert once the situation is under control
(define-public (resolve-alert (alert-id uint))
  (begin
    (asserts! (is-coordinator tx-sender) ERR-NOT-AUTHORIZED)
    (match (map-get? alerts { alert-id: alert-id })
      alert
        (begin
          (asserts! (is-eq (get status alert) ALERT-STATUS-ACTIVE) ERR-ALERT-CLOSED)
          (map-set alerts { alert-id: alert-id }
            (merge alert {
              status:      ALERT-STATUS-RESOLVED,
              resolved-at: stacks-block-height
            }))
          ;; Decrement zone active-alerts
          (match (map-get? zones { zone-id: (get zone-id alert) })
            zone
              (map-set zones { zone-id: (get zone-id alert) }
                (merge zone {
                  active-alerts: (if (> (get active-alerts zone) u0)
                                    (- (get active-alerts zone) u1)
                                    u0)
                }))
            false
          )
          ;; Reward the original raiser for a resolved alert
          (increment-member-reputation (get raised-by alert) u50)
          (ok true)
        )
      ERR-ALERT-NOT-FOUND
    )
  )
)

;; Cancel an alert -- only the raiser or an admin may cancel
(define-public (cancel-alert (alert-id uint))
  (begin
    (match (map-get? alerts { alert-id: alert-id })
      alert
        (begin
          (asserts! (is-eq (get status alert) ALERT-STATUS-ACTIVE) ERR-ALERT-CLOSED)
          (asserts!
            (or (is-eq tx-sender (get raised-by alert)) (is-admin tx-sender))
            ERR-NOT-AUTHORIZED)
          (map-set alerts { alert-id: alert-id }
            (merge alert { status: ALERT-STATUS-CANCELLED }))
          (match (map-get? zones { zone-id: (get zone-id alert) })
            zone
              (map-set zones { zone-id: (get zone-id alert) }
                (merge zone {
                  active-alerts: (if (> (get active-alerts zone) u0)
                                    (- (get active-alerts zone) u1)
                                    u0)
                }))
            false
          )
          (ok true)
        )
      ERR-ALERT-NOT-FOUND
    )
  )
)

;; Coordinator assigns a registered responder to an active alert
(define-public (assign-responder-to-alert (alert-id uint) (responder-addr principal))
  (begin
    (asserts! (is-coordinator tx-sender) ERR-NOT-AUTHORIZED)
    (match (map-get? alerts { alert-id: alert-id })
      alert
        (begin
          (asserts! (is-eq (get status alert) ALERT-STATUS-ACTIVE) ERR-ALERT-CLOSED)
          (asserts!
            (is-some (map-get? responder-by-address { address: responder-addr }))
            ERR-RESPONDER-NOT-FOUND)
          (asserts!
            (is-none (map-get? alert-responders
              { alert-id: alert-id, responder: responder-addr }))
            ERR-ALREADY-RESPONDER)
          (map-set alert-responders { alert-id: alert-id, responder: responder-addr }
            { assigned-at: stacks-block-height, status: "deployed" })
          (map-set alerts { alert-id: alert-id }
            (merge alert { responder-count: (+ (get responder-count alert) u1) }))
          ;; Increment responder deployment counter
          (match (map-get? responder-by-address { address: responder-addr })
            lookup
              (match (map-get? responders { responder-id: (get responder-id lookup) })
                resp
                  (map-set responders { responder-id: (get responder-id lookup) }
                    (merge resp { deployments: (+ (get deployments resp) u1) }))
                false
              )
            false
          )
          (ok true)
        )
      ERR-ALERT-NOT-FOUND
    )
  )
)

;; ============================================================
;; RESOURCE MANAGEMENT
;; ============================================================

;; Coordinator adds a resource to the inventory
(define-public (add-resource
  (resource-type uint)
  (name          (string-ascii 64))
  (description   (string-ascii 256))
  (quantity      uint)
  (unit          (string-ascii 32))
  (zone-id       uint))
  (begin
    (asserts! (is-coordinator tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (and (>= resource-type u1) (<= resource-type u7)) ERR-INVALID-PARAMETER)
    (asserts! (is-some (map-get? zones { zone-id: zone-id })) ERR-ZONE-NOT-FOUND)
    (asserts! (> quantity u0) ERR-INVALID-PARAMETER)
    (let ((rid (+ (var-get resource-nonce) u1)))
      (map-set resources { resource-id: rid }
        {
          resource-type:  resource-type,
          name:           name,
          description:    description,
          quantity:       quantity,
          unit:           unit,
          location-zone:  zone-id,
          available:      quantity,
          allocated:      u0,
          added-by:       tx-sender,
          added-at:       stacks-block-height
        }
      )
      (var-set resource-nonce rid)
      (ok rid)
    )
  )
)

;; Coordinator restocks an existing resource
(define-public (restock-resource (resource-id uint) (amount uint))
  (begin
    (asserts! (is-coordinator tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-PARAMETER)
    (match (map-get? resources { resource-id: resource-id })
      res
        (begin
          (map-set resources { resource-id: resource-id }
            (merge res {
              quantity:  (+ (get quantity res) amount),
              available: (+ (get available res) amount)
            }))
          (ok true)
        )
      ERR-RESOURCE-NOT-FOUND
    )
  )
)

;; Coordinator allocates an inventory resource to an active alert
(define-public (allocate-resource-to-alert
  (resource-id uint)
  (alert-id    uint)
  (amount      uint))
  (begin
    (asserts! (is-coordinator tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-PARAMETER)
    (match (map-get? resources { resource-id: resource-id })
      res
        (begin
          (asserts! (>= (get available res) amount) ERR-INSUFFICIENT-RESOURCES)
          (match (map-get? alerts { alert-id: alert-id })
            alert
              (begin
                (asserts! (is-eq (get status alert) ALERT-STATUS-ACTIVE) ERR-ALERT-CLOSED)
                (map-set resources { resource-id: resource-id }
                  (merge res {
                    available: (- (get available res) amount),
                    allocated: (+ (get allocated res) amount)
                  }))
                (map-set resource-allocations { resource-id: resource-id, alert-id: alert-id }
                  {
                    amount:       amount,
                    allocated-by: tx-sender,
                    allocated-at: stacks-block-height,
                    returned:     false
                  })
                (map-set alerts { alert-id: alert-id }
                  (merge alert {
                    resources-allocated: (+ (get resources-allocated alert) amount)
                  }))
                (ok true)
              )
            ERR-ALERT-NOT-FOUND
          )
        )
      ERR-RESOURCE-NOT-FOUND
    )
  )
)

;; Return previously allocated resources to the available inventory
(define-public (return-resource (resource-id uint) (alert-id uint))
  (begin
    (asserts! (is-coordinator tx-sender) ERR-NOT-AUTHORIZED)
    (match (map-get? resource-allocations { resource-id: resource-id, alert-id: alert-id })
      alloc
        (begin
          (asserts! (not (get returned alloc)) ERR-ALERT-CLOSED)
          (match (map-get? resources { resource-id: resource-id })
            res
              (begin
                (map-set resources { resource-id: resource-id }
                  (merge res {
                    available: (+ (get available res) (get amount alloc)),
                    allocated: (if (>= (get allocated res) (get amount alloc))
                                  (- (get allocated res) (get amount alloc))
                                  u0)
                  }))
                (map-set resource-allocations { resource-id: resource-id, alert-id: alert-id }
                  (merge alloc { returned: true }))
                (ok true)
              )
            ERR-RESOURCE-NOT-FOUND
          )
        )
      ERR-RESOURCE-NOT-FOUND
    )
  )
)

;; ============================================================
;; GOVERNANCE PROPOSALS
;; ============================================================

;; Any active member creates a governance proposal.
;; If the proposal is linked to an alert, its quorum requirement
;; inherits the alert severity's threshold for rapid decision-making.
(define-public (create-proposal
  (title          (string-ascii 128))
  (description    (string-ascii 512))
  (proposal-type  (string-ascii 32))
  (linked-alert   uint)
  (execution-data (string-ascii 256)))
  (begin
    (asserts! (is-member tx-sender) ERR-NOT-MEMBER)
    (asserts!
      (or (is-eq proposal-type "resource-alloc")
          (is-eq proposal-type "policy")
          (is-eq proposal-type "membership")
          (is-eq proposal-type "zone-update")
          (is-eq proposal-type "emergency-action"))
      ERR-INVALID-PARAMETER)
    (let (
      (quorum-bps
        (if (> linked-alert u0)
          (match (map-get? alerts { alert-id: linked-alert })
            alert (get-quorum-bps (get level alert))
            QUORUM-LOW
          )
          QUORUM-LOW
        )
      )
      (pid      (+ (var-get proposal-nonce) u1))
      (deadline (+ stacks-block-height VOTE-BLOCKS-MEDIUM))
    )
      (map-set proposals { proposal-id: pid }
        {
          title:          title,
          description:    description,
          proposal-type:  proposal-type,
          proposed-by:    tx-sender,
          proposed-at:    stacks-block-height,
          deadline:       deadline,
          status:         PROPOSAL-STATUS-ACTIVE,
          votes-yes:      u0,
          votes-no:       u0,
          quorum-bps:     quorum-bps,
          linked-alert:   linked-alert,
          execution-data: execution-data
        }
      )
      (var-set proposal-nonce pid)
      (ok pid)
    )
  )
)

;; Active member votes on a proposal; one-member-one-vote for fairness
(define-public (vote-on-proposal (proposal-id uint) (support bool))
  (begin
    (asserts! (is-member tx-sender) ERR-NOT-MEMBER)
    (match (map-get? proposals { proposal-id: proposal-id })
      proposal
        (begin
          (asserts! (is-eq (get status proposal) PROPOSAL-STATUS-ACTIVE) ERR-PROPOSAL-CLOSED)
          (asserts! (<= stacks-block-height (get deadline proposal)) ERR-PROPOSAL-CLOSED)
          (asserts!
            (is-none (map-get? proposal-votes { proposal-id: proposal-id, voter: tx-sender }))
            ERR-ALREADY-VOTED)
          (let ((weight u1))
            (map-set proposal-votes
              { proposal-id: proposal-id, voter: tx-sender }
              { vote: support, voted-at: stacks-block-height, weight: weight })
            (if support
              (map-set proposals { proposal-id: proposal-id }
                (merge proposal { votes-yes: (+ (get votes-yes proposal) weight) }))
              (map-set proposals { proposal-id: proposal-id }
                (merge proposal { votes-no: (+ (get votes-no proposal) weight) }))
            )
            (increment-member-reputation tx-sender u3)
            (match (map-get? members { address: tx-sender })
              entry
                (map-set members { address: tx-sender }
                  (merge entry { votes-cast: (+ (get votes-cast entry) u1) }))
              false
            )
            (ok true)
          )
        )
      ERR-PROPOSAL-NOT-FOUND
    )
  )
)

;; Coordinator finalizes a proposal: either the deadline passed or early quorum was reached
(define-public (finalize-proposal (proposal-id uint))
  (begin
    (asserts! (is-coordinator tx-sender) ERR-NOT-AUTHORIZED)
    (match (map-get? proposals { proposal-id: proposal-id })
      proposal
        (begin
          (asserts! (is-eq (get status proposal) PROPOSAL-STATUS-ACTIVE) ERR-PROPOSAL-CLOSED)
          (asserts!
            (or (> stacks-block-height (get deadline proposal))
                (quorum-reached (get votes-yes proposal) (get quorum-bps proposal)))
            ERR-QUORUM-NOT-MET)
          (let (
            (passed
              (and
                (quorum-reached (get votes-yes proposal) (get quorum-bps proposal))
                (> (get votes-yes proposal) (get votes-no proposal))
              )
            )
          )
            (map-set proposals { proposal-id: proposal-id }
              (merge proposal {
                status: (if passed PROPOSAL-STATUS-PASSED PROPOSAL-STATUS-REJECTED)
              }))
            (ok passed)
          )
        )
      ERR-PROPOSAL-NOT-FOUND
    )
  )
)

;; Admin confirms execution of a passed proposal (off-chain actions verified on-chain)
(define-public (execute-proposal (proposal-id uint))
  (begin
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (match (map-get? proposals { proposal-id: proposal-id })
      proposal
        (begin
          (asserts! (is-eq (get status proposal) PROPOSAL-STATUS-PASSED) ERR-PROPOSAL-CLOSED)
          (map-set proposals { proposal-id: proposal-id }
            (merge proposal { status: PROPOSAL-STATUS-EXECUTED }))
          (increment-member-reputation (get proposed-by proposal) u25)
          (ok true)
        )
      ERR-PROPOSAL-NOT-FOUND
    )
  )
)

;; ============================================================
;; TREASURY
;; ============================================================

;; Anyone deposits STX into the DAO treasury for crisis funding
(define-public (deposit-to-treasury (amount uint))
  (begin
    (asserts! (> amount u0) ERR-INVALID-PARAMETER)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set dao-treasury (+ (var-get dao-treasury) amount))
    (ok true)
  )
)

;; Admin disburses STX from the treasury for a specific emergency
(define-public (disburse-from-treasury
  (recipient principal)
  (amount    uint)
  (alert-id  uint))
  (begin
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-PARAMETER)
    (asserts! (<= amount (var-get dao-treasury)) ERR-INSUFFICIENT-RESOURCES)
    (match (map-get? alerts { alert-id: alert-id })
      alert
        (begin
          (asserts!
            (or (is-eq (get status alert) ALERT-STATUS-ACTIVE)
                (is-eq (get status alert) ALERT-STATUS-RESOLVED))
            ERR-ALERT-CLOSED)
          (try! (as-contract (stx-transfer? amount tx-sender recipient)))
          (var-set dao-treasury (- (var-get dao-treasury) amount))
          (ok true)
        )
      ERR-ALERT-NOT-FOUND
    )
  )
)

;; ============================================================
;; EMERGENCY MODE CONTROL
;; ============================================================

;; Admin manually toggles global emergency mode
(define-public (set-emergency-mode (active bool))
  (begin
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (var-set emergency-mode active)
    (ok true)
  )
)

;; ============================================================
;; READ-ONLY FUNCTIONS
;; ============================================================

(define-read-only (get-dao-info)
  {
    name:           (var-get dao-name),
    member-count:   (var-get member-count),
    alert-count:    (var-get alert-nonce),
    proposal-count: (var-get proposal-nonce),
    resource-count: (var-get resource-nonce),
    zone-count:     (var-get zone-nonce),
    responder-count: (var-get responder-nonce),
    treasury:       (var-get dao-treasury),
    emergency-mode: (var-get emergency-mode),
    current-block:  stacks-block-height
  }
)

(define-read-only (get-member (addr principal))
  (map-get? members { address: addr })
)

(define-read-only (get-member-by-index (idx uint))
  (match (map-get? member-index { idx: idx })
    entry (map-get? members { address: (get address entry) })
    none
  )
)

(define-read-only (get-alert (alert-id uint))
  (map-get? alerts { alert-id: alert-id })
)

(define-read-only (get-alert-vote (alert-id uint) (voter principal))
  (map-get? alert-votes { alert-id: alert-id, voter: voter })
)

(define-read-only (get-alert-responder-status (alert-id uint) (responder principal))
  (map-get? alert-responders { alert-id: alert-id, responder: responder })
)

(define-read-only (is-alert-quorum-met (alert-id uint))
  (match (map-get? alerts { alert-id: alert-id })
    alert
      (ok (quorum-reached (get votes-yes alert) (get-quorum-bps (get level alert))))
    ERR-ALERT-NOT-FOUND
  )
)

(define-read-only (check-alert-expired (alert-id uint))
  (match (map-get? alerts { alert-id: alert-id })
    alert (ok (> stacks-block-height (get vote-deadline alert)))
    ERR-ALERT-NOT-FOUND
  )
)

(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals { proposal-id: proposal-id })
)

(define-read-only (get-proposal-vote (proposal-id uint) (voter principal))
  (map-get? proposal-votes { proposal-id: proposal-id, voter: voter })
)

(define-read-only (is-proposal-quorum-met (proposal-id uint))
  (match (map-get? proposals { proposal-id: proposal-id })
    proposal
      (ok (quorum-reached (get votes-yes proposal) (get quorum-bps proposal)))
    ERR-PROPOSAL-NOT-FOUND
  )
)

(define-read-only (get-resource (resource-id uint))
  (map-get? resources { resource-id: resource-id })
)

(define-read-only (get-resource-allocation (resource-id uint) (alert-id uint))
  (map-get? resource-allocations { resource-id: resource-id, alert-id: alert-id })
)

(define-read-only (get-zone (zone-id uint))
  (map-get? zones { zone-id: zone-id })
)

(define-read-only (get-responder (responder-id uint))
  (map-get? responders { responder-id: responder-id })
)

(define-read-only (get-responder-by-address (addr principal))
  (match (map-get? responder-by-address { address: addr })
    lookup (map-get? responders { responder-id: (get responder-id lookup) })
    none
  )
)

(define-read-only (get-treasury-balance)
  (var-get dao-treasury)
)

(define-read-only (get-emergency-mode)
  (var-get emergency-mode)
)
